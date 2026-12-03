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
    private let clock: any MonotonicClock
    private let userDefaults: UserDefaults

    private var triggerEngine: TriggerEngine
    private var appStateMachine: AppStateMachine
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
    private var launchGeneration: UInt64 = 0
    private var suppressPreviousAppRestoreOnNextDismiss: Bool = false
    private var hasShownXboxGuideHintOnce: Bool = false

    public private(set) var connectedControllers: [ControllerSnapshot] = []
    public private(set) var activeControllerID: ControllerID?
    public private(set) var permissionsStatus: InputMonitoringStatus = .unknown
    public private(set) var loginItemStatus: LoginItemStatus = .notRegistered
    public private(set) var settings: AgentSettings
    public private(set) var triggerLog: TriggerLogBuffer = TriggerLogBuffer(maxEntries: 50)
    public private(set) var isPulsing: Bool = false
    public private(set) var isRunning: Bool = false
    public let isInstalledInApplications: Bool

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
    public private(set) var xboxRuntimeEnvironment: XboxRuntimeEnvironment
    public private(set) var resolvedXboxBackend: XboxBackendSelectionResult
    public private(set) var remotePlayDiagnosticState: RemotePlayDiagnosticState = .idle
    public private(set) var lastXboxLaunchTimestamps: [XboxStreamMode: Date] = [:]

    public var isOverlayVisible: Bool {
        overlayPresentation.isVisible
    }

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
        self.clock = resolvedClock
        self.userDefaults = userDefaults
        self.isInstalledInApplications = ApplicationInstallLocation.isInstalledInApplications(
            bundlePath: bundlePath,
            homeDirectory: homeDirectory
        )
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

        self.hasShownXboxGuideHintOnce = userDefaults.bool(forKey: DefaultsKey.xboxGuideHintShownOnce)
        self.lastXboxLaunchTimestamps = Self.loadXboxLaunchTimestamps(from: userDefaults)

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
            showXboxGuideHint: showXboxGuideHint
        )
        self.triggerEngine = TriggerEngine(fallbackChordPreset: persistedPreset)
        self.appStateMachine = AppStateMachine()
        resolvedOverlayController.setElevatedLevel(elevatedOverlay)

        self.permissionsStatus = resolvedPermissionsChecker.inputMonitoringStatus()
        self.loginItemStatus = resolvedLoginItemManager.currentStatus()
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

        steamProvider.startWatching()
        refreshSteamLibrary(showStatusToast: false)

        inputService.start()
        logger.info("AgentCoordinator started (inApplications=\(self.isInstalledInApplications, privacy: .public))")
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
        launchGeneration &+= 1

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

    public func registerFocusGraph(_ graph: FocusGraph, preservingFocus: Bool = true) {
        appStateMachine.setRootGraph(graph, preservingFocus: preservingFocus)
        syncOverlayState()
    }

    public func showOverlay(_ presentation: OverlayPresentation = .compactBar) {
        let effects = appStateMachine.showOverlay(presentation, at: clock.now)
        processAppEffects(effects)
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
        feedbackService.presentHintBanner(
            title: "Xbox Stream Controls",
            subtitle: "Short Guide: Xbox Dashboard  •  Hold Guide or View + Menu: MacGameBar",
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

                if probeResult.isBlockingError {
                    self.launchGeneration &+= 1
                    self.launchTask = nil
                    self.launchProgress = .idle
                    self.remotePlayDiagnosticState = probeResult
                    self.logger.warning("Paused Xbox Remote Play launch due to LAN diagnostic state: \(probeResult.headline, privacy: .public)")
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
                            self.activeXboxStream = nil
                            self.logger.info("Active Xbox stream session cleared on exit (session=\(exitedID.uuidString, privacy: .public))")
                        }
                    }
                }

                guard !Task.isCancelled, self.launchGeneration == generation else { return }
                self.launchGeneration &+= 1
                self.launchTask = nil
                self.activeXboxStream = session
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
            showOverlay(.compactBar)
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
            break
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
                let decision = GuideArbitrationPolicy.decide(
                    triggerKind: attributed.kind,
                    overlayPresentation: appStateMachine.presentation,
                    activeXboxStream: activeXboxStream
                )
                if decision == .passThroughToXboxStream {
                    logger.debug(
                        "Guide arbitration passed short Guide press through to active Xbox stream (\(self.activeXboxStream?.mode.displayName ?? "Xbox", privacy: .public))"
                    )
                }
                let appEffects = appStateMachine.handleTrigger(
                    attributed,
                    at: clock.now,
                    activeXboxStream: activeXboxStream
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
        syncOverlayState()

        for effect in effects {
            switch effect {
            case .presentOverlay(let presentation):
                overlayController.show(presentation: presentation)
                refreshSteamLibrary(showStatusToast: false)
                refreshXboxRuntimeEnvironment()

            case .dismissOverlay:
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

    private func handleConfirmedModal(modalID: String, sourceNodeID: FocusNodeID?) {
        if let sourceNodeID,
           let nodeTitle = appStateMachine.navigationEngine.activeGraph.node(for: sourceNodeID)?.title {
            overlayStatusMessage = "Confirmed: \(nodeTitle)"
        } else {
            overlayStatusMessage = "Confirmed action"
        }
        logger.info("Confirmed modal '\(modalID, privacy: .public)'")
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
}
