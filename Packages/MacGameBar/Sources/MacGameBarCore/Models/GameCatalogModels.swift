import Foundation

public enum GameEcosystem: String, Equatable, Hashable, CaseIterable, Sendable, Codable {
    case steam
    case xboxCloud
    case xboxRemotePlay

    public var displayName: String {
        switch self {
        case .steam:
            return "Steam"
        case .xboxCloud:
            return "Xbox Cloud Gaming"
        case .xboxRemotePlay:
            return "Xbox Remote Play"
        }
    }
}

public enum GameLaunchTarget: Equatable, Hashable, Sendable, Codable {
    case steamApp(appID: Int)
    case steamBigPicture
    case url(URL)

    public static let steamBigPictureURL: URL = {
        guard let url = URL(string: "steam://open/bigpicture") else {
            preconditionFailure("Static steamBigPictureURL must be valid")
        }
        return url
    }()

    public static func validatedSteamRunGameURL(appID: Int) -> URL? {
        guard appID > 0 else { return nil }
        return URL(string: "steam://rungameid/\(appID)")
    }

    public var launchURL: URL? {
        switch self {
        case .steamApp(let appID):
            return Self.validatedSteamRunGameURL(appID: appID)
        case .steamBigPicture:
            return Self.steamBigPictureURL
        case .url(let url):
            return url
        }
    }
}

public struct GameArtworkReference: Equatable, Hashable, Sendable, Codable {
    public let cacheKey: String
    public let localFileURL: URL?
    public let remoteFallbackURLs: [URL]

    public init(
        cacheKey: String,
        localFileURL: URL? = nil,
        remoteFallbackURLs: [URL] = []
    ) {
        self.cacheKey = cacheKey
        self.localFileURL = localFileURL
        self.remoteFallbackURLs = remoteFallbackURLs
    }
}

public struct GameCatalogItem: Identifiable, Equatable, Hashable, Sendable, Codable {
    public let id: String
    public let ecosystem: GameEcosystem
    public let title: String
    public let steamAppID: Int?
    public let installDirectoryName: String?
    public let libraryRootPath: String?
    public let lastPlayed: Date?
    public let sizeOnDiskBytes: Int64?
    public let artwork: GameArtworkReference
    public let launchTarget: GameLaunchTarget

    public init(
        id: String,
        ecosystem: GameEcosystem,
        title: String,
        steamAppID: Int? = nil,
        installDirectoryName: String? = nil,
        libraryRootPath: String? = nil,
        lastPlayed: Date? = nil,
        sizeOnDiskBytes: Int64? = nil,
        artwork: GameArtworkReference,
        launchTarget: GameLaunchTarget
    ) {
        self.id = id
        self.ecosystem = ecosystem
        self.title = title
        self.steamAppID = steamAppID
        self.installDirectoryName = installDirectoryName
        self.libraryRootPath = libraryRootPath
        self.lastPlayed = lastPlayed
        self.sizeOnDiskBytes = sizeOnDiskBytes
        self.artwork = artwork
        self.launchTarget = launchTarget
    }
}

public enum LaunchProgressState: Equatable, Sendable {
    case idle
    case launching(targetTitle: String, detailMessage: String, isColdStart: Bool)
    case failed(targetTitle: String, errorMessage: String)

    public var isLaunching: Bool {
        if case .launching = self {
            return true
        }
        return false
    }

    public var statusHeadline: String? {
        switch self {
        case .idle:
            return nil
        case .launching(let targetTitle, let detailMessage, _):
            let trimmed = detailMessage.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "Launching \(targetTitle)..." : trimmed
        case .failed(let targetTitle, let errorMessage):
            let trimmed = errorMessage.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "Could not launch \(targetTitle)" : trimmed
        }
    }
}

public protocol GameProvider: Sendable {
    var ecosystem: GameEcosystem { get }
    func discoverGames() async -> [GameCatalogItem]
    var updatesStream: AsyncStream<[GameCatalogItem]> { get }
    func startWatching()
    func stopWatching()
}

public extension GameProvider {
    var updatesStream: AsyncStream<[GameCatalogItem]> {
        AsyncStream { continuation in
            continuation.finish()
        }
    }

    func startWatching() {}

    func stopWatching() {}
}

public protocol SteamLaunching: Sendable {
    func isSteamInstalled() -> Bool
    func isSteamRunning() -> Bool
    func launchBigPicture(
        progressHandler: @escaping @Sendable (LaunchProgressState) -> Void
    ) async -> LaunchProgressState
    func launchGame(
        appID: Int,
        title: String,
        progressHandler: @escaping @Sendable (LaunchProgressState) -> Void
    ) async -> LaunchProgressState
}
