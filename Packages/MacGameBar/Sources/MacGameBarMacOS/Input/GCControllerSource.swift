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
    private var controllersByID: [ControllerID: GCController] = [:]
    private var onSignalHandler: (@Sendable (RawInputSignal) -> Void)?
    private var onInventoryChangeHandler: (@Sendable ([ControllerSnapshot]) -> Void)?
    private var onNavigationSignalHandler: (@Sendable (NavigationInputSignal) -> Void)?
    private var transportHintProvider: TransportHintProvider?
    private var isNavigationForwardingEnabled = false
    private var isStarted = false

    public init() {}

    deinit {
        stop()
    }

    public func start(
        onSignal: @escaping @Sendable (RawInputSignal) -> Void,
        onInventoryChange: @escaping @Sendable ([ControllerSnapshot]) -> Void,
        onNavigationSignal: (@Sendable (NavigationInputSignal) -> Void)? = nil,
        transportHintProvider: TransportHintProvider? = nil
    ) {
        stop()

        // CRITICAL: Must be enabled before scanning or observing controllers so the
        // background LSUIElement menu-bar agent receives Xbox input while unfocused.
        GCController.shouldMonitorBackgroundEvents = true

        lock.lock()
        onSignalHandler = onSignal
        onInventoryChangeHandler = onInventoryChange
        onNavigationSignalHandler = onNavigationSignal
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
        onNavigationSignalHandler = nil
        transportHintProvider = nil
        controllerIDs.removeAll()
        controllersByID.removeAll()
        isNavigationForwardingEnabled = false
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

    public func setNavigationForwardingEnabled(_ enabled: Bool) {
        lock.lock()
        let wasEnabled = isNavigationForwardingEnabled
        isNavigationForwardingEnabled = enabled
        let navigationHandler = onNavigationSignalHandler
        lock.unlock()

        if wasEnabled && !enabled {
            navigationHandler?(.resetAllInputs)
        }
    }

    public func controller(for id: ControllerID?) -> GCController? {
        lock.lock()
        let matched: GCController?
        if let id, let exact = controllersByID[id] {
            matched = exact
        } else {
            matched = controllersByID.values.first
        }
        lock.unlock()

        return matched ?? GCController.controllers().first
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
        let activeIDs = Set(controllerIDs.values)
        controllersByID = controllersByID.filter { activeIDs.contains($0.key) }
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
        if let removedID {
            controllersByID.removeValue(forKey: removedID)
        }
        let signalHandler = onSignalHandler
        let navigationHandler = isNavigationForwardingEnabled ? onNavigationSignalHandler : nil
        lock.unlock()

        let controllerID = removedID ?? ControllerID(rawValue: "gc:\(UInt(bitPattern: objectID))")
        let name = resolvedControllerName(for: controller)
        logger.info("Controller disconnected: \(name, privacy: .public)")

        navigationHandler?(.resetAllInputs)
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
        gamepad.leftShoulder.pressedChangedHandler = { [weak self] _, _, pressed in
            onSignal(.chordButtonChanged(controllerID: id, button: .leftShoulder, isPressed: pressed))
            if let navHandler = self?.activeNavigationHandler() {
                navHandler(.buttonChanged(controllerID: id, button: .lb, isPressed: pressed))
            }
        }
        gamepad.rightShoulder.pressedChangedHandler = { [weak self] _, _, pressed in
            onSignal(.chordButtonChanged(controllerID: id, button: .rightShoulder, isPressed: pressed))
            if let navHandler = self?.activeNavigationHandler() {
                navHandler(.buttonChanged(controllerID: id, button: .rb, isPressed: pressed))
            }
        }
        gamepad.leftThumbstickButton?.pressedChangedHandler = { _, _, pressed in
            onSignal(.chordButtonChanged(controllerID: id, button: .leftThumbstickButton, isPressed: pressed))
        }

        // Active-only navigation streaming (D-06, T-02-04): O(1) immediate return while overlay is hidden.
        gamepad.dpad.valueChangedHandler = { [weak self] _, xValue, yValue in
            guard let navHandler = self?.activeNavigationHandler() else { return }
            let direction = Self.resolvedDPadDirection(x: xValue, y: yValue)
            navHandler(.dpadChanged(controllerID: id, direction: direction))
        }
        gamepad.leftThumbstick.valueChangedHandler = { [weak self] _, xValue, yValue in
            guard let navHandler = self?.activeNavigationHandler() else { return }
            navHandler(.leftStickChanged(controllerID: id, x: Double(xValue), y: Double(yValue)))
        }
        gamepad.buttonA.pressedChangedHandler = { [weak self] _, _, pressed in
            guard let navHandler = self?.activeNavigationHandler() else { return }
            navHandler(.buttonChanged(controllerID: id, button: .a, isPressed: pressed))
        }
        gamepad.buttonB.pressedChangedHandler = { [weak self] _, _, pressed in
            guard let navHandler = self?.activeNavigationHandler() else { return }
            navHandler(.buttonChanged(controllerID: id, button: .b, isPressed: pressed))
        }
        gamepad.buttonX.pressedChangedHandler = { [weak self] _, _, pressed in
            guard let navHandler = self?.activeNavigationHandler() else { return }
            navHandler(.buttonChanged(controllerID: id, button: .x, isPressed: pressed))
        }
        gamepad.buttonY.pressedChangedHandler = { [weak self] _, _, pressed in
            guard let navHandler = self?.activeNavigationHandler() else { return }
            navHandler(.buttonChanged(controllerID: id, button: .y, isPressed: pressed))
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
        gamepad.dpad.valueChangedHandler = nil
        gamepad.leftThumbstick.valueChangedHandler = nil
        gamepad.buttonA.pressedChangedHandler = nil
        gamepad.buttonB.pressedChangedHandler = nil
        gamepad.buttonX.pressedChangedHandler = nil
        gamepad.buttonY.pressedChangedHandler = nil
    }

    private func activeNavigationHandler() -> (@Sendable (NavigationInputSignal) -> Void)? {
        lock.lock()
        let handler = isNavigationForwardingEnabled ? onNavigationSignalHandler : nil
        lock.unlock()
        return handler
    }

    private static func resolvedDPadDirection(x: Float, y: Float) -> NavigationDirection? {
        let absX = abs(x)
        let absY = abs(y)
        let threshold: Float = 0.25
        guard absX >= threshold || absY >= threshold else {
            return nil
        }

        if absY >= absX {
            return y > 0 ? .up : .down
        }
        return x > 0 ? .right : .left
    }

    private func stableControllerID(for controller: GCController) -> ControllerID {
        let objectID = ObjectIdentifier(controller)
        lock.lock()
        defer { lock.unlock() }

        if let existing = controllerIDs[objectID] {
            controllersByID[existing] = controller
            return existing
        }

        let created = ControllerID(rawValue: "gc:\(UUID().uuidString.lowercased())")
        controllerIDs[objectID] = created
        controllersByID[created] = controller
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
        let state = resolvedBatteryState(for: battery)
        return ControllerBatteryPolicy.resolvedLevel(
            rawLevel: battery.batteryLevel,
            state: state
        )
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
