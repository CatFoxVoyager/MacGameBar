import AppKit
import Foundation
import GameController
import OSLog
import MacGameBarCore

public final class DualGamepadAdapter: ControllerInputServing, @unchecked Sendable {
    private let logger = Logger(
        subsystem: "com.macgamebar.MacGameBar",
        category: "DualGamepadAdapter"
    )
    private let gcSource: GCControllerSource
    private let hidSource: IOHIDPassiveSource
    private let lock = NSLock()

    private let signalContinuation: AsyncStream<RawInputSignal>.Continuation
    private let controllersContinuation: AsyncStream<[ControllerSnapshot]>.Continuation
    private let navigationContinuation: AsyncStream<NavigationInputSignal>.Continuation

    public let signalStream: AsyncStream<RawInputSignal>
    public let controllersStream: AsyncStream<[ControllerSnapshot]>
    public let navigationStream: AsyncStream<NavigationInputSignal>

    private var wakeObserverToken: NSObjectProtocol?
    private var isStarted = false

    public init(
        gcSource: GCControllerSource = GCControllerSource(),
        hidSource: IOHIDPassiveSource = IOHIDPassiveSource()
    ) {
        self.gcSource = gcSource
        self.hidSource = hidSource

        let (signals, sigContinuation) = AsyncStream.makeStream(of: RawInputSignal.self)
        let (controllers, ctrlContinuation) = AsyncStream.makeStream(of: [ControllerSnapshot].self)
        let (navigation, navContinuation) = AsyncStream.makeStream(of: NavigationInputSignal.self)
        self.signalStream = signals
        self.signalContinuation = sigContinuation
        self.controllersStream = controllers
        self.controllersContinuation = ctrlContinuation
        self.navigationStream = navigation
        self.navigationContinuation = navContinuation
    }

    deinit {
        stop()
        signalContinuation.finish()
        controllersContinuation.finish()
        navigationContinuation.finish()
    }

    public func start() {
        lock.lock()
        if isStarted {
            lock.unlock()
            return
        }
        isStarted = true
        lock.unlock()

        let signalYield: @Sendable (RawInputSignal) -> Void = { [signalContinuation] signal in
            signalContinuation.yield(signal)
        }
        let inventoryYield: @Sendable ([ControllerSnapshot]) -> Void = { [controllersContinuation] snapshots in
            controllersContinuation.yield(snapshots)
        }
        let navigationYield: @Sendable (NavigationInputSignal) -> Void = { [navigationContinuation] signal in
            navigationContinuation.yield(signal)
        }

        gcSource.start(
            onSignal: signalYield,
            onInventoryChange: inventoryYield,
            onNavigationSignal: navigationYield,
            transportHintProvider: { [weak self] controllerName, hasBattery in
                self?.resolveTransportHint(controllerName: controllerName, hasBattery: hasBattery)
            }
        )

        startHIDSource()
        registerWakeObserver()

        logger.info("DualGamepadAdapter started")
    }

    public func stop() {
        lock.lock()
        let wasStarted = isStarted
        isStarted = false
        let token = wakeObserverToken
        wakeObserverToken = nil
        lock.unlock()

        if let token {
            NSWorkspace.shared.notificationCenter.removeObserver(token)
        }

        hidSource.stop()
        gcSource.stop()

        if wasStarted {
            logger.info("DualGamepadAdapter stopped")
        }
    }

    public func refreshHIDMonitoring() {
        lock.lock()
        let active = isStarted
        lock.unlock()

        guard active else { return }

        logger.info("Refreshing passive HID monitoring")
        startHIDSource()
        gcSource.publishCurrentInventory()
    }

    public func refreshControllerInventory() {
        lock.lock()
        let active = isStarted
        lock.unlock()

        guard active else { return }
        gcSource.publishCurrentInventory()
    }

    public func setNavigationForwardingEnabled(_ enabled: Bool) {
        gcSource.setNavigationForwardingEnabled(enabled)
    }

    public func activeGCController(for id: ControllerID?) -> GCController? {
        gcSource.controller(for: id)
    }

    private func startHIDSource() {
        let signalYield: @Sendable (RawInputSignal) -> Void = { [signalContinuation] signal in
            signalContinuation.yield(signal)
        }
        let onHIDInventoryChange: @Sendable () -> Void = { [weak self] in
            self?.gcSource.publishCurrentInventory()
        }

        hidSource.start(
            onSignal: signalYield,
            onDeviceInventoryChange: onHIDInventoryChange
        )
    }

    private func registerWakeObserver() {
        let token = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            self?.handleSystemDidWake()
        }

        lock.lock()
        if let previous = wakeObserverToken {
            NSWorkspace.shared.notificationCenter.removeObserver(previous)
        }
        wakeObserverToken = token
        lock.unlock()
    }

    private func handleSystemDidWake() {
        lock.lock()
        let active = isStarted
        lock.unlock()

        guard active else { return }

        // Silent reconnect (D-08): never request or post OS notifications.
        logger.info("macOS woke from sleep; flushing TriggerEngine and navigation state silently")
        signalContinuation.yield(.systemDidWake)
        navigationContinuation.yield(.resetAllInputs)
        startHIDSource()
        gcSource.rescanConnectedControllers()
    }

    private func resolveTransportHint(
        controllerName: String,
        hasBattery: Bool
    ) -> ControllerTransport? {
        let hints = hidSource.transportHints().filter { $0.transport != .unknown }
        guard !hints.isEmpty else {
            return hasBattery ? .bluetooth : .usb
        }

        let normalizedTarget = controllerName
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        if !normalizedTarget.isEmpty,
           let matched = hints.first(where: { hint in
               let candidate = hint.productName
                   .trimmingCharacters(in: .whitespacesAndNewlines)
                   .lowercased()
               return !candidate.isEmpty
                   && (candidate == normalizedTarget
                       || candidate.contains(normalizedTarget)
                       || normalizedTarget.contains(candidate))
           }) {
            return matched.transport
        }

        let distinctTransports = Set(hints.map(\.transport))
        if distinctTransports.count == 1, let soleTransport = distinctTransports.first {
            return soleTransport
        }

        return hasBattery ? .bluetooth : .usb
    }
}
