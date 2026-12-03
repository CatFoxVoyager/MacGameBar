import Foundation
import GameController
import OSLog
import MacGameBarCore

public final class GCControllerSource: @unchecked Sendable {
    public typealias TransportHintProvider = @Sendable (_ controllerName: String, _ hasBattery: Bool) -> ControllerTransport?

    private let logger = Logger(
        subsystem: "com.macgamebar.MacGameBar",
        category: "GCControllerSource"
    )
    private let handlerQueue = DispatchQueue(
        label: "com.macgamebar.gccontroller",
        qos: .userInteractive
    )
    private let lock = NSLock()

    private var observerTokens: [NSObjectProtocol] = []
    private var controllerIDs: [ObjectIdentifier: ControllerID] = [:]
    private var onSignalHandler: (@Sendable (RawInputSignal) -> Void)?
    private var onInventoryChangeHandler: (@Sendable ([ControllerSnapshot]) -> Void)?
    private var transportHintProvider: TransportHintProvider?
    private var isStarted = false

    public init() {}

    deinit {
        stop()
    }

    public func start(
        onSignal: @escaping @Sendable (RawInputSignal) -> Void,
        onInventoryChange: @escaping @Sendable ([ControllerSnapshot]) -> Void,
        transportHintProvider: TransportHintProvider? = nil
    ) {
        stop()

        // CRITICAL: Must be enabled before scanning or observing controllers so the
        // background LSUIElement menu-bar agent receives Xbox input while unfocused.
        GCController.shouldMonitorBackgroundEvents = true

        lock.lock()
        onSignalHandler = onSignal
        onInventoryChangeHandler = onInventoryChange
        self.transportHintProvider = transportHintProvider
        isStarted = true
        lock.unlock()

        let center = NotificationCenter.default

        let connectToken = center.addObserver(
            forName: .GCControllerDidConnect,
            object: nil,
            queue: nil
        ) { [weak self] notification in
            guard let self, let controller = notification.object as? GCController else { return }
            self.handleDidConnect(controller)
        }

        let disconnectToken = center.addObserver(
            forName: .GCControllerDidDisconnect,
            object: nil,
            queue: nil
        ) { [weak self] notification in
            guard let self, let controller = notification.object as? GCController else { return }
            self.handleDidDisconnect(controller)
        }

        lock.lock()
        observerTokens = [connectToken, disconnectToken]
        lock.unlock()

        let existingControllers = GCController.controllers()
        for controller in existingControllers {
            attach(controller, onSignal: onSignal)
        }

        logger.info("GCControllerSource started (connected=\(existingControllers.count, privacy: .public))")
        publishCurrentInventory()
    }

    public func stop() {
        lock.lock()
        let tokens = observerTokens
        observerTokens.removeAll()
        onSignalHandler = nil
        onInventoryChangeHandler = nil
        transportHintProvider = nil
        controllerIDs.removeAll()
        let wasStarted = isStarted
        isStarted = false
        lock.unlock()

        let center = NotificationCenter.default
        for token in tokens {
            center.removeObserver(token)
        }

        for controller in GCController.controllers() {
            detachHandlers(from: controller)
        }

        if wasStarted {
            logger.info("GCControllerSource stopped")
        }
    }

    public func rescanConnectedControllers() {
        lock.lock()
        let active = isStarted
        let signalHandler = onSignalHandler
        lock.unlock()

        guard active, let signalHandler else { return }

        GCController.shouldMonitorBackgroundEvents = true

        let connected = GCController.controllers()
        let connectedObjectIDs = Set(connected.map(ObjectIdentifier.init))

        lock.lock()
        controllerIDs = controllerIDs.filter { connectedObjectIDs.contains($0.key) }
        lock.unlock()

        for controller in connected {
            attach(controller, onSignal: signalHandler)
        }

        logger.info("Rescanned GCController inventory (connected=\(connected.count, privacy: .public))")
        publishCurrentInventory()
    }

    public func publishCurrentInventory() {
        lock.lock()
        let handler = onInventoryChangeHandler
        lock.unlock()

        guard let handler else { return }
        handler(currentSnapshots())
    }

    public func currentSnapshots() -> [ControllerSnapshot] {
        lock.lock()
        let hintProvider = transportHintProvider
        lock.unlock()

        return GCController.controllers().map { controller in
            let id = stableControllerID(for: controller)
            let name = resolvedControllerName(for: controller)
            let battery = controller.battery
            let hasBattery = battery != nil
            let transport = hintProvider?(name, hasBattery) ?? (hasBattery ? .bluetooth : .usb)
            let batteryLevel = resolvedBatteryLevel(for: battery)
            let batteryState = resolvedBatteryState(for: battery)

            return ControllerSnapshot(
                id: id,
                name: name,
                transport: transport,
                batteryLevel: batteryLevel,
                batteryState: batteryState,
                isActive: false
            )
        }
    }

    private func handleDidConnect(_ controller: GCController) {
        lock.lock()
        let signalHandler = onSignalHandler
        lock.unlock()

        guard let signalHandler else { return }

        attach(controller, onSignal: signalHandler)
        let name = resolvedControllerName(for: controller)
        logger.info("Controller connected: \(name, privacy: .public)")
        publishCurrentInventory()
    }

    private func handleDidDisconnect(_ controller: GCController) {
        detachHandlers(from: controller)

        let objectID = ObjectIdentifier(controller)
        lock.lock()
        let removedID = controllerIDs.removeValue(forKey: objectID)
        let signalHandler = onSignalHandler
        lock.unlock()

        let controllerID = removedID ?? ControllerID(rawValue: "gc:\(UInt(bitPattern: objectID))")
        let name = resolvedControllerName(for: controller)
        logger.info("Controller disconnected: \(name, privacy: .public)")

        signalHandler?(.controllerDisconnected(controllerID: controllerID))
        publishCurrentInventory()
    }

    private func attach(
        _ controller: GCController,
        onSignal: @escaping @Sendable (RawInputSignal) -> Void
    ) {
        controller.handlerQueue = handlerQueue
        let id = stableControllerID(for: controller)

        guard let gamepad = controller.extendedGamepad else {
            logger.debug("Connected GCController has no extendedGamepad profile; skipping button bindings")
            return
        }

        // Request direct buttonHome delivery when macOS permits disabling the system gesture.
        gamepad.buttonHome?.preferredSystemGestureState = .disabled
        gamepad.buttonHome?.pressedChangedHandler = { _, _, pressed in
            onSignal(
                .guideButtonChanged(
                    controllerID: id,
                    isPressed: pressed,
                    source: .gcController,
                    transportHint: nil
                )
            )
        }

        // Bind all 5 buttons referenced by curated FallbackChordPreset options (D-05).
        gamepad.buttonOptions?.pressedChangedHandler = { _, _, pressed in
            onSignal(.chordButtonChanged(controllerID: id, button: .view, isPressed: pressed))
        }
        gamepad.buttonMenu.pressedChangedHandler = { _, _, pressed in
            onSignal(.chordButtonChanged(controllerID: id, button: .menu, isPressed: pressed))
        }
        gamepad.leftShoulder.pressedChangedHandler = { _, _, pressed in
            onSignal(.chordButtonChanged(controllerID: id, button: .leftShoulder, isPressed: pressed))
        }
        gamepad.rightShoulder.pressedChangedHandler = { _, _, pressed in
            onSignal(.chordButtonChanged(controllerID: id, button: .rightShoulder, isPressed: pressed))
        }
        gamepad.leftThumbstickButton?.pressedChangedHandler = { _, _, pressed in
            onSignal(.chordButtonChanged(controllerID: id, button: .leftThumbstickButton, isPressed: pressed))
        }
    }

    private func detachHandlers(from controller: GCController) {
        guard let gamepad = controller.extendedGamepad else { return }
        gamepad.buttonHome?.pressedChangedHandler = nil
        gamepad.buttonOptions?.pressedChangedHandler = nil
        gamepad.buttonMenu.pressedChangedHandler = nil
        gamepad.leftShoulder.pressedChangedHandler = nil
        gamepad.rightShoulder.pressedChangedHandler = nil
        gamepad.leftThumbstickButton?.pressedChangedHandler = nil
    }

    private func stableControllerID(for controller: GCController) -> ControllerID {
        let objectID = ObjectIdentifier(controller)
        lock.lock()
        defer { lock.unlock() }

        if let existing = controllerIDs[objectID] {
            return existing
        }

        let created = ControllerID(rawValue: "gc:\(UUID().uuidString.lowercased())")
        controllerIDs[objectID] = created
        return created
    }

    private func resolvedControllerName(for controller: GCController) -> String {
        if let vendorName = controller.vendorName?.trimmingCharacters(in: .whitespacesAndNewlines),
           !vendorName.isEmpty {
            return vendorName
        }

        let category = controller.productCategory.trimmingCharacters(in: .whitespacesAndNewlines)
        if !category.isEmpty {
            return category
        }

        return "Xbox Controller"
    }

    private func resolvedBatteryLevel(for battery: GCDeviceBattery?) -> Float? {
        guard let battery else { return nil }
        let level = battery.batteryLevel
        if level < 0 {
            return nil
        }
        return min(max(level, 0.0), 1.0)
    }

    private func resolvedBatteryState(for battery: GCDeviceBattery?) -> ControllerBatteryState {
        guard let battery else { return .unknown }
        switch battery.batteryState {
        case .unknown:
            return .unknown
        case .discharging:
            return .discharging
        case .charging:
            return .charging
        case .full:
            return .full
        @unknown default:
            return .unknown
        }
    }
}
