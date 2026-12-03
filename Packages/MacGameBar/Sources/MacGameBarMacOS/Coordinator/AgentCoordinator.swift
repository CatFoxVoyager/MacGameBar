import Foundation
import Observation
import OSLog
import MacGameBarCore

private enum DefaultsKey {
    static let fallbackChordPreset = "com.macgamebar.settings.fallbackChordPreset"
    static let diagnosticSoundEnabled = "com.macgamebar.settings.diagnosticSoundEnabled"
    static let diagnosticBannerEnabled = "com.macgamebar.settings.diagnosticBannerEnabled"
}

@MainActor
@Observable
public final class AgentCoordinator {
    private let logger = Logger(
        subsystem: "com.macgamebar.MacGameBar",
        category: "AgentCoordinator"
    )
    private let inputService: any ControllerInputServing
    private let permissionsChecker: any PermissionsChecking
    private let loginItemManager: any LoginItemManaging
    private let feedbackService: DiagnosticFeedbackService
    private let clock: any MonotonicClock
    private let userDefaults: UserDefaults

    private var triggerEngine: TriggerEngine
    private var signalTask: Task<Void, Never>?
    private var controllersTask: Task<Void, Never>?
    private var deadlineTask: Task<Void, Never>?
    private var pulseResetTask: Task<Void, Never>?

    public private(set) var connectedControllers: [ControllerSnapshot] = []
    public private(set) var activeControllerID: ControllerID?
    public private(set) var permissionsStatus: InputMonitoringStatus = .unknown
    public private(set) var loginItemStatus: LoginItemStatus = .notRegistered
    public private(set) var settings: AgentSettings
    public private(set) var triggerLog: TriggerLogBuffer = TriggerLogBuffer(maxEntries: 50)
    public private(set) var isPulsing: Bool = false
    public private(set) var isRunning: Bool = false
    public let isInstalledInApplications: Bool

    public var menuBarIconState: MenuBarIconState {
        if isPulsing {
            return .pulsing
        }
        return connectedControllers.isEmpty ? .disconnected : .connected
    }

    public init(
        inputService: (any ControllerInputServing)? = nil,
        permissionsChecker: (any PermissionsChecking)? = nil,
        loginItemManager: (any LoginItemManaging)? = nil,
        feedbackService: DiagnosticFeedbackService? = nil,
        clock: (any MonotonicClock)? = nil,
        userDefaults: UserDefaults = .standard,
        bundlePath: String = Bundle.main.bundlePath,
        homeDirectory: String = NSHomeDirectory()
    ) {
        let resolvedInputService = inputService ?? DualGamepadAdapter()
        let resolvedPermissionsChecker = permissionsChecker ?? PermissionsService()
        let resolvedLoginItemManager = loginItemManager ?? LoginItemService()
        let resolvedFeedbackService = feedbackService ?? DiagnosticFeedbackService()
        let resolvedClock = clock ?? SystemMonotonicClock()

        self.inputService = resolvedInputService
        self.permissionsChecker = resolvedPermissionsChecker
        self.loginItemManager = resolvedLoginItemManager
        self.feedbackService = resolvedFeedbackService
        self.clock = resolvedClock
        self.userDefaults = userDefaults
        self.isInstalledInApplications = ApplicationInstallLocation.isInstalledInApplications(
            bundlePath: bundlePath,
            homeDirectory: homeDirectory
        )

        let persistedPreset = FallbackChordPreset(
            persistedRawValue: userDefaults.string(forKey: DefaultsKey.fallbackChordPreset)
        )
        let soundEnabled = userDefaults.bool(forKey: DefaultsKey.diagnosticSoundEnabled)
        let bannerEnabled = userDefaults.bool(forKey: DefaultsKey.diagnosticBannerEnabled)
        self.settings = AgentSettings(
            fallbackChordPreset: persistedPreset,
            diagnosticSoundEnabled: soundEnabled,
            diagnosticBannerEnabled: bannerEnabled
        )
        self.triggerEngine = TriggerEngine(fallbackChordPreset: persistedPreset)

        self.permissionsStatus = resolvedPermissionsChecker.inputMonitoringStatus()
        self.loginItemStatus = resolvedLoginItemManager.currentStatus()
    }

    public func start() {
        guard !isRunning else { return }
        isRunning = true
        refreshSystemStatuses()

        let controllersStream = inputService.controllersStream
        controllersTask = Task { [weak self] in
            for await snapshots in controllersStream {
                guard let self, !Task.isCancelled else { break }
                self.applyConnectedControllers(snapshots)
            }
        }

        let signalStream = inputService.signalStream
        signalTask = Task { [weak self] in
            for await signal in signalStream {
                guard let self, !Task.isCancelled else { break }
                self.handleRawSignal(signal)
            }
        }

        inputService.start()
        logger.info("AgentCoordinator started (inApplications=\(self.isInstalledInApplications, privacy: .public))")
    }

    public func stop() {
        guard isRunning else { return }

        signalTask?.cancel()
        signalTask = nil
        controllersTask?.cancel()
        controllersTask = nil
        deadlineTask?.cancel()
        deadlineTask = nil
        pulseResetTask?.cancel()
        pulseResetTask = nil

        feedbackService.dismissBanner()
        inputService.stop()
        isPulsing = false
        isRunning = false
        logger.info("AgentCoordinator stopped")
    }

    public func refreshSystemStatuses() {
        let previousPermissions = permissionsStatus
        permissionsStatus = permissionsChecker.inputMonitoringStatus()
        loginItemStatus = loginItemManager.currentStatus()

        if permissionsStatus == .granted && previousPermissions != .granted {
            inputService.refreshHIDMonitoring()
            logger.info("Input Monitoring transitioned to granted; refreshed passive HID monitoring")
        }
    }

    public func setLoginItemEnabled(_ enabled: Bool) {
        do {
            try loginItemManager.setEnabled(enabled)
        } catch {
            logger.error("Failed to update Launch at Login (\(enabled, privacy: .public)): \(error.localizedDescription, privacy: .public)")
        }
        loginItemStatus = loginItemManager.currentStatus()
    }

    public func updateFallbackChordPreset(_ preset: FallbackChordPreset) {
        settings.fallbackChordPreset = preset
        userDefaults.set(preset.rawValue, forKey: DefaultsKey.fallbackChordPreset)
        let outputs = triggerEngine.setFallbackChordPreset(preset)
        processEngineOutputs(outputs)
        logger.info("Updated fallback chord preset to \(preset.rawValue, privacy: .public)")
    }

    public func setDiagnosticSoundEnabled(_ enabled: Bool) {
        settings.diagnosticSoundEnabled = enabled
        userDefaults.set(enabled, forKey: DefaultsKey.diagnosticSoundEnabled)
    }

    public func setDiagnosticBannerEnabled(_ enabled: Bool) {
        settings.diagnosticBannerEnabled = enabled
        userDefaults.set(enabled, forKey: DefaultsKey.diagnosticBannerEnabled)
        if !enabled {
            feedbackService.dismissBanner()
        }
    }

    public func clearTriggerLog() {
        triggerLog.clear()
    }

    public func requestInputMonitoringAccess() {
        let granted = permissionsChecker.requestInputMonitoringAccess()
        let updatedStatus = permissionsChecker.inputMonitoringStatus()
        permissionsStatus = granted ? .granted : updatedStatus
        if permissionsStatus == .granted {
            inputService.refreshHIDMonitoring()
        }
    }

    public func openInputMonitoringSettings() {
        permissionsChecker.openInputMonitoringSettings()
    }

    public func openGameControllerSettings() {
        permissionsChecker.openGameControllerSettings()
    }

    public func openLoginItemsSettings() {
        loginItemManager.openLoginItemsSettings()
    }

    public func recordDiagnosticTrigger(_ event: TriggerEvent) {
        triggerLog.append(event)
        activeControllerID = event.controllerID
        applyActiveMarkerToConnectedControllers()
        isPulsing = true

        pulseResetTask?.cancel()
        pulseResetTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard let self, !Task.isCancelled else { return }
            self.isPulsing = false
        }

        if settings.diagnosticSoundEnabled || settings.diagnosticBannerEnabled {
            feedbackService.presentFeedback(
                for: event,
                soundEnabled: settings.diagnosticSoundEnabled,
                bannerEnabled: settings.diagnosticBannerEnabled
            )
        }

        logger.notice(
            "Trigger recorded: kind=\(event.kind.displayName, privacy: .public) source=\(event.source.displayName, privacy: .public) controller=\(event.controllerName, privacy: .public) holdMs=\(event.holdDurationMs, privacy: .public)"
        )
    }

    private func handleRawSignal(_ signal: RawInputSignal) {
        let outputs = triggerEngine.handle(
            signal,
            at: clock.now,
            wallDate: clock.wallDate,
            controllerNameResolver: { [weak self] id in
                self?.resolveControllerName(for: id) ?? id.rawValue
            }
        )
        processEngineOutputs(outputs)
    }

    private func processEngineOutputs(_ outputs: [TriggerEngineOutput]) {
        for output in outputs {
            switch output {
            case .trigger(let event):
                let attributed = attributeTriggerEvent(event)
                recordDiagnosticTrigger(attributed)

            case .scheduleTimer(let deadline):
                scheduleDeadlineTask(for: deadline)

            case .cancelTimers:
                deadlineTask?.cancel()
                deadlineTask = nil
            }
        }
    }

    private func scheduleDeadlineTask(for deadline: TimeInterval) {
        deadlineTask?.cancel()
        deadlineTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let remaining = deadline - self.clock.now
                if remaining <= 0 {
                    break
                }
                let sleepNanoseconds = UInt64((remaining * 1_000_000_000.0).rounded(.up))
                try? await Task.sleep(nanoseconds: max(1_000_000, sleepNanoseconds))
            }

            guard let self, !Task.isCancelled else { return }
            self.deadlineTask = nil
            let tickOutputs = self.triggerEngine.tick(
                at: self.clock.now,
                wallDate: self.clock.wallDate,
                controllerNameResolver: { [weak self] id in
                    self?.resolveControllerName(for: id) ?? id.rawValue
                }
            )
            self.processEngineOutputs(tickOutputs)
        }
    }

    private func applyConnectedControllers(_ snapshots: [ControllerSnapshot]) {
        if let activeID = activeControllerID,
           !snapshots.contains(where: { $0.id == activeID }) {
            activeControllerID = snapshots.first?.id
        } else if activeControllerID == nil, snapshots.count == 1 {
            activeControllerID = snapshots.first?.id
        }

        connectedControllers = snapshots.map { snapshot in
            ControllerSnapshot(
                id: snapshot.id,
                name: snapshot.name,
                transport: snapshot.transport,
                batteryLevel: snapshot.batteryLevel,
                batteryState: snapshot.batteryState,
                isActive: snapshot.id == activeControllerID
            )
        }
    }

    private func applyActiveMarkerToConnectedControllers() {
        connectedControllers = connectedControllers.map { snapshot in
            ControllerSnapshot(
                id: snapshot.id,
                name: snapshot.name,
                transport: snapshot.transport,
                batteryLevel: snapshot.batteryLevel,
                batteryState: snapshot.batteryState,
                isActive: snapshot.id == activeControllerID
            )
        }
    }

    private func resolveControllerName(for controllerID: ControllerID) -> String {
        if let exactMatch = connectedControllers.first(where: { $0.id == controllerID }) {
            return exactMatch.name
        }

        if controllerID.rawValue.hasPrefix("hid:") {
            if let attributed = preferredConnectedControllerForHIDAttribution() {
                return attributed.name
            }
            if controllerID.rawValue.hasPrefix("hid:045e:") {
                return "Xbox Wireless Controller"
            }
        }

        return controllerID.rawValue
    }

    private func preferredConnectedControllerForHIDAttribution() -> ControllerSnapshot? {
        if connectedControllers.count == 1 {
            return connectedControllers.first
        }

        if let activeID = activeControllerID,
           let activeMatch = connectedControllers.first(where: { $0.id == activeID }) {
            return activeMatch
        }

        return connectedControllers.first
    }

    private func attributeTriggerEvent(_ event: TriggerEvent) -> TriggerEvent {
        if let exactMatch = connectedControllers.first(where: { $0.id == event.controllerID }) {
            return TriggerEvent(
                id: event.id,
                kind: event.kind,
                source: event.source,
                controllerID: exactMatch.id,
                controllerName: exactMatch.name,
                timestamp: event.timestamp,
                holdDurationMs: event.holdDurationMs
            )
        }

        if event.source == .ioHID,
           let attributed = preferredConnectedControllerForHIDAttribution() {
            return TriggerEvent(
                id: event.id,
                kind: event.kind,
                source: event.source,
                controllerID: attributed.id,
                controllerName: attributed.name,
                timestamp: event.timestamp,
                holdDurationMs: event.holdDurationMs
            )
        }

        return event
    }
}
