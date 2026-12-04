import Foundation
import Testing
import MacGameBarCore

@Suite("UnifiedLibraryService Continue Playing & Hub Filtering Tests")
struct UnifiedLibraryServiceTests {
    private func makeSteamGame(
        appID: Int,
        title: String,
        lastPlayed: Date? = nil,
        idOverride: String? = nil
    ) -> GameCatalogItem {
        let id = idOverride ?? "steam.\(appID)"
        return GameCatalogItem(
            id: id,
            ecosystem: .steam,
            title: title,
            steamAppID: appID,
            installDirectoryName: title,
            libraryRootPath: "/Users/gamer/Library/Application Support/Steam",
            lastPlayed: lastPlayed,
            sizeOnDiskBytes: 2_500_000_000,
            artwork: GameArtworkReference(cacheKey: id),
            launchTarget: .steamApp(appID: appID)
        )
    }

    @Test("Empty history defaults Continue Playing to Steam Big Picture, Xbox Cloud, Xbox Remote Play, then alphabetical Steam games")
    func emptyHistoryDefaultsAndFiltersInvalidSteamEntries() {
        let stardew = makeSteamGame(appID: 413150, title: "Stardew Valley")
        let hades = makeSteamGame(appID: 1145360, title: "Hades")
        let celeste = makeSteamGame(appID: 504230, title: "celeste")
        let invalidZero = GameCatalogItem(
            id: "steam.0",
            ecosystem: .steam,
            title: "Invalid Zero",
            steamAppID: 0,
            artwork: GameArtworkReference(cacheKey: "steam.0"),
            launchTarget: .steamApp(appID: 0)
        )
        let invalidNil = GameCatalogItem(
            id: "steam.nil",
            ecosystem: .steam,
            title: "Invalid Nil",
            steamAppID: nil,
            artwork: GameArtworkReference(cacheKey: "steam.nil"),
            launchTarget: .steamBigPicture
        )

        let items = UnifiedLibraryService.continuePlayingItems(
            steamGames: [stardew, invalidZero, hades, invalidNil, celeste],
            lastXboxLaunchTimestamps: [:],
            steamBigPictureLastPlayed: nil
        )

        #expect(items.map(\.id) == [
            UnifiedLibraryService.steamBigPictureItemID,
            UnifiedLibraryService.xboxCloudItemID,
            UnifiedLibraryService.xboxRemotePlayItemID,
            "steam.504230",
            "steam.1145360",
            "steam.413150"
        ])
        #expect(items[0].launchTarget == .steamBigPicture)
        #expect(items[1].launchTarget == .url(XboxStreamMode.cloudGamingURL))
        #expect(items[2].launchTarget == .url(XboxStreamMode.remotePlayURL))
    }

    @Test("Cross-ecosystem Continue Playing interleaves Steam and Xbox timestamps descending with deterministic tie-breakers and maxCount")
    func crossEcosystemTimestampInterleavingAndTieBreakers() {
        let t1 = Date(timeIntervalSince1970: 1_700_000_100)
        let t2 = Date(timeIntervalSince1970: 1_700_000_200)
        let t3 = Date(timeIntervalSince1970: 1_700_000_300)
        let t4 = Date(timeIntervalSince1970: 1_700_000_400)

        let stardewOlder = makeSteamGame(appID: 413150, title: "Stardew Valley", lastPlayed: t1)
        let stardewNewerDup = makeSteamGame(appID: 413150, title: "Stardew Valley", lastPlayed: t3)
        let alphaTie = makeSteamGame(appID: 100, title: "Alpha Quest", lastPlayed: t2)
        let betaTie = makeSteamGame(appID: 200, title: "Beta Quest", lastPlayed: t2)
        let sameTitleB = makeSteamGame(appID: 300, title: "Echo", lastPlayed: t1, idOverride: "steam.300")
        let sameTitleA = makeSteamGame(appID: 299, title: "echo", lastPlayed: t1, idOverride: "steam.299")
        let unplayed = makeSteamGame(appID: 999, title: "Unplayed Title", lastPlayed: nil)

        let items = UnifiedLibraryService.continuePlayingItems(
            steamGames: [betaTie, stardewOlder, stardewNewerDup, sameTitleB, alphaTie, sameTitleA, unplayed],
            lastXboxLaunchTimestamps: [
                .remotePlay: t4,
                .cloudGaming: t2
            ],
            steamBigPictureLastPlayed: t1
        )

        #expect(items.map(\.id) == [
            UnifiedLibraryService.xboxRemotePlayItemID, // t4
            "steam.413150",                             // t3 (deduplicated keeping newer)
            "steam.100",                                // t2 "Alpha Quest"
            "steam.200",                                // t2 "Beta Quest"
            UnifiedLibraryService.xboxCloudItemID,      // t2 "Xbox Cloud Gaming"
            "steam.299",                                // t1 "echo" (id steam.299 < steam.300)
            "steam.300",                                // t1 "Echo"
            UnifiedLibraryService.steamBigPictureItemID // t1 "Steam Big Picture"
        ])

        let capped = UnifiedLibraryService.continuePlayingItems(
            steamGames: [betaTie, stardewNewerDup, alphaTie],
            lastXboxLaunchTimestamps: [.remotePlay: t4, .cloudGaming: t2],
            maxCount: 3
        )
        #expect(capped.map(\.id) == [
            UnifiedLibraryService.xboxRemotePlayItemID,
            "steam.413150",
            "steam.100"
        ])

        let minCapped = UnifiedLibraryService.continuePlayingItems(
            steamGames: [alphaTie],
            lastXboxLaunchTimestamps: [:],
            maxCount: 0
        )
        #expect(minCapped.count == 1)
    }

    @Test("hubCatalogItems filters cleanly across Continue Playing, Steam, Xbox Play, and Active Sessions tabs")
    func hubCatalogFilteringAcrossAllTabs() {
        let t1 = Date(timeIntervalSince1970: 1_700_000_100)
        let t2 = Date(timeIntervalSince1970: 1_700_000_200)
        let t3 = Date(timeIntervalSince1970: 1_700_000_300)

        let hades = makeSteamGame(appID: 1145360, title: "Hades", lastPlayed: t2)
        let celeste = makeSteamGame(appID: 504230, title: "Celeste", lastPlayed: nil)
        let balatro = makeSteamGame(appID: 2379780, title: "Balatro", lastPlayed: nil)

        // .continuePlaying: recents first, then all remaining unique catalog items alphabetically
        let continueTab = UnifiedLibraryService.hubCatalogItems(
            for: .continuePlaying,
            steamGames: [celeste, hades, balatro],
            lastXboxLaunchTimestamps: [.cloudGaming: t3],
            steamBigPictureLastPlayed: nil
        )
        #expect(continueTab.map(\.id) == [
            UnifiedLibraryService.xboxCloudItemID,      // recent t3
            "steam.1145360",                            // recent t2 (Hades)
            "steam.2379780",                            // remaining: Balatro
            "steam.504230",                             // remaining: Celeste
            UnifiedLibraryService.steamBigPictureItemID,// remaining: Steam Big Picture
            UnifiedLibraryService.xboxRemotePlayItemID  // remaining: Xbox Remote Play
        ])
        #expect(Set(continueTab.map(\.id)).count == continueTab.count)

        // .steam: Steam Big Picture first, then Steam games sorted by recents then title
        let steamTab = UnifiedLibraryService.hubCatalogItems(
            for: .steam,
            steamGames: [celeste, hades, balatro],
            lastXboxLaunchTimestamps: [.cloudGaming: t3],
            steamBigPictureLastPlayed: t1
        )
        #expect(steamTab.map(\.id) == [
            UnifiedLibraryService.steamBigPictureItemID,
            "steam.1145360",
            "steam.2379780",
            "steam.504230"
        ])
        #expect(steamTab.first?.lastPlayed == t1)

        // .xboxPlay: Remote Play wins when newer; Cloud Gaming wins on tie or nil
        let xboxRecentRemote = UnifiedLibraryService.hubCatalogItems(
            for: .xboxPlay,
            steamGames: [hades],
            lastXboxLaunchTimestamps: [.cloudGaming: t1, .remotePlay: t3]
        )
        #expect(xboxRecentRemote.map(\.id) == [
            UnifiedLibraryService.xboxRemotePlayItemID,
            UnifiedLibraryService.xboxCloudItemID
        ])

        let xboxTied = UnifiedLibraryService.hubCatalogItems(
            for: .xboxPlay,
            steamGames: [hades],
            lastXboxLaunchTimestamps: [.cloudGaming: t2, .remotePlay: t2]
        )
        #expect(xboxTied.map(\.id) == [
            UnifiedLibraryService.xboxCloudItemID,
            UnifiedLibraryService.xboxRemotePlayItemID
        ])

        let xboxEmpty = UnifiedLibraryService.hubCatalogItems(
            for: .xboxPlay,
            steamGames: [],
            lastXboxLaunchTimestamps: [:]
        )
        #expect(xboxEmpty.map(\.id) == [
            UnifiedLibraryService.xboxCloudItemID,
            UnifiedLibraryService.xboxRemotePlayItemID
        ])

        // .activeSessions: returns empty array (Active Sessions renders ActiveGameSession cards directly)
        let activeTab = UnifiedLibraryService.hubCatalogItems(
            for: .activeSessions,
            steamGames: [hades],
            lastXboxLaunchTimestamps: [.cloudGaming: t3],
            activeSessions: [
                ActiveGameSession(
                    id: ActiveGameSession.steamSessionID(appID: 1145360),
                    title: "Hades",
                    ecosystem: .steam,
                    processIdentifier: 4242
                )
            ]
        )
        #expect(activeTab.isEmpty)
    }

    @Test("HubFilterTab cycles forward and backward with wrap-around for LB and RB triggers")
    func hubFilterTabSteppingWrapsCleanly() {
        #expect(HubFilterTab.continuePlaying.stepped(by: 1) == .steam)
        #expect(HubFilterTab.steam.stepped(by: 1) == .xboxPlay)
        #expect(HubFilterTab.xboxPlay.stepped(by: 1) == .activeSessions)
        #expect(HubFilterTab.activeSessions.stepped(by: 1) == .settings)
        #expect(HubFilterTab.settings.stepped(by: 1) == .continuePlaying)

        #expect(HubFilterTab.continuePlaying.stepped(by: -1) == .settings)
        #expect(HubFilterTab.settings.stepped(by: -1) == .activeSessions)
        #expect(HubFilterTab.activeSessions.stepped(by: -1) == .xboxPlay)
        #expect(HubFilterTab.continuePlaying.stepped(by: -6) == .settings)
        #expect(HubFilterTab.continuePlaying.stepped(by: 7) == .xboxPlay)

        for tab in HubFilterTab.allCases {
            #expect(!tab.displayName.isEmpty)
            #expect(!tab.symbolName.isEmpty)
            #expect(tab.id == tab.rawValue)
        }
    }
}
