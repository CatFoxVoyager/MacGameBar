import Foundation
import Observation
import OSLog
import MacGameBarCore

private enum DefaultsKey {
    static let fallbackChordPreset = "com.macgamebar.settings.fallbackChordPreset"
    static let diagnosticSoundEnabled = "com.macgamebar.settings.diagnosticSoundEnabled"
    static let diagnosticBannerEnabled = "com.macgamebar.settings.diagnosticBannerEnabled"
}

private final class NoOpControllerInputService: ControllerInputServing, Sendable {
    var signalStream: AsyncStream<RawInputSignal> {
        AsyncStream { continuation in
            continuation.finish()
        }
    }

    var controllersStream: AsyncStream<[ControllerSnapshot]> {
        AsyncStream { continuation in
            continuation.finish()
        }
    }

    func start() {}
    func stop() {}
    func refreshHIDMonitoring() {}
}

private struct NoOpPermissionsChecker: PermissionsChecking {
    func inputMonitoringStatus() -> InputMonitoringStatus {
        .unknown
    }

    func requestInputMonitoringAccess() -> Bool {
        false
    }

    func openInputMonitoringSettings() {}
    func openGameControllerSettings() {}
}

private struct NoOpLoginItemManager: LoginItemManaging {
    func currentStatus() -> LoginItemStatus {
        .notRegistered
    }

    func setEnabled(_ enabled: Bool) throws {}
    func openLoginItemsSettings() {}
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
    private let userDefaults: UserDefaults

    private var controllersTask: Task<Void, Never>?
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
        userDefaults: UserDefaults = .standard,
        bundlePath: String = Bundle.main.bundlePath,
        homeDirectory: String = NSHomeDirectory()
    ) {
        let resolvedInputService = inputService ?? NoOpControllerInputService()
        let resolvedPermissionsChecker = permissionsChecker ?? NoOpPermissionsChecker()
        let resolvedLoginItemManager = loginItemManager ?? NoOpLoginItemManager()

        self.inputService = resolvedInputService
        self.permissionsChecker = resolvedPermissionsChecker
        self.loginItemManager = resolvedLoginItemManager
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
                self.connectedControllers = snapshots
                if let activeID = self.activeControllerID,
                   !snapshots.contains(where: { $0.id == activeID }) {
                    self.activeControllerID = snapshots.first?.id
                }
            }
        }

        inputService.start()
        logger.info("AgentCoordinator started (inApplications=\(self.isInstalledInApplications, privacy: .public))")
    }

    public func stop() {
        guard isRunning else { return }
        controllersTask?.cancel()
        controllersTask = nil
        pulseResetTask?.cancel()
        pulseResetTask = nil
        inputService.stop()
        isPulsing = false
        isRunning = false
        logger.info("AgentCoordinator stopped")
    }

    public func refreshSystemStatuses() {
        permissionsStatus = permissionsChecker.inputMonitoringStatus()
        loginItemStatus = loginItemManager.currentStatus()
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
        logger.info("Updated fallback chord preset to \(preset.rawValue, privacy: .public)")
    }

    public func setDiagnosticSoundEnabled(_ enabled: Bool) {
        settings.diagnosticSoundEnabled = enabled
        userDefaults.set(enabled, forKey: DefaultsKey.diagnosticSoundEnabled)
    }

    public func setDiagnosticBannerEnabled(_ enabled: Bool) {
        settings.diagnosticBannerEnabled = enabled
        userDefaults.set(enabled, forKey: DefaultsKey.diagnosticBannerEnabled)
    }

    public func clearTriggerLog() {
        triggerLog.clear()
    }

    public func requestInputMonitoringAccess() {
        _ = permissionsChecker.requestInputMonitoringAccess()
        permissionsStatus = permissionsChecker.inputMonitoringStatus()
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
        isPulsing = true

        pulseResetTask?.cancel()
        pulseResetTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard let self, !Task.isCancelled else { return }
            self.isPulsing = false
        }

        logger.notice(
            "Trigger recorded: kind=\(event.kind.displayName, privacy: .public) source=\(event.source.displayName, privacy: .public) holdMs=\(event.holdDurationMs, privacy: .public)"
        )
    }
}
