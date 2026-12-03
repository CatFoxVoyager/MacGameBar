import Darwin
import Foundation
import OSLog
import MacGameBarCore

public final class SteamGameProvider: GameProvider, @unchecked Sendable {
    public static let localLaunchTimestampsDefaultsKey = "com.macgamebar.steam.localLaunchTimestamps"

    public static var defaultSteamRootURL: URL {
        let appSupportRoot = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support", isDirectory: true)
        return appSupportRoot.appendingPathComponent("Steam", isDirectory: true)
    }

    public static var defaultArtworkCacheDirectory: URL {
        ArtworkCacheService.defaultCacheDirectoryURL
    }

    public let ecosystem: GameEcosystem = .steam

    private let logger = Logger(
        subsystem: "com.macgamebar.MacGameBar",
        category: "SteamGameProvider"
    )
    private let steamRootURL: URL
    private let artworkCacheDirectory: URL
    private let userDefaults: UserDefaults
    private let watcherQueue = DispatchQueue(label: "com.macgamebar.steam.provider", qos: .utility)

    private let stateLock = NSLock()
    private var localLaunchTimestamps: [Int: Date]
    private var continuations: [UUID: AsyncStream<[GameCatalogItem]>.Continuation] = [:]
    private var isWatching: Bool = false
    private var watchedPaths: [String] = []
    private var activeSources: [DispatchSourceFileSystemObject] = []
    private var debounceWorkItem: DispatchWorkItem?

    public init(
        steamRootURL: URL = SteamGameProvider.defaultSteamRootURL,
        artworkCacheDirectory: URL = SteamGameProvider.defaultArtworkCacheDirectory,
        userDefaults: UserDefaults = .standard
    ) {
        self.steamRootURL = steamRootURL.standardizedFileURL
        self.artworkCacheDirectory = artworkCacheDirectory.standardizedFileURL
        self.userDefaults = userDefaults
        self.localLaunchTimestamps = Self.loadPersistedTimestamps(from: userDefaults)
    }

    deinit {
        let cleanup = detachAllWatchersAndContinuations()
        cleanup.debounce?.cancel()
        for source in cleanup.sources {
            source.cancel()
        }
        for continuation in cleanup.continuations {
            continuation.finish()
        }
    }

    public var updatesStream: AsyncStream<[GameCatalogItem]> {
        let id = UUID()
        return AsyncStream { [weak self] continuation in
            guard let self else {
                continuation.finish()
                return
            }

            self.stateLock.lock()
            self.continuations[id] = continuation
            self.stateLock.unlock()

            continuation.onTermination = { [weak self] _ in
                guard let self else { return }
                self.stateLock.lock()
                self.continuations.removeValue(forKey: id)
                self.stateLock.unlock()
            }
        }
    }

    public func recordLocalLaunch(appID: Int, at date: Date = Date()) {
        guard appID > 0 else { return }

        stateLock.lock()
        localLaunchTimestamps[appID] = date
        let serialized = Self.serializeTimestamps(localLaunchTimestamps)
        stateLock.unlock()

        userDefaults.set(serialized, forKey: Self.localLaunchTimestampsDefaultsKey)
    }

    public func discoverGames() async -> [GameCatalogItem] {
        await withCheckedContinuation { continuation in
            watcherQueue.async { [weak self] in
                guard let self else {
                    continuation.resume(returning: [])
                    return
                }
                let games = self.scanInstalledGamesSync()
                continuation.resume(returning: games)
            }
        }
    }

    public func startWatching() {
        watcherQueue.async { [weak self] in
            guard let self else { return }
            self.stateLock.lock()
            let alreadyWatching = self.isWatching
            self.isWatching = true
            self.stateLock.unlock()

            guard !alreadyWatching else { return }
            self.rebuildWatchersOnWatcherQueue(force: true)
        }
    }

    public func stopWatching() {
        stateLock.lock()
        isWatching = false
        let pendingDebounce = debounceWorkItem
        debounceWorkItem = nil
        let sourcesToCancel = activeSources
        activeSources = []
        watchedPaths = []
        stateLock.unlock()

        pendingDebounce?.cancel()
        for source in sourcesToCancel {
            source.cancel()
        }
    }

    private func detachAllWatchersAndContinuations() -> (
        debounce: DispatchWorkItem?,
        sources: [DispatchSourceFileSystemObject],
        continuations: [AsyncStream<[GameCatalogItem]>.Continuation]
    ) {
        stateLock.lock()
        defer { stateLock.unlock() }

        isWatching = false
        let pendingDebounce = debounceWorkItem
        debounceWorkItem = nil
        let sourcesToCancel = activeSources
        activeSources = []
        watchedPaths = []
        let activeContinuations = Array(continuations.values)
        continuations.removeAll()
        return (pendingDebounce, sourcesToCancel, activeContinuations)
    }

    private func scanInstalledGamesSync() -> [GameCatalogItem] {
        stateLock.lock()
        let timestampsSnapshot = localLaunchTimestamps
        stateLock.unlock()

        return SteamManifestParser.discoverInstalledGames(
            steamRootURL: steamRootURL,
            artworkCacheDirectory: artworkCacheDirectory,
            localLaunchTimestamps: timestampsSnapshot
        )
    }

    private func scheduleDebouncedRefreshOnWatcherQueue() {
        stateLock.lock()
        guard isWatching else {
            stateLock.unlock()
            return
        }
        let previousWork = debounceWorkItem
        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }

            self.stateLock.lock()
            let stillWatching = self.isWatching
            self.debounceWorkItem = nil
            self.stateLock.unlock()

            guard stillWatching else { return }

            self.rebuildWatchersOnWatcherQueue(force: false)
            let updatedGames = self.scanInstalledGamesSync()
            self.yieldUpdate(updatedGames)
        }
        debounceWorkItem = workItem
        stateLock.unlock()

        previousWork?.cancel()
        watcherQueue.asyncAfter(deadline: .now() + .milliseconds(500), execute: workItem)
    }

    private func rebuildWatchersOnWatcherQueue(force: Bool) {
        let targetPaths = resolveWatchedDirectoryPaths()

        stateLock.lock()
        guard isWatching else {
            stateLock.unlock()
            return
        }
        if !force && targetPaths == watchedPaths {
            stateLock.unlock()
            return
        }
        let oldSources = activeSources
        activeSources = []
        watchedPaths = targetPaths
        stateLock.unlock()

        for source in oldSources {
            source.cancel()
        }

        var createdSources: [DispatchSourceFileSystemObject] = []
        for path in targetPaths {
            let fileDescriptor = Darwin.open(path, O_EVTONLY)
            guard fileDescriptor >= 0 else {
                logger.debug("Could not open directory watcher for \(path, privacy: .public)")
                continue
            }

            let source = DispatchSource.makeFileSystemObjectSource(
                fileDescriptor: fileDescriptor,
                eventMask: [.write, .rename, .delete, .extend],
                queue: watcherQueue
            )

            source.setEventHandler { [weak self] in
                self?.scheduleDebouncedRefreshOnWatcherQueue()
            }

            source.setCancelHandler {
                Darwin.close(fileDescriptor)
            }

            source.resume()
            createdSources.append(source)
        }

        stateLock.lock()
        if isWatching {
            activeSources = createdSources
            stateLock.unlock()
            logger.debug("Watching \(createdSources.count, privacy: .public) Steam directory path(s)")
        } else {
            stateLock.unlock()
            for source in createdSources {
                source.cancel()
            }
        }
    }

    private func resolveWatchedDirectoryPaths() -> [String] {
        let fileManager = FileManager.default
        var candidateSteamAppsPaths: [String] = []
        var seen: Set<String> = []

        let libraryFoldersURL = steamRootURL
            .appendingPathComponent("steamapps", isDirectory: true)
            .appendingPathComponent("libraryfolders.vdf", isDirectory: false)

        let libraries: [SteamLibraryFolder]
        if let data = try? Data(contentsOf: libraryFoldersURL),
           let text = String(data: data, encoding: .utf8),
           let parsed = try? SteamManifestParser.parseLibraryFolders(
               vdfText: text,
               defaultSteamRoot: steamRootURL.path
           ),
           !parsed.isEmpty {
            libraries = parsed
        } else {
            libraries = [
                SteamLibraryFolder(path: steamRootURL.path, label: nil, mounted: true)
            ]
        }

        for library in libraries where library.mounted != false {
            let steamAppsURL = URL(fileURLWithPath: library.path, isDirectory: true)
                .appendingPathComponent("steamapps", isDirectory: true)
                .standardizedFileURL
            if isExistingDirectory(steamAppsURL.path, fileManager: fileManager) {
                let key = steamAppsURL.path.lowercased()
                if seen.insert(key).inserted {
                    candidateSteamAppsPaths.append(steamAppsURL.path)
                }
            }
        }

        if !candidateSteamAppsPaths.isEmpty {
            return candidateSteamAppsPaths.sorted()
        }

        if isExistingDirectory(steamRootURL.path, fileManager: fileManager) {
            return [steamRootURL.path]
        }

        let parentURL = steamRootURL.deletingLastPathComponent().standardizedFileURL
        if isExistingDirectory(parentURL.path, fileManager: fileManager) {
            return [parentURL.path]
        }

        return []
    }

    private func yieldUpdate(_ games: [GameCatalogItem]) {
        stateLock.lock()
        let activeContinuations = Array(continuations.values)
        stateLock.unlock()

        for continuation in activeContinuations {
            continuation.yield(games)
        }
    }

    private func isExistingDirectory(_ path: String, fileManager: FileManager) -> Bool {
        var isDirectory: ObjCBool = false
        return fileManager.fileExists(atPath: path, isDirectory: &isDirectory) && isDirectory.boolValue
    }

    private static func loadPersistedTimestamps(from userDefaults: UserDefaults) -> [Int: Date] {
        guard let stored = userDefaults.dictionary(forKey: localLaunchTimestampsDefaultsKey) as? [String: Double] else {
            return [:]
        }

        var result: [Int: Date] = [:]
        for (rawKey, epochSeconds) in stored {
            guard let appID = Int(rawKey), appID > 0, epochSeconds > 0 else { continue }
            result[appID] = Date(timeIntervalSince1970: epochSeconds)
        }
        return result
    }

    private static func serializeTimestamps(_ timestamps: [Int: Date]) -> [String: Double] {
        var serialized: [String: Double] = [:]
        for (appID, date) in timestamps where appID > 0 {
            serialized[String(appID)] = date.timeIntervalSince1970
        }
        return serialized
    }
}
