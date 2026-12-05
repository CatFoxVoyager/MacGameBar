import AppKit
import Foundation
import GameController
import Observation
import OSLog
import MacGameBarCore

private enum DefaultsKey {
    static let fallbackChordPreset = "com.macgamebar.settings.fallbackChordPreset"
    static let diagnosticSoundEnabled = "com.macgamebar.settings.diagnosticSoundEnabled"
    static let diagnosticBannerEnabled = "com.macgamebar.settings.diagnosticBannerEnabled"
    static let uiAudioFeedbackEnabled = "com.macgamebar.settings.uiAudioFeedbackEnabled"
    static let hapticFeedbackEnabled = "com.macgamebar.settings.hapticFeedbackEnabled"
    static let elevatedOverlayLevel = "com.macgamebar.settings.elevatedOverlayLevel"
    static let xboxBackendKind = "com.macgamebar.settings.xboxBackendKind"
    static let showXboxGuideHint = "com.macgamebar.settings.showXboxGuideHint"
    static let xboxGuideHintShownOnce = "com.macgamebar.settings.xboxGuideHintShownOnce"
    static let xboxLastLaunchTimestamps = "com.macgamebar.history.xboxLastLaunchTimestamps"
    static let steamBigPictureLastPlayed = "com.macgamebar.history.steamBigPictureLastPlayed"
    static let hasCompletedOnboarding = "com.macgamebar.onboarding.hasCompletedOnboarding"
    static let macOSConflictAcknowledged = "com.macgamebar.onboarding.macOSConflictAcknowledged"
    static let steamConflictAcknowledged = "com.macgamebar.onboarding.steamConflictAcknowledged"
    static let defaultOverlayStyle = "com.macgamebar.settings.defaultOverlayStyle"
    static let tvModeEnabled = "com.macgamebar.settings.tvModeEnabled"
    static let autoDoNotDisturbInGames = "com.macgamebar.settings.autoDoNotDisturbInGames"
}

@MainActor
@Observable
public final class AgentCoordinator {
    private static let pointerControllerID = ControllerID(rawValue: "pointer:ui")

    private let logger = Logger(
        subsystem: "com.macgamebar.MacGameBar",
        category: "AgentCoordinator"
    )
    private let inputService: any ControllerInputServing
    private let permissionsChecker: any PermissionsChecking
    private let loginItemManager: any LoginItemManaging
    private let feedbackService: DiagnosticFeedbackService
    private let overlayController: OverlayPanelController
    private let uiFeedbackService: FeedbackService
    private let steamProvider: SteamGameProvider
    private let steamLauncher: any SteamLaunching
    private let chromiumRunner: any XboxSessionRunning
    private let wkWebViewRunner: any XboxSessionRunning
    private let greenlightRunner: any XboxSessionRunning
    private let remotePlayDiagnostics: any RemotePlayDiagnosing
    private let xboxEnvironmentProvider: @Sendable () -> XboxRuntimeEnvironment
    private let sessionManager: any SessionManaging
    private let updateChecker: any UpdateChecking
    private let onboardingWindowController: OnboardingWindowController
    private let systemAudioController: any SystemAudioControlling
    private let gamingFocusManager: any GamingFocusManaging
    private let clock: any MonotonicClock
    private let userDefaults: UserDefaults

    private var triggerEngine: TriggerEngine
    private var appStateMachine: AppStateMachine
    private var quitLifecycleEngine: SessionLifecycleEngine = SessionLifecycleEngine()
    private var signalTask: Task<Void, Never>?
    private var controllersTask: Task<Void, Never>?
    private var navigationTask: Task<Void, Never>?
    private var deadlineTask: Task<Void, Never>?
    private var navigationDeadlineTask: Task<Void, Never>?
    private var pulseResetTask: Task<Void, Never>?
    private var steamUpdatesTask: Task<Void, Never>?
    private var steamScanTask: Task<Void, Never>?
    private var xboxDiagnosticsTask: Task<Void, Never>?
    private var launchTask: Task<Void, Never>?
    private var sessionsTask: Task<Void, Never>?
    private var autoReturnTask: Task<Void, Never>?
    private var quitPollTask: Task<Void, Never>?
    private var onboardingPollTask: Task<Void, Never>?
    private var livePreviewRefreshTask: Task<Void, Never>?
    private var gamingFocusTask: Task<Void, Never>?
    private var pressedHubShoulderButtons: [ControllerID: Set<NavigationButton>] = [:]
    private var launchGeneration: UInt64 = 0
    private var suppressPreviousAppRestoreOnNextDismiss: Bool = false
    private var hasShownXboxGuideHintOnce: Bool = false

    public private(set) var connectedControllers: [ControllerSnapshot] = []
    public private(set) var activeControllerID: ControllerID?
    public private(set) var permissionsStatus: InputMonitoringStatus = .unknown
    public private(set) var accessibilityStatus: AccessibilityStatus = .notGranted
    public private(set) var loginItemStatus: LoginItemStatus = .notRegistered
    public private(set) var settings: AgentSettings
    public private(set) var triggerLog: TriggerLogBuffer = TriggerLogBuffer(maxEntries: 50)
    public private(set) var isPulsing: Bool = false
    public private(set) var isRunning: Bool = false
    public let installLocationStatus: InstallLocationStatus
    public let isInstalledInApplications: Bool
    public private(set) var isOnboardingWindowVisible: Bool = false
    public private(set) var onboardingStep: OnboardingStep = .installLocation

    public private(set) var overlayPresentation: OverlayPresentation = .hidden
    public private(set) var activeModal: OverlayModal = .none
    public private(set) var focusedNodeID: FocusNodeID?
    public private(set) var activeGlyphPrompts: [XboxGlyphPrompt] = []
    public private(set) var overlayStatusMessage: String?

    public private(set) var steamGames: [GameCatalogItem] = []
    public private(set) var isScanningSteamLibrary: Bool = false
    public private(set) var isSteamInstalled: Bool = false
    public private(set) var launchProgress: LaunchProgressState = .idle
    public let artworkCache: ArtworkCacheService

    public private(set) var activeXboxStream: XboxActiveStreamSession?
    public private(set) var xboxLivePreviewImages: [XboxStreamMode: NSImage] = [:]
    public private(set) var xboxRuntimeEnvironment: XboxRuntimeEnvironment
    public private(set) var resolvedXboxBackend: XboxBackendSelectionResult
    public private(set) var remotePlayDiagnosticState: RemotePlayDiagnosticState = .idle
    public private(set) var lastXboxLaunchTimestamps: [XboxStreamMode: Date] = [:]
    public private(set) var steamBigPictureLastPlayed: Date?
    public private(set) var activeSessions: [ActiveGameSession] = []
    public private(set) var selectedHubTab: HubFilterTab = .continuePlaying
    public private(set) var sessionQuitPhase: SessionQuitPhase = .idle
    public private(set) var systemAudioState: SystemAudioState = .unavailable
    public private(set) var gamingFocusState: GamingFocusState = .inactive
    public private(set) var gamingFocusShortcutStatus: GamingFocusShortcutStatus = .unknown

    public var continuePlayingItems: [GameCatalogItem] {
        UnifiedLibraryService.continuePlayingItems(
            steamGames: steamGames,
            lastXboxLaunchTimestamps: lastXboxLaunchTimestamps,
            steamBigPictureLastPlayed: steamBigPictureLastPlayed
        )
    }

    public func hubCatalogItems(for tab: HubFilterTab) -> [GameCatalogItem] {
        UnifiedLibraryService.hubCatalogItems(
            for: tab,
            steamGames: steamGames,
            lastXboxLaunchTimestamps: lastXboxLaunchTimestamps,
            steamBigPictureLastPlayed: steamBigPictureLastPlayed,
            activeSessions: activeSessions
        )
    }

    public var isOverlayVisible: Bool {
        overlayPresentation.isVisible
    }

    public func livePreviewImage(for ecosystem: GameEcosystem) -> NSImage? {
        switch ecosystem {
        case .xboxCloud:
            return xboxLivePreviewImages[.cloudGaming]
        case .xboxRemotePlay:
            return xboxLivePreviewImages[.remotePlay]
        case .steam:
            return nil
        }
    }

    public func livePreviewImage(for mode: XboxStreamMode) -> NSImage? {
        xboxLivePreviewImages[mode]
    }

    public var menuBarIconState: MenuBarIconState {
        if isPulsing {
            return .pulsing
        }
        return connectedControllers.isEmpty ? .disconnected : .connected
    }

    public var updateCheckCapability: UpdateCheckCapability {
        updateChecker.capability
    }

    public var onboardingSnapshot: OnboardingSnapshot {
        OnboardingSnapshot(
            installLocation: installLocationStatus,
            inputMonitoring: permissionsStatus,
            accessibility: accessibilityStatus,
            macOSConflictAcknowledged: settings.macOSConflictAcknowledged,
            steamConflictAcknowledged: settings.steamConflictAcknowledged,
            loginItemStatus: loginItemStatus,
            connectedControllerCount: connectedControllers.count,
            hasCompletedOnboarding: settings.hasCompletedOnboarding
        )
    }

    public init(
        inputService: (any ControllerInputServing)? = nil,
        permissionsChecker: (any PermissionsChecking)? = nil,
        loginItemManager: (any LoginItemManaging)? = nil,
        feedbackService: DiagnosticFeedbackService? = nil,
        overlayController: OverlayPanelController? = nil,
        uiFeedbackService: FeedbackService? = nil,
        steamProvider: SteamGameProvider? = nil,
        steamLauncher: (any SteamLaunching)? = nil,
        artworkCacheService: ArtworkCacheService? = nil,
        chromiumRunner: (any XboxSessionRunning)? = nil,
        wkWebViewRunner: (any XboxSessionRunning)? = nil,
        greenlightRunner: (any XboxSessionRunning)? = nil,
        remotePlayDiagnostics: (any RemotePlayDiagnosing)? = nil,
        xboxEnvironmentProvider: (@Sendable () -> XboxRuntimeEnvironment)? = nil,
        sessionManager: (any SessionManaging)? = nil,
        updateChecker: (any UpdateChecking)? = nil,
        onboardingWindowController: OnboardingWindowController? = nil,
        systemAudioController: (any SystemAudioControlling)? = nil,
        gamingFocusManager: (any GamingFocusManaging)? = nil,
        clock: (any MonotonicClock)? = nil,
        userDefaults: UserDefaults = .standard,
        bundlePath: String = Bundle.main.bundlePath,
        homeDirectory: String = NSHomeDirectory()
    ) {
        let resolvedInputService = inputService ?? DualGamepadAdapter()
        let resolvedPermissionsChecker = permissionsChecker ?? PermissionsService()
        let resolvedLoginItemManager = loginItemManager ?? LoginItemService()
        let resolvedFeedbackService = feedbackService ?? DiagnosticFeedbackService()
        let resolvedOverlayController = overlayController ?? OverlayPanelController()
        let resolvedUIFeedbackService = uiFeedbackService ?? FeedbackService()
        let resolvedArtworkCache = artworkCacheService ?? ArtworkCacheService()
        let resolvedSteamProvider = steamProvider ?? SteamGameProvider(userDefaults: userDefaults)
        let resolvedSteamLauncher = steamLauncher ?? SteamLauncherService()
        let resolvedChromiumRunner = chromiumRunner ?? ChromiumAppModeSessionRunner(homeDirectory: homeDirectory)
        let resolvedWKWebViewRunner = wkWebViewRunner ?? WKWebViewSessionRunner()
        let resolvedGreenlightRunner = greenlightRunner ?? GreenlightSidecarRunner(homeDirectory: homeDirectory)
        let resolvedRemotePlayDiagnostics = remotePlayDiagnostics ?? RemotePlayDiagnosticsService()
        let resolvedXboxEnvironmentProvider = xboxEnvironmentProvider ?? {
            ChromiumBrowserDetector.detectRuntimeEnvironment(homeDirectory: homeDirectory)
        }
        let resolvedClock = clock ?? SystemMonotonicClock()
        let resolvedSessionManager: any SessionManaging = sessionManager ?? SessionManagerService(
            xboxFocusHandler: { session in
                switch session.backendKind {
                case .chromiumAppMode:
                    return await resolvedChromiumRunner.focusSession(session)
                case .wkWebView, .auto:
                    return await resolvedWKWebViewRunner.focusSession(session)
                case .greenlightSidecar:
                    return await resolvedGreenlightRunner.focusSession(session)
                }
            },
            xboxTerminateHandler: { session in
                switch session.backendKind {
                case .chromiumAppMode:
                    await resolvedChromiumRunner.terminateSession(session)
                case .wkWebView, .auto:
                    await resolvedWKWebViewRunner.terminateSession(session)
                case .greenlightSidecar:
                    await resolvedGreenlightRunner.terminateSession(session)
                }
            },
            clock: resolvedClock
        )

        let resolvedUpdateChecker: any UpdateChecking = updateChecker ?? UpdateService()
        let resolvedOnboardingWindowController = onboardingWindowController ?? OnboardingWindowController()
        let resolvedSystemAudioController: any SystemAudioControlling = systemAudioController ?? SystemAudioService()
        let resolvedGamingFocusManager: any GamingFocusManaging = gamingFocusManager ?? GamingFocusService()

        self.inputService = resolvedInputService
        self.permissionsChecker = resolvedPermissionsChecker
        self.loginItemManager = resolvedLoginItemManager
        self.feedbackService = resolvedFeedbackService
        self.overlayController = resolvedOverlayController
        self.uiFeedbackService = resolvedUIFeedbackService
        self.artworkCache = resolvedArtworkCache
        self.steamProvider = resolvedSteamProvider
        self.steamLauncher = resolvedSteamLauncher
        self.chromiumRunner = resolvedChromiumRunner
        self.wkWebViewRunner = resolvedWKWebViewRunner
        self.greenlightRunner = resolvedGreenlightRunner
        self.remotePlayDiagnostics = resolvedRemotePlayDiagnostics
        self.xboxEnvironmentProvider = resolvedXboxEnvironmentProvider
        self.sessionManager = resolvedSessionManager
        self.updateChecker = resolvedUpdateChecker
        self.onboardingWindowController = resolvedOnboardingWindowController
        self.systemAudioController = resolvedSystemAudioController
        self.gamingFocusManager = resolvedGamingFocusManager
        self.clock = resolvedClock
        self.userDefaults = userDefaults
        let evaluatedInstallLocation = InstallLocationPolicy.evaluate(
            bundlePath: bundlePath,
            homeDirectory: homeDirectory
        )
        self.installLocationStatus = evaluatedInstallLocation
        self.isInstalledInApplications = evaluatedInstallLocation.isInstalledInApplications
        self.isSteamInstalled = resolvedSteamLauncher.isSteamInstalled()

        let persistedPreset = FallbackChordPreset(
            persistedRawValue: userDefaults.string(forKey: DefaultsKey.fallbackChordPreset)
        )
        let soundEnabled = userDefaults.bool(forKey: DefaultsKey.diagnosticSoundEnabled)
        let bannerEnabled = userDefaults.bool(forKey: DefaultsKey.diagnosticBannerEnabled)
        let uiAudioEnabled = userDefaults.object(forKey: DefaultsKey.uiAudioFeedbackEnabled) as? Bool ?? true
        let hapticsEnabled = userDefaults.object(forKey: DefaultsKey.hapticFeedbackEnabled) as? Bool ?? true
        let elevatedOverlay = userDefaults.bool(forKey: DefaultsKey.elevatedOverlayLevel)
        let persistedXboxBackend = XboxStreamingBackendKind(
            persistedRawValue: userDefaults.string(forKey: DefaultsKey.xboxBackendKind)
        )
        let showXboxGuideHint = userDefaults.object(forKey: DefaultsKey.showXboxGuideHint) as? Bool ?? true
        let hasCompletedOnboarding = userDefaults.bool(forKey: DefaultsKey.hasCompletedOnboarding)
        let macOSConflictAcknowledged = userDefaults.bool(forKey: DefaultsKey.macOSConflictAcknowledged)
        let steamConflictAcknowledged = userDefaults.bool(forKey: DefaultsKey.steamConflictAcknowledged)
        let persistedOverlayStyle = DefaultOverlayStyle(
            persistedRawValue: userDefaults.string(forKey: DefaultsKey.defaultOverlayStyle)
        )
        let tvModeEnabled = userDefaults.bool(forKey: DefaultsKey.tvModeEnabled)
        let autoDoNotDisturbInGames = userDefaults.bool(forKey: DefaultsKey.autoDoNotDisturbInGames)

        self.hasShownXboxGuideHintOnce = userDefaults.bool(forKey: DefaultsKey.xboxGuideHintShownOnce)
        self.lastXboxLaunchTimestamps = Self.loadXboxLaunchTimestamps(from: userDefaults)
        self.steamBigPictureLastPlayed = Self.loadSteamBigPictureLastPlayed(from: userDefaults)
        self.activeSessions = resolvedSessionManager.currentSessions()

        let initialXboxEnvironment = resolvedXboxEnvironmentProvider()
        self.xboxRuntimeEnvironment = initialXboxEnvironment
        self.resolvedXboxBackend = XboxBackendSelectionPolicy.resolve(
            preference: persistedXboxBackend,
            environment: initialXboxEnvironment
        )

        self.settings = AgentSettings(
            fallbackChordPreset: persistedPreset,
            diagnosticSoundEnabled: soundEnabled,
            diagnosticBannerEnabled: bannerEnabled,
            uiAudioFeedbackEnabled: uiAudioEnabled,
            hapticFeedbackEnabled: hapticsEnabled,
            elevatedOverlayLevel: elevatedOverlay,
            xboxBackendKind: persistedXboxBackend,
            showXboxGuideHint: showXboxGuideHint,
            hasCompletedOnboarding: hasCompletedOnboarding,
            macOSConflictAcknowledged: macOSConflictAcknowledged,
            steamConflictAcknowledged: steamConflictAcknowledged,
            defaultOverlayStyle: persistedOverlayStyle,
            tvModeEnabled: tvModeEnabled,
            autoDoNotDisturbInGames: autoDoNotDisturbInGames
        )
        self.triggerEngine = TriggerEngine(fallbackChordPreset: persistedPreset)
        self.appStateMachine = AppStateMachine(
            defaultSummonPresentation: persistedOverlayStyle.presentation
        )
        resolvedOverlayController.setElevatedLevel(elevatedOverlay)
        resolvedOverlayController.setTVModeEnabled(tvModeEnabled, animated: false)

        self.permissionsStatus = resolvedPermissionsChecker.inputMonitoringStatus()
        self.accessibilityStatus = resolvedPermissionsChecker.accessibilityStatus()
        self.loginItemStatus = resolvedLoginItemManager.currentStatus()
        self.systemAudioState = resolvedSystemAudioController.currentState()
        syncOverlayState()
    }

    public func start() {
        guard !isRunning else { return }
        isRunning = true
        refreshSystemStatuses()

        overlayController.onRequestDismiss = { [weak self] in
            self?.dismissOverlay()
        }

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

        let navigationStream = inputService.navigationStream
        navigationTask = Task { [weak self] in
            for await signal in navigationStream {
                guard let self, !Task.isCancelled else { break }
                self.handleNavigationSignal(signal)
            }
        }

        let steamStream = steamProvider.updatesStream
        steamUpdatesTask = Task { [weak self] in
            for await games in steamStream {
                guard let self, !Task.isCancelled else { break }
                self.steamGames = games
                self.isSteamInstalled = self.steamLauncher.isSteamInstalled()
            }
        }

        let sessionsStream = sessionManager.sessionsStream
        sessionsTask = Task { [weak self] in
            for await sessions in sessionsStream {
                guard let self, !Task.isCancelled else { break }
                self.applyActiveSessionsUpdate(sessions)
            }
        }

        let autoReturnStream = sessionManager.autoReturnStream
        autoReturnTask = Task { [weak self] in
            for await exitedSession in autoReturnStream {
                guard let self, !Task.isCancelled else { break }
                self.handleAutoReturnForExitedSession(exitedSession)
            }
        }

        sessionManager.setOverlayVisibility(overlayPresentation.isVisible)
        sessionManager.start()
        steamProvider.startWatching()
        refreshSteamLibrary(showStatusToast: false)
        refreshGamingFocusShortcutStatus()

        inputService.start()
        logger.info("AgentCoordinator started (inApplications=\(self.isInstalledInApplications, privacy: .public))")

        let skipOnboarding = ProcessInfo.processInfo.environment["MACGAMEBAR_SKIP_ONBOARDING"] == "1"
        if !settings.hasCompletedOnboarding && !skipOnboarding && onboardingWindowController.hasContentProvider {
            openOnboardingWizard()
        }
    }

    public func stop() {
        guard isRunning else { return }

        signalTask?.cancel()
        signalTask = nil
        controllersTask?.cancel()
        controllersTask = nil
        navigationTask?.cancel()
        navigationTask = nil
        deadlineTask?.cancel()
        deadlineTask = nil
        navigationDeadlineTask?.cancel()
        navigationDeadlineTask = nil
        pulseResetTask?.cancel()
        pulseResetTask = nil
        steamUpdatesTask?.cancel()
        steamUpdatesTask = nil
        steamScanTask?.cancel()
        steamScanTask = nil
        xboxDiagnosticsTask?.cancel()
        xboxDiagnosticsTask = nil
        launchTask?.cancel()
        launchTask = nil
        sessionsTask?.cancel()
        sessionsTask = nil
        autoReturnTask?.cancel()
        autoReturnTask = nil
        stopLivePreviewRefreshLoop()
        xboxLivePreviewImages.removeAll()
        gamingFocusTask?.cancel()
        gamingFocusTask = nil
        if gamingFocusState == .active {
            let manager = gamingFocusManager
            gamingFocusState = .inactive
            Task {
                _ = await manager.setGamingFocusActive(false)
            }
        }
        quitPollTask?.cancel()
        quitPollTask = nil
        stopOnboardingPolling()
        isOnboardingWindowVisible = false
        onboardingWindowController.close()
        launchGeneration &+= 1

        quitLifecycleEngine.cancelQuitFlow()
        sessionQuitPhase = .idle
        pressedHubShoulderButtons.removeAll()

        sessionManager.stop()
        steamProvider.stopWatching()
        launchProgress = .idle
        remotePlayDiagnosticState = .idle
        isScanningSteamLibrary = false
        suppressPreviousAppRestoreOnNextDismiss = false

        inputService.setNavigationForwardingEnabled(false)
        _ = appStateMachine.dismissOverlay(at: clock.now)
        syncOverlayState()

        overlayController.hide()
        uiFeedbackService.stop()
        feedbackService.dismissBanner()
        inputService.stop()
        isPulsing = false
        isRunning = false
        logger.info("AgentCoordinator stopped")
    }

    public func configureOverlayContent(_ provider: @escaping @MainActor () -> NSView) {
        overlayController.contentViewProvider = provider
        overlayController.onRequestDismiss = { [weak self] in
            self?.dismissOverlay()
        }
    }

    public func configureOnboardingContent(_ provider: @escaping @MainActor () -> NSView) {
        onboardingWindowController.contentViewProvider = provider
        onboardingWindowController.onWindowClosed = { [weak self] in
            self?.handleOnboardingWindowClosed()
        }
    }

    public func openOnboardingWizard(startingAt step: OnboardingStep = .installLocation) {
        onboardingStep = step
        onboardingWindowController.onWindowClosed = { [weak self] in
            self?.handleOnboardingWindowClosed()
        }
        isOnboardingWindowVisible = true
        onboardingWindowController.show()
        startOnboardingPolling()
        logger.info("Opened onboarding wizard at step '\(step.title, privacy: .public)'")
    }

    public func closeOnboardingWizard() {
        stopOnboardingPolling()
        isOnboardingWindowVisible = false
        onboardingWindowController.close()
    }

    public func selectOnboardingStep(_ step: OnboardingStep) {
        onboardingStep = step
    }

    public func completeOnboarding() {
        settings.hasCompletedOnboarding = true
        userDefaults.set(true, forKey: DefaultsKey.hasCompletedOnboarding)
        closeOnboardingWizard()
        logger.info("Onboarding completed and persisted")
    }

    public func acknowledgeMacOSConflict(_ acknowledged: Bool) {
        settings.macOSConflictAcknowledged = acknowledged
        userDefaults.set(acknowledged, forKey: DefaultsKey.macOSConflictAcknowledged)
    }

    public func acknowledgeSteamConflict(_ acknowledged: Bool) {
        settings.steamConflictAcknowledged = acknowledged
        userDefaults.set(acknowledged, forKey: DefaultsKey.steamConflictAcknowledged)
    }

    public func requestAccessibilityAccess() {
        let granted = permissionsChecker.requestAccessibilityAccess()
        let updatedStatus = permissionsChecker.accessibilityStatus()
        accessibilityStatus = granted ? .granted : updatedStatus
    }

    public func openAccessibilitySettings() {
        permissionsChecker.openAccessibilitySettings()
    }

    public func openApplicationsFolder() {
        permissionsChecker.openApplicationsFolder()
    }

    public func checkForUpdates() {
        updateChecker.checkForUpdates()
    }

    public func registerFocusGraph(_ graph: FocusGraph, preservingFocus: Bool = true) {
        appStateMachine.setRootGraph(graph, preservingFocus: preservingFocus)
        syncOverlayState()
    }

    public func showOverlay(_ presentation: OverlayPresentation = .compactBar) {
        refreshSystemAudioState()
        let effects = appStateMachine.showOverlay(presentation, at: clock.now)
        processAppEffects(effects)
    }

    public func setOverlayPresentation(_ presentation: OverlayPresentation) {
        if presentation.isVisible {
            refreshSystemAudioState()
            let effects = appStateMachine.showOverlay(presentation, at: clock.now)
            processAppEffects(effects)
        } else {
            dismissOverlay()
        }
    }

    public func selectHubTab(_ tab: HubFilterTab) {
        guard selectedHubTab != tab else { return }
        selectedHubTab = tab
        if tab == .settings {
            refreshSystemAudioState()
        }
        uiFeedbackService.play(
            .focusMove,
            audioEnabled: settings.uiAudioFeedbackEnabled,
            hapticsEnabled: settings.hapticFeedbackEnabled,
            controller: resolvedActiveGCController()
        )
    }

    public func openSettingsTabInHub() {
        refreshSystemAudioState()
        selectedHubTab = .settings
        setOverlayPresentation(.fullScreenHub)
    }

    public func cycleHubTab(delta: Int) {
        selectHubTab(selectedHubTab.stepped(by: delta))
    }

    public func dismissOverlay(restorePreviousApp: Bool = true) {
        suppressPreviousAppRestoreOnNextDismiss = !restorePreviousApp
        let effects = appStateMachine.dismissOverlay(at: clock.now)
        processAppEffects(effects)

        let didDismiss = effects.contains { effect in
            if case .dismissOverlay = effect {
                return true
            }
            return false
        }
        if !didDismiss {
            suppressPreviousAppRestoreOnNextDismiss = false
        }
    }

    public func refreshSteamLibrary(showStatusToast: Bool = true) {
        guard !isScanningSteamLibrary else { return }

        isScanningSteamLibrary = true
        isSteamInstalled = steamLauncher.isSteamInstalled()

        let provider = steamProvider
        steamScanTask?.cancel()
        steamScanTask = Task { [weak self] in
            let discovered = await provider.discoverGames()
            guard let self, !Task.isCancelled else { return }

            self.steamGames = discovered
            self.isSteamInstalled = self.steamLauncher.isSteamInstalled()
            self.isScanningSteamLibrary = false
            self.steamScanTask = nil

            if showStatusToast {
                if discovered.isEmpty {
                    self.overlayStatusMessage = self.isSteamInstalled
                        ? "No installed Steam games found"
                        : "Steam is not installed in /Applications"
                } else if discovered.count == 1 {
                    self.overlayStatusMessage = "Found 1 installed Steam game"
                } else {
                    self.overlayStatusMessage = "Found \(discovered.count) installed Steam games"
                }
            }
        }
    }

    public func launchSteamBigPicture() {
        guard !launchProgress.isLaunching else { return }

        launchTask?.cancel()
        launchGeneration &+= 1
        let generation = launchGeneration

        let launchDate = clock.wallDate
        steamBigPictureLastPlayed = launchDate
        userDefaults.set(launchDate.timeIntervalSince1970, forKey: DefaultsKey.steamBigPictureLastPlayed)

        let isColdStart = !steamLauncher.isSteamRunning()
        launchProgress = .launching(
            targetTitle: "Steam Big Picture",
            detailMessage: isColdStart
                ? "Starting Steam Big Picture..."
                : "Opening Steam Big Picture...",
            isColdStart: isColdStart
        )
        overlayStatusMessage = nil

        let launcher = steamLauncher
        launchTask = Task { [weak self] in
            let result = await launcher.launchBigPicture { [weak self] progress in
                Task { @MainActor [weak self] in
                    guard let self, self.launchGeneration == generation else { return }
                    self.launchProgress = progress
                }
            }

            guard let self, !Task.isCancelled, self.launchGeneration == generation else { return }
            self.launchGeneration &+= 1
            self.launchTask = nil

            switch result {
            case .idle:
                self.launchProgress = .idle
                self.overlayStatusMessage = nil
                self.dismissOverlay(restorePreviousApp: false)

            case .launching:
                self.launchProgress = result

            case .failed(_, let errorMessage):
                self.launchProgress = .idle
                self.overlayStatusMessage = errorMessage
                self.logger.error("Steam Big Picture launch failed: \(errorMessage, privacy: .public)")
            }
        }
    }

    public func launchSteamGame(_ game: GameCatalogItem) {
        guard let appID = game.steamAppID, appID > 0 else {
            overlayStatusMessage = "Invalid Steam AppID."
            return
        }
        guard !launchProgress.isLaunching else { return }

        launchTask?.cancel()
        launchGeneration &+= 1
        let generation = launchGeneration

        let launchDate = clock.wallDate
        steamProvider.recordLocalLaunch(appID: appID, at: launchDate)
        applyLocalLaunchTimestamp(appID: appID, at: launchDate)
        sessionManager.registerPendingSteamLaunch(
            appID: appID,
            title: game.title,
            installDirectoryName: game.installDirectoryName,
            libraryRootPath: game.libraryRootPath
        )

        let isColdStart = !steamLauncher.isSteamRunning()
        launchProgress = .launching(
            targetTitle: game.title,
            detailMessage: isColdStart
                ? "Starting Steam and launching \(game.title)..."
                : "Launching \(game.title)...",
            isColdStart: isColdStart
        )
        overlayStatusMessage = nil

        let launcher = steamLauncher
        launchTask = Task { [weak self] in
            let result = await launcher.launchGame(
                appID: appID,
                title: game.title
            ) { [weak self] progress in
                Task { @MainActor [weak self] in
                    guard let self, self.launchGeneration == generation else { return }
                    self.launchProgress = progress
                }
            }

            guard let self, !Task.isCancelled, self.launchGeneration == generation else { return }
            self.launchGeneration &+= 1
            self.launchTask = nil

            switch result {
            case .idle:
                self.launchProgress = .idle
                self.overlayStatusMessage = nil
                self.dismissOverlay(restorePreviousApp: false)

            case .launching:
                self.launchProgress = result

            case .failed(_, let errorMessage):
                self.launchProgress = .idle
                self.overlayStatusMessage = errorMessage
                self.logger.error("Steam game launch failed for appID=\(appID, privacy: .public): \(errorMessage, privacy: .public)")
            }
        }
    }

    public func steamGame(forNodeID nodeID: FocusNodeID) -> GameCatalogItem? {
        let prefix = "steam.game."
        guard nodeID.rawValue.hasPrefix(prefix) else { return nil }
        let suffix = String(nodeID.rawValue.dropFirst(prefix.count))
        guard let appID = Int(suffix), appID > 0 else { return nil }
        return steamGames.first(where: { $0.steamAppID == appID })
    }

    public func refreshXboxRuntimeEnvironment() {
        let environment = xboxEnvironmentProvider()
        xboxRuntimeEnvironment = environment
        resolvedXboxBackend = XboxBackendSelectionPolicy.resolve(
            preference: settings.xboxBackendKind,
            environment: environment
        )
    }

    public func updateXboxBackendKind(_ kind: XboxStreamingBackendKind) {
        settings.xboxBackendKind = kind
        userDefaults.set(kind.rawValue, forKey: DefaultsKey.xboxBackendKind)
        resolvedXboxBackend = XboxBackendSelectionPolicy.resolve(
            preference: kind,
            environment: xboxRuntimeEnvironment
        )
        logger.info("Updated Xbox Play backend preference to \(kind.rawValue, privacy: .public) (resolved=\(self.resolvedXboxBackend.resolved.displayName, privacy: .public))")
    }

    public func setShowXboxGuideHint(_ enabled: Bool) {
        settings.showXboxGuideHint = enabled
        userDefaults.set(enabled, forKey: DefaultsKey.showXboxGuideHint)
        if enabled {
            hasShownXboxGuideHintOnce = false
            userDefaults.set(false, forKey: DefaultsKey.xboxGuideHintShownOnce)
        }
    }

    public func previewXboxGuideHint() {
        let summonHint = settings.fallbackChordPreset == .disabled
            ? "Hold Guide"
            : settings.fallbackChordPreset.displayName
        feedbackService.presentHintBanner(
            title: "In-Game Controls",
            subtitle: "Guide: Game / Xbox Dashboard  •  \(summonHint): MacGameBar",
            durationSeconds: 4.5
        )
    }

    public func openLocalNetworkSettings() {
        remotePlayDiagnostics.openLocalNetworkSettings()
    }

    public func dismissRemotePlayDiagnostic() {
        xboxDiagnosticsTask?.cancel()
        xboxDiagnosticsTask = nil
        remotePlayDiagnosticState = .idle
    }

    public func runRemotePlayDiagnostics() {
        xboxDiagnosticsTask?.cancel()
        remotePlayDiagnosticState = .probing
        let diagnostics = remotePlayDiagnostics
        xboxDiagnosticsTask = Task { [weak self] in
            let result = await diagnostics.probeLocalNetwork(forLaunch: false)
            guard let self, !Task.isCancelled else { return }
            self.remotePlayDiagnosticState = result
            self.xboxDiagnosticsTask = nil
        }
    }

    public func retryRemotePlayLaunch() {
        dismissRemotePlayDiagnostic()
        launchXboxStream(.remotePlay)
    }

    public func launchXboxStream(_ mode: XboxStreamMode, bypassRemotePlayProbe: Bool = false) {
        guard !launchProgress.isLaunching else { return }

        launchTask?.cancel()
        xboxDiagnosticsTask?.cancel()
        xboxDiagnosticsTask = nil
        launchGeneration &+= 1
        let generation = launchGeneration

        refreshXboxRuntimeEnvironment()
        let selection = resolvedXboxBackend
        overlayStatusMessage = nil

        let diagnostics = remotePlayDiagnostics
        let runner = sessionRunner(for: selection.resolved.backendKind)

        launchTask = Task { [weak self] in
            guard let self else { return }

            if mode == .remotePlay && !bypassRemotePlayProbe {
                self.remotePlayDiagnosticState = .probing
                self.launchProgress = .launching(
                    targetTitle: mode.displayName,
                    detailMessage: "Checking Local Network for Xbox Remote Play...",
                    isColdStart: false
                )

                let probeResult = await diagnostics.probeLocalNetwork(forLaunch: true)
                guard !Task.isCancelled, self.launchGeneration == generation else { return }

                if case .localNetworkDenied = probeResult {
                    self.launchGeneration &+= 1
                    self.launchTask = nil
                    self.launchProgress = .idle
                    self.remotePlayDiagnosticState = probeResult
                    self.logger.warning("Paused Xbox Remote Play launch due to macOS Local Network permission denial: \(probeResult.headline, privacy: .public)")
                    return
                }

                self.remotePlayDiagnosticState = probeResult
            } else if mode == .remotePlay {
                self.remotePlayDiagnosticState = .defaultWakingConsole()
            }

            self.launchProgress = .launching(
                targetTitle: mode.displayName,
                detailMessage: "Opening \(mode.displayName) via \(selection.resolved.shortLabel)...",
                isColdStart: false
            )

            do {
                let session = try await runner.launch(mode: mode) { [weak self] exitedID in
                    Task { @MainActor [weak self] in
                        guard let self else { return }
                        if self.activeXboxStream?.id == exitedID {
                            let exitedMode = self.activeXboxStream?.mode
                            self.activeXboxStream = nil
                            if let exitedMode {
                                self.xboxLivePreviewImages.removeValue(forKey: exitedMode)
                            }
                            self.stopLivePreviewRefreshLoop()
                            self.syncGamingFocusForCurrentGameState()
                            self.logger.info("Active Xbox stream session cleared on exit (session=\(exitedID.uuidString, privacy: .public))")
                        }
                        self.sessionManager.unregisterXboxSession(id: exitedID)
                    }
                }

                guard !Task.isCancelled, self.launchGeneration == generation else { return }
                self.launchGeneration &+= 1
                self.launchTask = nil
                self.activeXboxStream = session
                self.sessionManager.registerActiveXboxSession(session)
                self.syncGamingFocusForCurrentGameState()
                self.recordXboxLaunchTimestamp(mode: mode, at: self.clock.wallDate)
                self.launchProgress = .idle
                self.remotePlayDiagnosticState = .idle
                self.overlayStatusMessage = nil
                self.dismissOverlay(restorePreviousApp: false)

                if self.settings.showXboxGuideHint && !self.hasShownXboxGuideHintOnce {
                    self.hasShownXboxGuideHintOnce = true
                    self.userDefaults.set(true, forKey: DefaultsKey.xboxGuideHintShownOnce)
                    self.previewXboxGuideHint()
                }
            } catch {
                guard !Task.isCancelled, self.launchGeneration == generation else { return }
                self.launchGeneration &+= 1
                self.launchTask = nil
                self.launchProgress = .idle
                self.overlayStatusMessage = error.localizedDescription
                self.logger.error("Xbox \(mode.displayName, privacy: .public) launch failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    public func toggleOverlay() {
        if overlayPresentation.isVisible {
            dismissOverlay()
        } else {
            showOverlay(settings.defaultOverlayStyle.presentation)
        }
    }

    public func updateDefaultOverlayStyle(_ style: DefaultOverlayStyle) {
        settings.defaultOverlayStyle = style
        userDefaults.set(style.rawValue, forKey: DefaultsKey.defaultOverlayStyle)
        appStateMachine.defaultSummonPresentation = style.presentation
        logger.info("Updated default overlay style to '\(style.rawValue, privacy: .public)'")
    }

    public func cycleDefaultOverlayStyle() {
        let all = DefaultOverlayStyle.allCases
        let nextIndex = ((all.firstIndex(of: settings.defaultOverlayStyle) ?? 0) + 1) % all.count
        let next = all[nextIndex]
        updateDefaultOverlayStyle(next)
        overlayStatusMessage = "Default overlay: \(next.displayName)"
    }

    public func cycleXboxBackendKind() {
        let all = XboxStreamingBackendKind.allCases
        let nextIndex = ((all.firstIndex(of: settings.xboxBackendKind) ?? 0) + 1) % all.count
        let next = all[nextIndex]
        updateXboxBackendKind(next)
        overlayStatusMessage = "Xbox backend: \(resolvedXboxBackend.resolved.displayName)"
    }

    public func setTVModeEnabled(_ enabled: Bool) {
        settings.tvModeEnabled = enabled
        userDefaults.set(enabled, forKey: DefaultsKey.tvModeEnabled)
        overlayController.setTVModeEnabled(enabled, animated: true)
        overlayStatusMessage = enabled ? "TV Mode enabled (10-foot scale)" : "TV Mode disabled (Desktop scale)"
        logger.info("Updated TV Mode (enabled=\(enabled, privacy: .public))")
    }

    public func toggleTVMode() {
        setTVModeEnabled(!settings.tvModeEnabled)
    }

    public func refreshSystemAudioState() {
        systemAudioState = systemAudioController.currentState()
    }

    public func adjustSystemVolume(by delta: Int) {
        let updated = systemAudioController.adjustVolume(by: delta)
        systemAudioState = updated
        if updated.isVolumeAvailable {
            overlayStatusMessage = updated.isMuted ? "Audio muted" : "Volume: \(updated.volumePercent)%"
        } else {
            overlayStatusMessage = "Volume controlled by external TV/HDMI device"
        }
    }

    public func toggleSystemMute() {
        let updated = systemAudioController.toggleMute()
        systemAudioState = updated
        overlayStatusMessage = updated.isMuted ? "Audio muted" : "Audio unmuted (\(updated.volumePercent)%)"
    }

    public func cycleAudioOutputDevice() {
        let updated = systemAudioController.cycleOutputDevice()
        systemAudioState = updated
        if let name = updated.activeOutputDeviceName {
            overlayStatusMessage = "Audio output: \(name)"
        } else {
            overlayStatusMessage = "No macOS audio output devices found"
        }
    }

    public func requestQuitMacGameBar() {
        presentConfirmationModal(
            ConfirmationModalState(
                id: "quit-macgamebar",
                title: "Quit MacGameBar?",
                message: "MacGameBar will stop listening for the Xbox Guide button until you reopen it from Applications.",
                confirmLabel: "Quit MacGameBar",
                cancelLabel: "Cancel",
                isDestructive: true,
                sourceNodeID: FocusNodeID(rawValue: "settings.quit-app")
            )
        )
    }

    public func launchCatalogItem(_ item: GameCatalogItem) {
        switch item.launchTarget {
        case .steamBigPicture:
            launchSteamBigPicture()

        case .steamApp(let appID):
            if let matched = steamGames.first(where: { $0.steamAppID == appID }) {
                launchSteamGame(matched)
            } else {
                launchSteamGame(item)
            }

        case .url(let url):
            if item.ecosystem == .xboxCloud || url == XboxStreamMode.cloudGamingURL {
                launchXboxStream(.cloudGaming)
            } else if item.ecosystem == .xboxRemotePlay || url == XboxStreamMode.remotePlayURL {
                launchXboxStream(.remotePlay)
            } else {
                overlayStatusMessage = "Unsupported catalog target for \(item.title)"
                logger.warning("Ignored unsupported catalog URL target for '\(item.title, privacy: .public)'")
            }
        }
    }

    public func focusActiveSession(_ session: ActiveGameSession) {
        dismissOverlay(restorePreviousApp: false)
        let manager = sessionManager
        Task { @MainActor [weak self] in
            let focused = await manager.focusSession(session)
            guard let self else { return }
            if !focused {
                self.showOverlay(.compactBar)
                self.overlayStatusMessage = "Could not focus \(session.title)"
                self.logger.warning("Failed to focus active session '\(session.title, privacy: .public)'")
            }
        }
    }

    public func requestQuitActiveSession(_ session: ActiveGameSession) {
        quitLifecycleEngine.upsertSession(session)
        let effect = quitLifecycleEngine.beginQuitFlow(forSessionID: session.id)
        sessionQuitPhase = quitLifecycleEngine.quitPhase

        switch effect {
        case .presentModal(let modal):
            presentConfirmationModal(modal)

        case .blockedProtectedProcess(let reason):
            sessionQuitPhase = .idle
            overlayStatusMessage = reason
            logger.warning("Quit blocked for protected process '\(session.title, privacy: .public)': \(reason, privacy: .public)")

        case .none, .executeGracefulTerminate, .executeForceTerminate, .completed:
            break
        }
    }

    public func focusNode(_ id: FocusNodeID) {
        switch appStateMachine.modal {
        case .confirmation(let modalState):
            if id == modalState.confirmNodeID, appStateMachine.focusedNodeID != modalState.confirmNodeID {
                let effectiveTime = pointerInteractionTimestamp()
                let moveEffects = appStateMachine.handleNavigation(
                    .dpadChanged(controllerID: Self.pointerControllerID, direction: .right),
                    at: effectiveTime
                )
                let releaseEffects = appStateMachine.handleNavigation(
                    .dpadChanged(controllerID: Self.pointerControllerID, direction: nil),
                    at: effectiveTime
                )
                processAppEffects(moveEffects + releaseEffects)
            } else if id == modalState.cancelNodeID, appStateMachine.focusedNodeID != modalState.cancelNodeID {
                let effectiveTime = pointerInteractionTimestamp()
                let moveEffects = appStateMachine.handleNavigation(
                    .dpadChanged(controllerID: Self.pointerControllerID, direction: .left),
                    at: effectiveTime
                )
                let releaseEffects = appStateMachine.handleNavigation(
                    .dpadChanged(controllerID: Self.pointerControllerID, direction: nil),
                    at: effectiveTime
                )
                processAppEffects(moveEffects + releaseEffects)
            } else {
                syncOverlayState()
            }

        case .none:
            let currentGraph = appStateMachine.navigationEngine.graph
            guard currentGraph.isNodeEnabled(id) else { return }
            let updatedGraph = FocusGraph(
                zones: currentGraph.zones,
                initialFocusID: id,
                defaultPrompts: currentGraph.defaultPrompts
            )
            appStateMachine.setRootGraph(updatedGraph, preservingFocus: false)
            syncOverlayState()
        }
    }

    public func activateNodeFromPointer(_ id: FocusNodeID) {
        focusNode(id)
        guard appStateMachine.focusedNodeID == id else { return }

        let effectiveTime = pointerInteractionTimestamp()
        let pressEffects = appStateMachine.handleNavigation(
            .buttonChanged(controllerID: Self.pointerControllerID, button: .a, isPressed: true),
            at: effectiveTime
        )
        let releaseEffects = appStateMachine.handleNavigation(
            .buttonChanged(controllerID: Self.pointerControllerID, button: .a, isPressed: false),
            at: effectiveTime
        )
        processAppEffects(pressEffects + releaseEffects)
    }

    public func presentConfirmationModal(_ modal: ConfirmationModalState) {
        let effects = appStateMachine.presentConfirmationModal(modal, at: clock.now)
        processAppEffects(effects)
    }

    public func confirmActiveModal() {
        guard case .confirmation(let modalState) = appStateMachine.modal else {
            return
        }

        let effectiveTime = pointerInteractionTimestamp()
        if appStateMachine.focusedNodeID != modalState.confirmNodeID {
            _ = appStateMachine.handleNavigation(
                .dpadChanged(controllerID: Self.pointerControllerID, direction: .right),
                at: effectiveTime
            )
            _ = appStateMachine.handleNavigation(
                .dpadChanged(controllerID: Self.pointerControllerID, direction: nil),
                at: effectiveTime
            )
        }

        let pressEffects = appStateMachine.handleNavigation(
            .buttonChanged(controllerID: Self.pointerControllerID, button: .a, isPressed: true),
            at: effectiveTime
        )
        let releaseEffects = appStateMachine.handleNavigation(
            .buttonChanged(controllerID: Self.pointerControllerID, button: .a, isPressed: false),
            at: effectiveTime
        )
        processAppEffects(pressEffects + releaseEffects)
    }

    public func cancelActiveModal() {
        guard case .confirmation = appStateMachine.modal else {
            return
        }

        let effectiveTime = pointerInteractionTimestamp()
        let pressEffects = appStateMachine.handleNavigation(
            .buttonChanged(controllerID: Self.pointerControllerID, button: .b, isPressed: true),
            at: effectiveTime
        )
        let releaseEffects = appStateMachine.handleNavigation(
            .buttonChanged(controllerID: Self.pointerControllerID, button: .b, isPressed: false),
            at: effectiveTime
        )
        processAppEffects(pressEffects + releaseEffects)
    }

    public func refreshSystemStatuses() {
        let previousPermissions = permissionsStatus
        permissionsStatus = permissionsChecker.inputMonitoringStatus()
        accessibilityStatus = permissionsChecker.accessibilityStatus()
        loginItemStatus = loginItemManager.currentStatus()

        if permissionsStatus == .granted && previousPermissions != .granted {
            inputService.refreshHIDMonitoring()
            logger.info("Input Monitoring transitioned to granted; refreshed passive HID monitoring")
        } else {
            inputService.refreshControllerInventory()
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

    public func setUIAudioFeedbackEnabled(_ enabled: Bool) {
        settings.uiAudioFeedbackEnabled = enabled
        userDefaults.set(enabled, forKey: DefaultsKey.uiAudioFeedbackEnabled)
    }

    public func setHapticFeedbackEnabled(_ enabled: Bool) {
        settings.hapticFeedbackEnabled = enabled
        userDefaults.set(enabled, forKey: DefaultsKey.hapticFeedbackEnabled)
    }

    public func setElevatedOverlayLevel(_ enabled: Bool) {
        settings.elevatedOverlayLevel = enabled
        userDefaults.set(enabled, forKey: DefaultsKey.elevatedOverlayLevel)
        overlayController.setElevatedLevel(enabled)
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
        switch signal {
        case .systemDidWake, .controllerDisconnected:
            pressedHubShoulderButtons.removeAll()
            let stateEffects = appStateMachine.handleSystemWakeOrDisconnect(at: clock.now)
            processAppEffects(stateEffects)
        case .guideButtonChanged, .chordButtonChanged:
            break
        }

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

    private func handleNavigationSignal(_ signal: NavigationInputSignal) {
        switch signal {
        case .dpadChanged(let controllerID, _),
             .leftStickChanged(let controllerID, _, _),
             .buttonChanged(let controllerID, _, _):
            if activeControllerID != controllerID {
                activeControllerID = controllerID
                applyActiveMarkerToConnectedControllers()
            }
        case .resetAllInputs:
            pressedHubShoulderButtons.removeAll()
        }

        if case .buttonChanged(let controllerID, let button, let isPressed) = signal,
           button == .lb || button == .rb {
            if !isPressed {
                pressedHubShoulderButtons[controllerID]?.remove(button)
                if pressedHubShoulderButtons[controllerID]?.isEmpty == true {
                    pressedHubShoulderButtons.removeValue(forKey: controllerID)
                }
                if appStateMachine.presentation == .fullScreenHub && appStateMachine.modal == .none {
                    return
                }
            } else if appStateMachine.presentation == .fullScreenHub,
                      appStateMachine.modal == .none,
                      !appStateMachine.isInputDraining(at: clock.now) {
                var held = pressedHubShoulderButtons[controllerID] ?? []
                if held.insert(button).inserted {
                    pressedHubShoulderButtons[controllerID] = held
                    cycleHubTab(delta: button == .lb ? -1 : 1)
                }
                return
            }
        }

        let effects = appStateMachine.handleNavigation(signal, at: clock.now)
        processAppEffects(effects)
    }

    private func processEngineOutputs(_ outputs: [TriggerEngineOutput]) {
        for output in outputs {
            switch output {
            case .trigger(let event):
                let attributed = attributeTriggerEvent(event)
                recordDiagnosticTrigger(attributed)
                let hasActiveGame = activeXboxStream != nil || !activeSessions.isEmpty
                let chordEnabled = settings.fallbackChordPreset != .disabled
                let decision = GuideArbitrationPolicy.decide(
                    triggerKind: attributed.kind,
                    overlayPresentation: appStateMachine.presentation,
                    activeXboxStream: activeXboxStream,
                    hasActiveGameSession: hasActiveGame,
                    fallbackChordEnabled: chordEnabled
                )
                if decision == .passThroughToXboxStream {
                    logger.debug(
                        "Guide arbitration passed Guide press through to active game/stream (combo=\(self.settings.fallbackChordPreset.displayName, privacy: .public))"
                    )
                }
                let appEffects = appStateMachine.handleTrigger(
                    attributed,
                    at: clock.now,
                    activeXboxStream: activeXboxStream,
                    hasActiveGameSession: hasActiveGame,
                    fallbackChordEnabled: chordEnabled
                )
                processAppEffects(appEffects)

            case .scheduleTimer(let deadline):
                scheduleDeadlineTask(for: deadline)

            case .cancelTimers:
                deadlineTask?.cancel()
                deadlineTask = nil
            }
        }
    }

    private func processAppEffects(_ effects: [AppEffect]) {
        let wasOverlayVisible = overlayPresentation.isVisible
        syncOverlayState()

        for effect in effects {
            switch effect {
            case .presentOverlay(let presentation):
                if wasOverlayVisible {
                    overlayController.setPresentation(presentation, animated: true)
                } else {
                    inputService.refreshControllerInventory()
                    overlayController.show(presentation: presentation)
                    refreshSteamLibrary(showStatusToast: false)
                    refreshXboxRuntimeEnvironment()
                }
                startLivePreviewRefreshLoopIfNeeded()

            case .dismissOverlay:
                stopLivePreviewRefreshLoop()
                pressedHubShoulderButtons.removeAll()
                let shouldRestore = !suppressPreviousAppRestoreOnNextDismiss
                suppressPreviousAppRestoreOnNextDismiss = false
                overlayController.hide(restorePreviousApp: shouldRestore)

            case .setNavigationForwarding(let enabled):
                inputService.setNavigationForwardingEnabled(enabled)

            case .playFeedback(let cue):
                uiFeedbackService.play(
                    cue,
                    audioEnabled: settings.uiAudioFeedbackEnabled,
                    hapticsEnabled: settings.hapticFeedbackEnabled,
                    controller: resolvedActiveGCController()
                )

            case .scheduleTimer(let deadline):
                scheduleNavigationDeadlineTask(for: deadline)

            case .cancelTimers:
                navigationDeadlineTask?.cancel()
                navigationDeadlineTask = nil

            case .activateNode(let nodeID, let button):
                handleActivatedNode(nodeID, button: button)

            case .confirmModal(let modalID, let sourceNodeID):
                handleConfirmedModal(modalID: modalID, sourceNodeID: sourceNodeID)

            case .cancelModal(let modalID):
                if modalID.hasPrefix(SessionLifecycleEngine.gracefulQuitModalPrefix)
                    || modalID.hasPrefix(SessionLifecycleEngine.forceQuitModalPrefix) {
                    quitLifecycleEngine.cancelQuitFlow()
                    quitPollTask?.cancel()
                    quitPollTask = nil
                    sessionQuitPhase = .idle
                }
                overlayStatusMessage = "Cancelled"
                logger.debug("Confirmation modal '\(modalID, privacy: .public)' cancelled")
            }
        }

        syncOverlayState()
    }

    private func handleActivatedNode(_ nodeID: FocusNodeID, button: NavigationButton) {
        if nodeID.rawValue == "action.close" {
            dismissOverlay()
            return
        }

        if nodeID.rawValue == "action.expand-compact" {
            setOverlayPresentation(.compactBar)
            return
        }

        if nodeID.rawValue == "action.expand-ultra-compact" {
            setOverlayPresentation(.ultraCompactStrip)
            return
        }

        if nodeID.rawValue == "action.expand-hub" {
            setOverlayPresentation(.fullScreenHub)
            return
        }

        if nodeID.rawValue == "action.collapse-hub" {
            setOverlayPresentation(.compactBar)
            return
        }

        if nodeID.rawValue == "action.open-settings" {
            openSettingsTabInHub()
            return
        }

        if nodeID.rawValue.hasPrefix("settings.") {
            handleSettingsNodeActivation(nodeID)
            return
        }

        let activeSessionPrefix = "session.active."
        if nodeID.rawValue.hasPrefix(activeSessionPrefix) {
            let sessionID = String(nodeID.rawValue.dropFirst(activeSessionPrefix.count))
            guard let session = activeSessions.first(where: { $0.id == sessionID }) else {
                overlayStatusMessage = "Session is no longer active"
                return
            }

            if button == .x {
                requestQuitActiveSession(session)
            } else {
                focusActiveSession(session)
            }
            return
        }

        let continuePrefix = "continue."
        let hubPrefix = "hub."
        if nodeID.rawValue.hasPrefix(continuePrefix) || nodeID.rawValue.hasPrefix(hubPrefix) {
            let itemID = nodeID.rawValue.hasPrefix(continuePrefix)
                ? String(nodeID.rawValue.dropFirst(continuePrefix.count))
                : String(nodeID.rawValue.dropFirst(hubPrefix.count))

            guard let item = resolveCatalogItem(forItemID: itemID) else {
                overlayStatusMessage = "Library item unavailable — rescanning library"
                refreshSteamLibrary(showStatusToast: false)
                return
            }

            if button == .x {
                switch item.ecosystem {
                case .steam:
                    refreshSteamLibrary(showStatusToast: true)
                case .xboxCloud:
                    refreshXboxRuntimeEnvironment()
                    overlayStatusMessage = "Xbox Cloud Gaming backend: \(resolvedXboxBackend.resolved.displayName)"
                case .xboxRemotePlay:
                    runRemotePlayDiagnostics()
                }
            } else {
                launchCatalogItem(item)
            }
            return
        }

        if nodeID.rawValue == "action.test-modal" {
            presentConfirmationModal(
                ConfirmationModalState(
                    id: "overlay.test-modal",
                    title: "Confirm Controller Action",
                    message: "Focus stays trapped inside this modal. Choose Cancel or Confirm with the controller.",
                    confirmLabel: "Confirm",
                    cancelLabel: "Cancel",
                    isDestructive: false,
                    sourceNodeID: nodeID
                )
            )
            return
        }

        if nodeID.rawValue == "launcher.xbox-cloud" {
            if button == .x {
                refreshXboxRuntimeEnvironment()
                overlayStatusMessage = "Xbox Cloud Gaming backend: \(resolvedXboxBackend.resolved.displayName)"
            } else {
                launchXboxStream(.cloudGaming)
            }
            return
        }

        if nodeID.rawValue == "launcher.xbox-remote" {
            if button == .x {
                runRemotePlayDiagnostics()
            } else {
                launchXboxStream(.remotePlay)
            }
            return
        }

        if nodeID.rawValue == "xbox.diag.retry" {
            retryRemotePlayLaunch()
            return
        }

        if nodeID.rawValue == "xbox.diag.launch-anyway" {
            dismissRemotePlayDiagnostic()
            launchXboxStream(.remotePlay, bypassRemotePlayProbe: true)
            return
        }

        if nodeID.rawValue == "xbox.diag.settings" {
            openLocalNetworkSettings()
            return
        }

        if nodeID.rawValue == "xbox.diag.dismiss" {
            dismissRemotePlayDiagnostic()
            return
        }

        if nodeID.rawValue == "launcher.steam-big-picture" {
            if button == .x {
                refreshSteamLibrary(showStatusToast: true)
            } else {
                launchSteamBigPicture()
            }
            return
        }

        if nodeID.rawValue == "launcher.steam-library" || nodeID.rawValue == "steam.empty-rescan" {
            if button == .a || button == .x {
                refreshSteamLibrary(showStatusToast: true)
            }
            return
        }

        if nodeID.rawValue.hasPrefix("steam.game.") {
            if button == .x {
                refreshSteamLibrary(showStatusToast: true)
            } else if let game = steamGame(forNodeID: nodeID) {
                launchSteamGame(game)
            } else {
                overlayStatusMessage = "Steam game unavailable — rescanning library"
                refreshSteamLibrary(showStatusToast: false)
            }
            return
        }

        let nodeTitle = appStateMachine.navigationEngine.activeGraph.node(for: nodeID)?.title ?? nodeID.rawValue
        if button == .x {
            presentConfirmationModal(
                ConfirmationModalState(
                    id: "action.secondary.\(nodeID.rawValue)",
                    title: "Confirm Action for \(nodeTitle)",
                    message: "Confirm to trigger secondary action for \(nodeTitle), or press B to return focus.",
                    confirmLabel: "Confirm",
                    cancelLabel: "Cancel",
                    isDestructive: nodeID.rawValue.contains("session") || nodeID.rawValue.contains("quit"),
                    sourceNodeID: nodeID
                )
            )
            return
        }

        overlayStatusMessage = "\(nodeTitle) ready — integration arrives in upcoming phases"
        logger.info("Activated overlay node '\(nodeID.rawValue, privacy: .public)' via button '\(button.rawValue, privacy: .public)'")
    }

    private func handleSettingsNodeActivation(_ nodeID: FocusNodeID) {
        switch nodeID.rawValue {
        case "settings.tv-mode":
            toggleTVMode()
        case "settings.overlay-style":
            cycleDefaultOverlayStyle()
        case "settings.xbox-backend":
            cycleXboxBackendKind()
        case "settings.audio-output":
            cycleAudioOutputDevice()
        case "settings.volume-down":
            adjustSystemVolume(by: -5)
        case "settings.volume-mute":
            toggleSystemMute()
        case "settings.volume-up":
            adjustSystemVolume(by: 5)
        case "settings.ui-sound":
            setUIAudioFeedbackEnabled(!settings.uiAudioFeedbackEnabled)
            overlayStatusMessage = settings.uiAudioFeedbackEnabled ? "UI Focus Sound: On" : "UI Focus Sound: Off"
        case "settings.haptics":
            setHapticFeedbackEnabled(!settings.hapticFeedbackEnabled)
            overlayStatusMessage = settings.hapticFeedbackEnabled ? "Controller Haptics: On" : "Controller Haptics: Off"
        case "settings.elevated-overlay":
            setElevatedOverlayLevel(!settings.elevatedOverlayLevel)
            overlayStatusMessage = settings.elevatedOverlayLevel ? "Elevated Overlay (.screenSaver): On" : "Elevated Overlay: Standard"
        case "settings.do-not-disturb":
            setAutoDoNotDisturbInGames(!settings.autoDoNotDisturbInGames)
            if settings.autoDoNotDisturbInGames {
                overlayStatusMessage = gamingFocusShortcutStatus.isReady
                    ? "Do Not Disturb in Games: On"
                    : "Do Not Disturb: On (configure Shortcuts or macOS Gaming Focus)"
            } else {
                overlayStatusMessage = "Do Not Disturb in Games: Off"
            }
        case "settings.rescan-steam":
            refreshSteamLibrary(showStatusToast: true)
        case "settings.check-lan":
            runRemotePlayDiagnostics()
            overlayStatusMessage = "Checking macOS Local Network..."
        case "settings.quit-app":
            requestQuitMacGameBar()
        default:
            break
        }
    }

    private func handleConfirmedModal(modalID: String, sourceNodeID: FocusNodeID?) {
        if modalID == "quit-macgamebar" {
            logger.info("User confirmed Quit MacGameBar from controller overlay")
            NSApp.terminate(nil)
            return
        }
        if modalID.hasPrefix(SessionLifecycleEngine.gracefulQuitModalPrefix) {
            let effect = quitLifecycleEngine.confirmGracefulQuit(at: clock.now)
            sessionQuitPhase = quitLifecycleEngine.quitPhase

            switch effect {
            case .executeGracefulTerminate(let session, _):
                overlayStatusMessage = "Closing \(session.title)..."
                startQuitEscalationPolling(for: session)

            case .blockedProtectedProcess(let reason):
                sessionQuitPhase = .idle
                overlayStatusMessage = reason

            case .none, .presentModal, .executeForceTerminate, .completed:
                break
            }
            logger.info("Confirmed graceful quit modal '\(modalID, privacy: .public)'")
            return
        }

        if modalID.hasPrefix(SessionLifecycleEngine.forceQuitModalPrefix) {
            let effect = quitLifecycleEngine.confirmForceQuit()
            sessionQuitPhase = quitLifecycleEngine.quitPhase

            switch effect {
            case .executeForceTerminate(let session):
                overlayStatusMessage = "Force quitting \(session.title)..."
                let manager = sessionManager
                Task { @MainActor [weak self] in
                    let terminated = await manager.requestForceTerminate(session)
                    guard let self else { return }
                    self.overlayStatusMessage = terminated
                        ? "Force quit \(session.title)"
                        : "Could not force quit \(session.title)"
                }

            case .blockedProtectedProcess(let reason):
                sessionQuitPhase = .idle
                overlayStatusMessage = reason

            case .none, .presentModal, .executeGracefulTerminate, .completed:
                break
            }
            logger.notice("Confirmed force quit modal '\(modalID, privacy: .public)'")
            return
        }

        if let sourceNodeID,
           let nodeTitle = appStateMachine.navigationEngine.activeGraph.node(for: sourceNodeID)?.title {
            overlayStatusMessage = "Confirmed: \(nodeTitle)"
        } else {
            overlayStatusMessage = "Confirmed action"
        }
        logger.info("Confirmed modal '\(modalID, privacy: .public)'")
    }

    private func startQuitEscalationPolling(for session: ActiveGameSession) {
        quitPollTask?.cancel()
        let manager = sessionManager
        quitPollTask = Task { @MainActor [weak self] in
            guard let self else { return }

            let accepted = await manager.requestGracefulTerminate(session)
            guard !Task.isCancelled else { return }
            if !accepted {
                self.logger.warning(
                    "Graceful terminate request was not accepted for '\(session.title, privacy: .public)'"
                )
            }

            while !Task.isCancelled {
                let isAlive = manager.isSessionAlive(session)
                let tickEffect = self.quitLifecycleEngine.tickQuitTimeout(
                    at: self.clock.now,
                    isSessionStillAlive: isAlive
                )
                self.sessionQuitPhase = self.quitLifecycleEngine.quitPhase

                switch tickEffect {
                case .none:
                    try? await Task.sleep(for: .milliseconds(250))

                case .completed:
                    self.quitPollTask = nil
                    self.sessionQuitPhase = .idle
                    self.overlayStatusMessage = "\(session.title) closed"
                    return

                case .presentModal(let forceModal):
                    self.quitPollTask = nil
                    self.presentConfirmationModal(forceModal)
                    return

                case .blockedProtectedProcess(let reason):
                    self.quitPollTask = nil
                    self.sessionQuitPhase = .idle
                    self.overlayStatusMessage = reason
                    return

                case .executeGracefulTerminate, .executeForceTerminate:
                    self.quitPollTask = nil
                    return
                }
            }
        }
    }

    private func applyActiveSessionsUpdate(_ sessions: [ActiveGameSession]) {
        let hadActiveSessions = !activeSessions.isEmpty
        activeSessions = sessions
        let hasActiveSessions = !sessions.isEmpty
        if hadActiveSessions != hasActiveSessions {
            syncGamingFocusForCurrentGameState()
        }
        for session in sessions {
            quitLifecycleEngine.upsertSession(session)
        }

        if let trackedQuitSession = quitLifecycleEngine.quitPhase.activeSession,
           !sessions.contains(where: { $0.id == trackedQuitSession.id }) {
            quitPollTask?.cancel()
            quitPollTask = nil
            quitLifecycleEngine.cancelQuitFlow()
            sessionQuitPhase = .idle
            overlayStatusMessage = "\(trackedQuitSession.title) closed"
        }
    }

    private func handleAutoReturnForExitedSession(_ exitedSession: ActiveGameSession) {
        guard !isOverlayVisible else { return }
        showOverlay(.compactBar)
        overlayStatusMessage = "Returned to MacGameBar — \(exitedSession.title) closed"
        logger.info("Auto-returned to MacGameBar after tracked session '\(exitedSession.title, privacy: .public)' closed")
    }

    private func resolveCatalogItem(forItemID itemID: String) -> GameCatalogItem? {
        if let match = continuePlayingItems.first(where: { $0.id == itemID }) {
            return match
        }
        if let match = hubCatalogItems(for: selectedHubTab).first(where: { $0.id == itemID }) {
            return match
        }
        if let match = hubCatalogItems(for: .continuePlaying).first(where: { $0.id == itemID }) {
            return match
        }
        return steamGames.first(where: { $0.id == itemID })
    }

    private func sessionRunner(for backendKind: XboxStreamingBackendKind) -> any XboxSessionRunning {
        switch backendKind {
        case .chromiumAppMode:
            return chromiumRunner
        case .wkWebView, .auto:
            return wkWebViewRunner
        case .greenlightSidecar:
            return greenlightRunner
        }
    }

    private func recordXboxLaunchTimestamp(mode: XboxStreamMode, at date: Date) {
        lastXboxLaunchTimestamps[mode] = date
        var encoded: [String: Double] = [:]
        for (storedMode, storedDate) in lastXboxLaunchTimestamps {
            encoded[storedMode.rawValue] = storedDate.timeIntervalSince1970
        }
        userDefaults.set(encoded, forKey: DefaultsKey.xboxLastLaunchTimestamps)
    }

    private static func loadXboxLaunchTimestamps(from userDefaults: UserDefaults) -> [XboxStreamMode: Date] {
        guard let rawDictionary = userDefaults.dictionary(forKey: DefaultsKey.xboxLastLaunchTimestamps) else {
            return [:]
        }
        var result: [XboxStreamMode: Date] = [:]
        for (key, value) in rawDictionary {
            guard let mode = XboxStreamMode(rawValue: key) else { continue }
            if let seconds = value as? Double {
                result[mode] = Date(timeIntervalSince1970: seconds)
            } else if let number = value as? NSNumber {
                result[mode] = Date(timeIntervalSince1970: number.doubleValue)
            }
        }
        return result
    }

    private static func loadSteamBigPictureLastPlayed(from userDefaults: UserDefaults) -> Date? {
        guard let stored = userDefaults.object(forKey: DefaultsKey.steamBigPictureLastPlayed) else {
            return nil
        }
        if let seconds = stored as? Double, seconds > 0 {
            return Date(timeIntervalSince1970: seconds)
        }
        if let number = stored as? NSNumber, number.doubleValue > 0 {
            return Date(timeIntervalSince1970: number.doubleValue)
        }
        return nil
    }

    private func applyLocalLaunchTimestamp(appID: Int, at date: Date) {
        steamGames = steamGames.map { item in
            guard item.steamAppID == appID else { return item }
            let mergedDate: Date
            if let existing = item.lastPlayed, existing > date {
                mergedDate = existing
            } else {
                mergedDate = date
            }
            return GameCatalogItem(
                id: item.id,
                ecosystem: item.ecosystem,
                title: item.title,
                steamAppID: item.steamAppID,
                installDirectoryName: item.installDirectoryName,
                libraryRootPath: item.libraryRootPath,
                lastPlayed: mergedDate,
                sizeOnDiskBytes: item.sizeOnDiskBytes,
                artwork: item.artwork,
                launchTarget: item.launchTarget
            )
        }
        .sorted { lhs, rhs in
            switch (lhs.lastPlayed, rhs.lastPlayed) {
            case (let lhsDate?, let rhsDate?) where lhsDate != rhsDate:
                return lhsDate > rhsDate
            case (.some, .none):
                return true
            case (.none, .some):
                return false
            default:
                let titleOrder = lhs.title.localizedCaseInsensitiveCompare(rhs.title)
                if titleOrder != .orderedSame {
                    return titleOrder == .orderedAscending
                }
                return lhs.id < rhs.id
            }
        }
    }

    private func syncOverlayState() {
        overlayPresentation = appStateMachine.presentation
        activeModal = appStateMachine.modal
        focusedNodeID = appStateMachine.focusedNodeID
        activeGlyphPrompts = appStateMachine.activeGlyphPrompts
        sessionManager.setOverlayVisibility(overlayPresentation.isVisible)
        if activeModal != .none {
            pressedHubShoulderButtons.removeAll()
        }
    }

    private func pointerInteractionTimestamp() -> TimeInterval {
        let now = clock.now
        if let drainUntil = appStateMachine.drainUntil, drainUntil >= now {
            return drainUntil + 0.001
        }
        return now
    }

    private func resolvedActiveGCController() -> GCController? {
        if let dualAdapter = inputService as? DualGamepadAdapter {
            return dualAdapter.activeGCController(for: activeControllerID)
        }
        return nil
    }

    private func startOnboardingPolling() {
        stopOnboardingPolling()
        refreshSystemStatuses()

        onboardingPollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(1500))
                guard let self, !Task.isCancelled, self.isOnboardingWindowVisible else {
                    break
                }
                self.refreshSystemStatuses()
            }
        }
    }

    private func stopOnboardingPolling() {
        onboardingPollTask?.cancel()
        onboardingPollTask = nil
    }

    private func handleOnboardingWindowClosed() {
        stopOnboardingPolling()
        if isOnboardingWindowVisible {
            isOnboardingWindowVisible = false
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

    private func scheduleNavigationDeadlineTask(for deadline: TimeInterval) {
        navigationDeadlineTask?.cancel()
        navigationDeadlineTask = Task { [weak self] in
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
            self.navigationDeadlineTask = nil
            let tickEffects = self.appStateMachine.tick(at: self.clock.now)
            self.processAppEffects(tickEffects)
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

    private func startLivePreviewRefreshLoopIfNeeded() {
        guard overlayPresentation.isVisible,
              let session = activeXboxStream,
              session.backendKind == .wkWebView,
              let previewProvider = wkWebViewRunner as? any XboxLivePreviewProviding else {
            return
        }

        if livePreviewRefreshTask != nil {
            return
        }

        let sessionID = session.id
        let sessionMode = session.mode

        livePreviewRefreshTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self,
                      self.overlayPresentation.isVisible,
                      self.activeXboxStream?.id == sessionID else {
                    break
                }

                if let image = await previewProvider.captureLivePreviewImage(for: sessionID) {
                    guard !Task.isCancelled, self.activeXboxStream?.id == sessionID else { break }
                    self.xboxLivePreviewImages[sessionMode] = image
                }

                try? await Task.sleep(for: .seconds(2))
            }
            self?.livePreviewRefreshTask = nil
        }
    }

    private func stopLivePreviewRefreshLoop() {
        livePreviewRefreshTask?.cancel()
        livePreviewRefreshTask = nil
    }

    public func setAutoDoNotDisturbInGames(_ enabled: Bool) {
        settings.autoDoNotDisturbInGames = enabled
        userDefaults.set(enabled, forKey: DefaultsKey.autoDoNotDisturbInGames)
        logger.info("Updated autoDoNotDisturbInGames=\(enabled, privacy: .public)")
        refreshGamingFocusShortcutStatus()
        syncGamingFocusForCurrentGameState()
    }

    public func refreshGamingFocusShortcutStatus() {
        let manager = gamingFocusManager
        Task { @MainActor [weak self] in
            let status = await manager.detectShortcutStatus()
            self?.gamingFocusShortcutStatus = status
        }
    }

    public func openFocusSystemSettings() {
        gamingFocusManager.openFocusSystemSettings()
    }

    public func openShortcutsApp() {
        gamingFocusManager.openShortcutsApp()
    }

    private func syncGamingFocusForCurrentGameState() {
        let shouldActivate = settings.autoDoNotDisturbInGames && (!activeSessions.isEmpty || activeXboxStream != nil)

        if shouldActivate && gamingFocusState == .active {
            return
        }
        if !shouldActivate && gamingFocusState != .active {
            return
        }

        gamingFocusTask?.cancel()
        let manager = gamingFocusManager
        gamingFocusTask = Task { @MainActor [weak self] in
            let updatedState = await manager.setGamingFocusActive(shouldActivate)
            guard let self, !Task.isCancelled else { return }
            self.gamingFocusState = updatedState
            if updatedState == .shortcutsMissing {
                self.gamingFocusShortcutStatus = await manager.detectShortcutStatus()
            }
        }
    }
}
