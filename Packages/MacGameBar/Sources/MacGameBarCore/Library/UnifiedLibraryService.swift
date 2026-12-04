import Foundation

public enum UnifiedLibraryService: Sendable {
    public static let xboxCloudItemID = "xbox.cloud-gaming"
    public static let xboxRemotePlayItemID = "xbox.remote-play"
    public static let steamBigPictureItemID = "steam.big-picture"

    public static func xboxCloudCatalogItem(lastPlayed: Date? = nil) -> GameCatalogItem {
        GameCatalogItem(
            id: xboxCloudItemID,
            ecosystem: .xboxCloud,
            title: XboxStreamMode.cloudGaming.displayName,
            steamAppID: nil,
            installDirectoryName: nil,
            libraryRootPath: nil,
            lastPlayed: lastPlayed,
            sizeOnDiskBytes: nil,
            artwork: GameArtworkReference(cacheKey: xboxCloudItemID),
            launchTarget: .url(XboxStreamMode.cloudGamingURL)
        )
    }

    public static func xboxRemotePlayCatalogItem(lastPlayed: Date? = nil) -> GameCatalogItem {
        GameCatalogItem(
            id: xboxRemotePlayItemID,
            ecosystem: .xboxRemotePlay,
            title: XboxStreamMode.remotePlay.displayName,
            steamAppID: nil,
            installDirectoryName: nil,
            libraryRootPath: nil,
            lastPlayed: lastPlayed,
            sizeOnDiskBytes: nil,
            artwork: GameArtworkReference(cacheKey: xboxRemotePlayItemID),
            launchTarget: .url(XboxStreamMode.remotePlayURL)
        )
    }

    public static func steamBigPictureCatalogItem(lastPlayed: Date? = nil) -> GameCatalogItem {
        GameCatalogItem(
            id: steamBigPictureItemID,
            ecosystem: .steam,
            title: "Steam Big Picture",
            steamAppID: nil,
            installDirectoryName: nil,
            libraryRootPath: nil,
            lastPlayed: lastPlayed,
            sizeOnDiskBytes: nil,
            artwork: GameArtworkReference(cacheKey: steamBigPictureItemID),
            launchTarget: .steamBigPicture
        )
    }

    public static func continuePlayingItems(
        steamGames: [GameCatalogItem],
        lastXboxLaunchTimestamps: [XboxStreamMode: Date],
        steamBigPictureLastPlayed: Date? = nil,
        maxCount: Int = 12
    ) -> [GameCatalogItem] {
        let validSteamGames = deduplicatedValidSteamGames(steamGames)
        let bigPicture = steamBigPictureCatalogItem(lastPlayed: steamBigPictureLastPlayed)
        let xboxCloud = xboxCloudCatalogItem(lastPlayed: lastXboxLaunchTimestamps[.cloudGaming])
        let xboxRemote = xboxRemotePlayCatalogItem(lastPlayed: lastXboxLaunchTimestamps[.remotePlay])

        let allCandidates = [bigPicture, xboxCloud, xboxRemote] + validSteamGames
        let timestamped = allCandidates
            .filter { $0.lastPlayed != nil }
            .sorted(by: compareByRecencyThenTitle)

        let limit = max(1, maxCount)
        if !timestamped.isEmpty {
            return Array(timestamped.prefix(limit))
        }

        let defaultOrder = [bigPicture, xboxCloud, xboxRemote]
            + validSteamGames.sorted(by: compareByTitleThenID)
        return Array(defaultOrder.prefix(limit))
    }

    public static func hubCatalogItems(
        for tab: HubFilterTab,
        steamGames: [GameCatalogItem],
        lastXboxLaunchTimestamps: [XboxStreamMode: Date],
        steamBigPictureLastPlayed: Date? = nil,
        activeSessions: [ActiveGameSession] = []
    ) -> [GameCatalogItem] {
        let validSteamGames = deduplicatedValidSteamGames(steamGames)
        let bigPicture = steamBigPictureCatalogItem(lastPlayed: steamBigPictureLastPlayed)
        let xboxCloud = xboxCloudCatalogItem(lastPlayed: lastXboxLaunchTimestamps[.cloudGaming])
        let xboxRemote = xboxRemotePlayCatalogItem(lastPlayed: lastXboxLaunchTimestamps[.remotePlay])

        switch tab {
        case .continuePlaying:
            let recents = continuePlayingItems(
                steamGames: validSteamGames,
                lastXboxLaunchTimestamps: lastXboxLaunchTimestamps,
                steamBigPictureLastPlayed: steamBigPictureLastPlayed,
                maxCount: Int.max
            )
            var seenIDs = Set(recents.map(\.id))
            var remaining: [GameCatalogItem] = []
            for item in [bigPicture, xboxCloud, xboxRemote] + validSteamGames {
                if seenIDs.insert(item.id).inserted {
                    remaining.append(item)
                }
            }
            remaining.sort(by: compareByTitleThenID)
            return recents + remaining

        case .steam:
            return [bigPicture] + validSteamGames.sorted(by: compareByRecencyThenTitle)

        case .xboxPlay:
            let items = [xboxCloud, xboxRemote]
            return items.sorted { lhs, rhs in
                switch (lhs.lastPlayed, rhs.lastPlayed) {
                case (.some(let lhsDate), .some(let rhsDate)):
                    if lhsDate != rhsDate {
                        return lhsDate > rhsDate
                    }
                    return lhs.id == xboxCloudItemID && rhs.id != xboxCloudItemID
                case (.some, .none):
                    return true
                case (.none, .some):
                    return false
                case (.none, .none):
                    return lhs.id == xboxCloudItemID && rhs.id != xboxCloudItemID
                }
            }

        case .activeSessions, .settings:
            _ = activeSessions
            return []
        }
    }

    // MARK: - Private Helpers

    private static func deduplicatedValidSteamGames(_ steamGames: [GameCatalogItem]) -> [GameCatalogItem] {
        var byID: [String: GameCatalogItem] = [:]
        for item in steamGames where item.ecosystem == .steam && (item.steamAppID ?? 0) > 0 {
            if let existing = byID[item.id] {
                switch (existing.lastPlayed, item.lastPlayed) {
                case (.some(let existingDate), .some(let candidateDate)) where candidateDate > existingDate:
                    byID[item.id] = item
                case (.none, .some):
                    byID[item.id] = item
                default:
                    break
                }
            } else {
                byID[item.id] = item
            }
        }
        return Array(byID.values)
    }

    private static func compareByRecencyThenTitle(_ lhs: GameCatalogItem, _ rhs: GameCatalogItem) -> Bool {
        switch (lhs.lastPlayed, rhs.lastPlayed) {
        case (.some(let lhsDate), .some(let rhsDate)):
            if lhsDate != rhsDate {
                return lhsDate > rhsDate
            }
            return compareByTitleThenID(lhs, rhs)
        case (.some, .none):
            return true
        case (.none, .some):
            return false
        case (.none, .none):
            return compareByTitleThenID(lhs, rhs)
        }
    }

    private static func compareByTitleThenID(_ lhs: GameCatalogItem, _ rhs: GameCatalogItem) -> Bool {
        let titleComparison = lhs.title.localizedCaseInsensitiveCompare(rhs.title)
        if titleComparison != .orderedSame {
            return titleComparison == .orderedAscending
        }
        return lhs.id < rhs.id
    }
}
