import Foundation
import Testing
import MacGameBarCore

@Suite("SteamProcessAttributionPolicy 3-Tier & ProtectedProcessPolicy Tests")
struct SteamProcessAttributionTests {
    private let baseWallDate = Date(timeIntervalSince1970: 1_700_000_000)

    @Test("Tier 1 matches installdir path for native arm64 app and prefers game binary over Valve reaper")
    func tier1InstallDirMatchesGameAndPrefersNonReaper() {
        let launch = PendingSteamLaunch(
            appID: 413150,
            title: "Stardew Valley",
            installDirectoryName: "Stardew Valley",
            libraryRootPath: "/Users/gamer/Library/Application Support/Steam",
            launchedAt: 100.0,
            startedWallDate: baseWallDate,
            baselinePIDs: [100, 101]
        )

        let steamHelper = ProcessCandidate(
            processIdentifier: 101,
            bundleIdentifier: "com.valvesoftware.steam",
            localizedName: "Steam",
            executablePath: "/Applications/Steam.app/Contents/MacOS/steam_osx"
        )
        let reaper = ProcessCandidate(
            processIdentifier: 2001,
            parentProcessIdentifier: 101,
            executablePath: "/Users/gamer/Library/Application Support/Steam/Steam.AppBundle/Steam/Contents/MacOS/reaper",
            commandLineArguments: [
                "reaper",
                "SteamLaunch",
                "AppId=413150",
                "--",
                "/Users/gamer/Library/Application Support/Steam/steamapps/common/Stardew Valley/Contents/MacOS/StardewValley"
            ]
        )
        let stardewGame = ProcessCandidate(
            processIdentifier: 2002,
            parentProcessIdentifier: 2001,
            bundleIdentifier: "com.concernedape.stardewvalley",
            localizedName: "Stardew Valley",
            bundlePath: "/Users/gamer/Library/Application Support/Steam/steamapps/common/Stardew Valley/Stardew Valley.app",
            executablePath: "/Users/gamer/Library/Application Support/Steam/steamapps/common/Stardew Valley/Contents/MacOS/StardewValley",
            isOnScreenWindow: true,
            windowTitle: "Stardew Valley"
        )

        let result = SteamProcessAttributionPolicy.attribute(
            pendingLaunch: launch,
            candidates: [steamHelper, reaper, stardewGame],
            activatedCandidate: nil,
            now: 104.0
        )

        #expect(result?.tier == .tier1InstallDirOrReaper)
        #expect(result?.candidate.processIdentifier == 2002)
    }

    @Test("Tier 1 Valve reaper SteamLaunch AppId resolves child PID and avoids AppId prefix collisions")
    func tier1ReaperResolvesChildPIDAndAvoidsPrefixCollision() {
        let launch = PendingSteamLaunch(
            appID: 413150,
            title: "Stardew Valley",
            installDirectoryName: nil,
            libraryRootPath: nil,
            launchedAt: 200.0,
            startedWallDate: baseWallDate,
            baselinePIDs: [10]
        )

        let wrongAppReaper = ProcessCandidate(
            processIdentifier: 3000,
            executablePath: "/tmp/reaper",
            commandLineArguments: ["reaper", "SteamLaunch", "AppId=41315"]
        )
        let wrongChild = ProcessCandidate(
            processIdentifier: 3001,
            parentProcessIdentifier: 3000,
            executablePath: "/Applications/OtherGame.app/Contents/MacOS/OtherGame"
        )
        let matchingReaper = ProcessCandidate(
            processIdentifier: 3010,
            executablePath: "/tmp/reaper",
            commandLineArguments: ["reaper", "SteamLaunch", "AppId=413150", "--", "/tmp/game"]
        )
        let matchingChild = ProcessCandidate(
            processIdentifier: 3011,
            parentProcessIdentifier: 3010,
            bundleIdentifier: "com.concernedape.stardewvalley",
            executablePath: "/tmp/StardewValley",
            isOnScreenWindow: true
        )

        let withChild = SteamProcessAttributionPolicy.attribute(
            pendingLaunch: launch,
            candidates: [wrongAppReaper, wrongChild, matchingReaper, matchingChild],
            activatedCandidate: nil,
            now: 202.0
        )
        #expect(withChild?.tier == .tier1InstallDirOrReaper)
        #expect(withChild?.candidate.processIdentifier == 3011)

        // When only reaper exists before child spawns, reaper itself is attributed
        let reaperOnly = SteamProcessAttributionPolicy.attribute(
            pendingLaunch: launch,
            candidates: [wrongAppReaper, wrongChild, matchingReaper],
            activatedCandidate: nil,
            now: 201.0
        )
        #expect(reaperOnly?.tier == .tier1InstallDirOrReaper)
        #expect(reaperOnly?.candidate.processIdentifier == 3010)
    }

    @Test("Tier 2 matches newly activated foreground app inside 45s window and rejects protected, shell, baseline, and expired launches")
    func tier2ActivationDeltaGuards() {
        let launch = PendingSteamLaunch(
            appID: 1145360,
            title: "Hades",
            installDirectoryName: "Hades",
            launchedAt: 500.0,
            startedWallDate: baseWallDate,
            baselinePIDs: [4001]
        )

        let validGame = ProcessCandidate(
            processIdentifier: 4002,
            bundleIdentifier: "com.supergiantgames.hades",
            localizedName: "Hades",
            executablePath: "/Volumes/External/Games/Hades.app/Contents/MacOS/Hades"
        )

        // Valid within 45s window (exact boundary 545.0)
        let withinWindow = SteamProcessAttributionPolicy.attribute(
            pendingLaunch: launch,
            candidates: [validGame],
            activatedCandidate: validGame,
            now: 545.0
        )
        #expect(withinWindow?.tier == .tier2ActivationDelta)
        #expect(withinWindow?.candidate.processIdentifier == 4002)

        // Rejected after 45s expiry (545.1) when no Tier 1 or Tier 3 on-screen window matches
        let expired = SteamProcessAttributionPolicy.attribute(
            pendingLaunch: launch,
            candidates: [validGame],
            activatedCandidate: validGame,
            now: 545.1
        )
        #expect(expired == nil)

        // Rejected if PID was in baselinePIDs
        let baselineApp = ProcessCandidate(
            processIdentifier: 4001,
            bundleIdentifier: "com.supergiantgames.hades",
            localizedName: "Hades"
        )
        #expect(
            SteamProcessAttributionPolicy.attribute(
                pendingLaunch: launch,
                candidates: [baselineApp],
                activatedCandidate: baselineApp,
                now: 505.0
            ) == nil
        )

        // Strictly rejects MacGameBar, Steam, steam_osx, steamwebhelper, Finder, and Dock
        let forbiddenActivated: [ProcessCandidate] = [
            ProcessCandidate(processIdentifier: 4100, bundleIdentifier: "com.macgamebar.MacGameBar", localizedName: "MacGameBar"),
            ProcessCandidate(processIdentifier: 4101, bundleIdentifier: "com.valvesoftware.steam", localizedName: "Steam"),
            ProcessCandidate(processIdentifier: 4102, executablePath: "/Applications/Steam.app/Contents/MacOS/steam_osx"),
            ProcessCandidate(processIdentifier: 4103, executablePath: "/Users/gamer/Library/Application Support/Steam/steamwebhelper"),
            ProcessCandidate(processIdentifier: 4104, bundleIdentifier: "com.apple.finder", localizedName: "Finder"),
            ProcessCandidate(processIdentifier: 4105, bundleIdentifier: "com.apple.dock", localizedName: "Dock")
        ]
        for rejected in forbiddenActivated {
            let attributed = SteamProcessAttributionPolicy.attribute(
                pendingLaunch: launch,
                candidates: [rejected],
                activatedCandidate: rejected,
                now: 505.0
            )
            #expect(attributed == nil)
        }
    }

    @Test("Tier 3 matches on-screen Rosetta 2, Wine, CrossOver, and title-matched wrapper windows")
    func tier3WrapperWindowFallbacks() {
        let launch = PendingSteamLaunch(
            appID: 367520,
            title: "Hollow Knight",
            installDirectoryName: "Hollow Knight",
            launchedAt: 1_000.0,
            startedWallDate: baseWallDate,
            baselinePIDs: [5000]
        )

        // Wine / CrossOver wrapper with matching window title
        let winePreloader = ProcessCandidate(
            processIdentifier: 5010,
            executablePath: "/Applications/CrossOver.app/Contents/SharedSupport/CrossOver/bin/wine64-preloader",
            isOnScreenWindow: true,
            windowTitle: "Hollow Knight",
            windowOwnerName: "wine64-preloader"
        )
        let offScreenWine = ProcessCandidate(
            processIdentifier: 5011,
            executablePath: "/usr/local/bin/wineserver",
            isOnScreenWindow: false,
            windowTitle: "Hollow Knight"
        )
        let wineResult = SteamProcessAttributionPolicy.attribute(
            pendingLaunch: launch,
            candidates: [offScreenWine, winePreloader],
            activatedCandidate: nil,
            now: 1_060.0
        )
        #expect(wineResult?.tier == .tier3WindowWrapper)
        #expect(wineResult?.candidate.processIdentifier == 5010)

        // Rosetta 2 translated wrapper process (oahd / title match)
        let rosettaGame = ProcessCandidate(
            processIdentifier: 5020,
            bundleIdentifier: "unity.TeamCherry.HollowKnight",
            localizedName: "Hollow Knight",
            executablePath: "/Library/Apple/usr/libexec/oah/oahd",
            isOnScreenWindow: true,
            windowTitle: "Hollow Knight"
        )
        let rosettaResult = SteamProcessAttributionPolicy.attribute(
            pendingLaunch: launch,
            candidates: [rosettaGame],
            activatedCandidate: nil,
            now: 1_060.0
        )
        #expect(rosettaResult?.tier == .tier3WindowWrapper)
        #expect(rosettaResult?.candidate.processIdentifier == 5020)

        // CrossOver / wineserver wrapper without title match still matches as Tier 3 wrapper
        let crossoverWrapper = ProcessCandidate(
            processIdentifier: 5030,
            localizedName: "CrossOver",
            executablePath: "/Applications/CrossOver.app/Contents/SharedSupport/CrossOver/bin/wineserver",
            isOnScreenWindow: true,
            windowTitle: "Game Window",
            windowOwnerName: "CrossOver"
        )
        let crossoverResult = SteamProcessAttributionPolicy.attribute(
            pendingLaunch: launch,
            candidates: [crossoverWrapper],
            activatedCandidate: nil,
            now: 1_060.0
        )
        #expect(crossoverResult?.tier == .tier3WindowWrapper)
        #expect(crossoverResult?.candidate.processIdentifier == 5030)

        // Off-screen only candidates must not match Tier 3
        let offScreenOnly = SteamProcessAttributionPolicy.attribute(
            pendingLaunch: launch,
            candidates: [offScreenWine],
            activatedCandidate: nil,
            now: 1_060.0
        )
        #expect(offScreenOnly == nil)
    }

    @Test("ProtectedProcessPolicy strictly guards Steam daemon, helpers, and MacGameBar while permitting external games")
    func protectedProcessPolicyExhaustiveChecks() {
        // Protected bundle IDs & executables
        #expect(ProtectedProcessPolicy.isProtected(bundleIdentifier: "com.valvesoftware.steam", executablePath: nil, localizedName: nil))
        #expect(ProtectedProcessPolicy.isProtected(bundleIdentifier: "COM.VALVESOFTWARE.STEAM.HELPER", executablePath: nil, localizedName: nil))
        #expect(ProtectedProcessPolicy.isProtected(bundleIdentifier: "com.valvesoftware.steam.helper.eh", executablePath: nil, localizedName: nil))
        #expect(ProtectedProcessPolicy.isProtected(bundleIdentifier: "com.valvesoftware.steam.helper.gpu", executablePath: nil, localizedName: nil))
        #expect(ProtectedProcessPolicy.isProtected(bundleIdentifier: "com.macgamebar.MacGameBar", executablePath: nil, localizedName: nil))
        #expect(ProtectedProcessPolicy.isProtected(bundleIdentifier: nil, executablePath: "/Applications/Steam.app/Contents/MacOS/steam_osx", localizedName: nil))
        #expect(ProtectedProcessPolicy.isProtected(bundleIdentifier: nil, executablePath: "/Users/gamer/Library/Application Support/Steam/steamwebhelper", localizedName: nil))
        #expect(ProtectedProcessPolicy.isProtected(bundleIdentifier: nil, executablePath: "/tmp/ipcserver", localizedName: nil))
        #expect(ProtectedProcessPolicy.isProtected(bundleIdentifier: nil, executablePath: "/Applications/MacGameBar.app/Contents/MacOS/MacGameBar", localizedName: nil))
        #expect(ProtectedProcessPolicy.isProtected(bundleIdentifier: nil, executablePath: nil, localizedName: "steam_osx"))

        // Bundle path check on ProcessCandidate
        let steamBundleCandidate = ProcessCandidate(
            processIdentifier: 700,
            bundlePath: "/Applications/Steam.app"
        )
        #expect(ProtectedProcessPolicy.isProtected(candidate: steamBundleCandidate))

        // Safe external games (including Valve's own games!) must NOT be protected
        #expect(!ProtectedProcessPolicy.isProtected(
            bundleIdentifier: "com.valvesoftware.portal2",
            executablePath: "/Users/gamer/Library/Application Support/Steam/steamapps/common/Portal 2/portal2_osx",
            localizedName: "Portal 2"
        ))
        #expect(!ProtectedProcessPolicy.isProtected(
            bundleIdentifier: "com.concernedape.stardewvalley",
            executablePath: "/Users/gamer/Library/Application Support/Steam/steamapps/common/Stardew Valley/Contents/MacOS/StardewValley",
            localizedName: "Stardew Valley"
        ))

        let protectedSession = ActiveGameSession(
            id: "steam.helper",
            title: "Steam",
            ecosystem: .steam,
            processIdentifier: 101,
            bundleIdentifier: "com.valvesoftware.steam",
            executablePath: "/Applications/Steam.app/Contents/MacOS/steam_osx",
            isProtectedHelper: false
        )
        #expect(!ProtectedProcessPolicy.canSafelyTerminate(protectedSession))

        let flaggedHelperSession = ActiveGameSession(
            id: "helper.flagged",
            title: "Helper",
            ecosystem: .steam,
            processIdentifier: 102,
            bundleIdentifier: "com.example.game",
            isProtectedHelper: true
        )
        #expect(!ProtectedProcessPolicy.canSafelyTerminate(flaggedHelperSession))

        let safeGameSession = ActiveGameSession(
            id: ActiveGameSession.steamSessionID(appID: 413150),
            title: "Stardew Valley",
            ecosystem: .steam,
            processIdentifier: 2002,
            bundleIdentifier: "com.concernedape.stardewvalley",
            executablePath: "/Users/gamer/Library/Application Support/Steam/steamapps/common/Stardew Valley/Contents/MacOS/StardewValley"
        )
        #expect(ProtectedProcessPolicy.canSafelyTerminate(safeGameSession))
    }
}
