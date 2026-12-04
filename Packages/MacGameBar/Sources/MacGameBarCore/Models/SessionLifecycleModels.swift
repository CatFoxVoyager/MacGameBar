import Foundation

public enum SessionAttributionTier: String, Equatable, Hashable, CaseIterable, Sendable, Codable {
    case directRunner
    case tier1InstallDirOrReaper
    case tier2ActivationDelta
    case tier3WindowWrapper

    public var displayLabel: String {
        switch self {
        case .directRunner:
            return "Direct Runner"
        case .tier1InstallDirOrReaper:
            return "Install Path / Reaper"
        case .tier2ActivationDelta:
            return "Active Window"
        case .tier3WindowWrapper:
            return "Wrapper Window"
        }
    }
}

public struct ActiveGameSession: Identifiable, Equatable, Hashable, Sendable, Codable {
    public let id: String
    public let title: String
    public let ecosystem: GameEcosystem
    public let processIdentifier: Int32?
    public let bundleIdentifier: String?
    public let executablePath: String?
    public let steamAppID: Int?
    public let xboxSessionID: UUID?
    public let backendDisplayName: String?
    public let attributionTier: SessionAttributionTier
    public let startedAt: Date
    public let canForceQuit: Bool
    public let isProtectedHelper: Bool

    public init(
        id: String,
        title: String,
        ecosystem: GameEcosystem,
        processIdentifier: Int32? = nil,
        bundleIdentifier: String? = nil,
        executablePath: String? = nil,
        steamAppID: Int? = nil,
        xboxSessionID: UUID? = nil,
        backendDisplayName: String? = nil,
        attributionTier: SessionAttributionTier = .directRunner,
        startedAt: Date = Date(),
        canForceQuit: Bool = true,
        isProtectedHelper: Bool = false
    ) {
        self.id = id
        self.title = title
        self.ecosystem = ecosystem
        self.processIdentifier = processIdentifier
        self.bundleIdentifier = bundleIdentifier
        self.executablePath = executablePath
        self.steamAppID = steamAppID
        self.xboxSessionID = xboxSessionID
        self.backendDisplayName = backendDisplayName
        self.attributionTier = attributionTier
        self.startedAt = startedAt
        self.canForceQuit = canForceQuit
        self.isProtectedHelper = isProtectedHelper
    }

    public static func steamSessionID(appID: Int) -> String {
        "steam.\(appID)"
    }

    public static func xboxSessionID(_ id: UUID) -> String {
        "xbox.\(id.uuidString)"
    }
}

public struct ProcessCandidate: Equatable, Hashable, Sendable {
    public let processIdentifier: Int32
    public let parentProcessIdentifier: Int32?
    public let bundleIdentifier: String?
    public let localizedName: String?
    public let bundlePath: String?
    public let executablePath: String?
    public let commandLineArguments: [String]
    public let isOnScreenWindow: Bool
    public let windowTitle: String?
    public let windowOwnerName: String?

    public init(
        processIdentifier: Int32,
        parentProcessIdentifier: Int32? = nil,
        bundleIdentifier: String? = nil,
        localizedName: String? = nil,
        bundlePath: String? = nil,
        executablePath: String? = nil,
        commandLineArguments: [String] = [],
        isOnScreenWindow: Bool = false,
        windowTitle: String? = nil,
        windowOwnerName: String? = nil
    ) {
        self.processIdentifier = processIdentifier
        self.parentProcessIdentifier = parentProcessIdentifier
        self.bundleIdentifier = bundleIdentifier
        self.localizedName = localizedName
        self.bundlePath = bundlePath
        self.executablePath = executablePath
        self.commandLineArguments = commandLineArguments
        self.isOnScreenWindow = isOnScreenWindow
        self.windowTitle = windowTitle
        self.windowOwnerName = windowOwnerName
    }
}

public struct PendingSteamLaunch: Equatable, Hashable, Sendable {
    public let appID: Int
    public let title: String
    public let installDirectoryName: String?
    public let libraryRootPath: String?
    public let launchedAt: TimeInterval
    public let startedWallDate: Date
    public let baselinePIDs: Set<Int32>

    public init(
        appID: Int,
        title: String,
        installDirectoryName: String? = nil,
        libraryRootPath: String? = nil,
        launchedAt: TimeInterval,
        startedWallDate: Date = Date(),
        baselinePIDs: Set<Int32> = []
    ) {
        self.appID = appID
        self.title = title
        self.installDirectoryName = installDirectoryName
        self.libraryRootPath = libraryRootPath
        self.launchedAt = launchedAt
        self.startedWallDate = startedWallDate
        self.baselinePIDs = baselinePIDs
    }
}

public enum SessionQuitPhase: Equatable, Sendable {
    case idle
    case confirmGraceful(session: ActiveGameSession)
    case terminating(session: ActiveGameSession, deadline: TimeInterval)
    case confirmForceQuit(session: ActiveGameSession)

    public var activeSession: ActiveGameSession? {
        switch self {
        case .idle:
            return nil
        case .confirmGraceful(let session),
             .terminating(let session, _),
             .confirmForceQuit(let session):
            return session
        }
    }

    public var isBusy: Bool {
        if case .idle = self {
            return false
        }
        return true
    }
}

public enum SessionQuitEffect: Equatable, Sendable {
    case none
    case presentModal(ConfirmationModalState)
    case executeGracefulTerminate(session: ActiveGameSession, timeoutDeadline: TimeInterval)
    case executeForceTerminate(session: ActiveGameSession)
    case completed(sessionID: String)
    case blockedProtectedProcess(reason: String)
}

public struct SessionTerminationOutcome: Equatable, Sendable {
    public let removedSession: ActiveGameSession?
    public let clearedQuitPhase: Bool
    public let shouldAutoReturnToOverlay: Bool

    public init(
        removedSession: ActiveGameSession? = nil,
        clearedQuitPhase: Bool = false,
        shouldAutoReturnToOverlay: Bool = false
    ) {
        self.removedSession = removedSession
        self.clearedQuitPhase = clearedQuitPhase
        self.shouldAutoReturnToOverlay = shouldAutoReturnToOverlay
    }
}

public enum HubFilterTab: String, Equatable, Hashable, CaseIterable, Identifiable, Sendable, Codable {
    case continuePlaying
    case steam
    case xboxPlay
    case activeSessions
    case settings

    public var id: String {
        rawValue
    }

    public var displayName: String {
        switch self {
        case .continuePlaying:
            return "Continue Playing"
        case .steam:
            return "Steam Library"
        case .xboxPlay:
            return "Xbox Play"
        case .activeSessions:
            return "Active Sessions"
        case .settings:
            return "Settings"
        }
    }

    public var symbolName: String {
        switch self {
        case .continuePlaying:
            return "clock.arrow.circlepath"
        case .steam:
            return "gamecontroller.fill"
        case .xboxPlay:
            return "cloud.fill"
        case .activeSessions:
            return "rectangle.stack.fill"
        case .settings:
            return "gearshape.fill"
        }
    }

    public func stepped(by delta: Int) -> HubFilterTab {
        let allTabs = Self.allCases
        guard let currentIndex = allTabs.firstIndex(of: self), !allTabs.isEmpty else {
            return self
        }
        let count = allTabs.count
        let wrappedIndex = ((currentIndex + delta) % count + count) % count
        return allTabs[wrappedIndex]
    }
}

public protocol SessionManaging: Sendable {
    var sessionsStream: AsyncStream<[ActiveGameSession]> { get }
    var autoReturnStream: AsyncStream<ActiveGameSession> { get }

    func start()
    func stop()
    func currentSessions() -> [ActiveGameSession]
    func registerPendingSteamLaunch(
        appID: Int,
        title: String,
        installDirectoryName: String?,
        libraryRootPath: String?
    )
    func registerActiveXboxSession(_ session: XboxActiveStreamSession)
    func unregisterXboxSession(id: UUID)
    func setOverlayVisibility(_ isVisible: Bool)
    func focusSession(_ session: ActiveGameSession) async -> Bool
    func requestGracefulTerminate(_ session: ActiveGameSession) async -> Bool
    func requestForceTerminate(_ session: ActiveGameSession) async -> Bool
    func isSessionAlive(_ session: ActiveGameSession) -> Bool
}
