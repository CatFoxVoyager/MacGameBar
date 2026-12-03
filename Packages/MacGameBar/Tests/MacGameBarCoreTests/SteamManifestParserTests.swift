import Foundation
import Testing
import MacGameBarCore

@Suite("SteamManifestParser Multi-Volume Discovery, Filter & Sorting Tests")
struct SteamManifestParserTests {
    @Test("Parses modern path-based libraryfolders.vdf with external drives and case-insensitive path deduplication")
    func parsesModernLibraryFoldersAndDeduplicates() throws {
        let vdf = """
        "libraryfolders"
        {
            "0"
            {
                "path"      "/Users/player/Library/Application Support/Steam/"
                "label"     "Macintosh HD"
                "mounted"   "1"
            }
            "1"
            {
                "path"      "/Volumes/GameSSD/SteamLibrary/"
                "label"     "External NVMe"
                "mounted"   "1"
            }
            "2"
            {
                "path"      "/volumes/gamessd/SteamLibrary"
                "label"     "Duplicate Case"
                "mounted"   "1"
            }
            "3"
            {
                "path"      "/Volumes/OfflineDrive/Steam"
                "label"     "Unplugged"
                "mounted"   "0"
            }
        }
        """

        let folders = try SteamManifestParser.parseLibraryFolders(
            vdfText: vdf,
            defaultSteamRoot: "/Users/player/Library/Application Support/Steam"
        )

        #expect(folders.count == 3)
        #expect(folders[0] == SteamLibraryFolder(
            path: "/Users/player/Library/Application Support/Steam",
            label: "Macintosh HD",
            mounted: true
        ))
        #expect(folders[1] == SteamLibraryFolder(
            path: "/Volumes/GameSSD/SteamLibrary",
            label: "External NVMe",
            mounted: true
        ))
        #expect(folders[2] == SteamLibraryFolder(
            path: "/Volumes/OfflineDrive/Steam",
            label: "Unplugged",
            mounted: false
        ))
    }

    @Test("Parses legacy flat numeric libraryfolders.vdf, skipping metadata keys and including default root")
    func parsesLegacyNumericLibraryFolders() throws {
        let legacyVDF = """
        "LibraryFolders"
        {
            "TimeNextStatsReport"   "1700000000"
            "ContentStatsID"        "-1234567890"
            "1"                     "/Volumes/ExternalSSD/SteamLibrary/"
            "2"                     "/Volumes/ArchiveHDD/SteamGames"
        }
        """

        let folders = try SteamManifestParser.parseLibraryFolders(
            vdfText: legacyVDF,
            defaultSteamRoot: "/Users/player/Library/Application Support/Steam"
        )

        #expect(folders.map(\.path) == [
            "/Users/player/Library/Application Support/Steam",
            "/Volumes/ExternalSSD/SteamLibrary",
            "/Volumes/ArchiveHDD/SteamGames"
        ])
    }

    @Test("StateFlags bit 4 check and SteamAppFilter exclude tools, runtimes, redistributables, and partial installs")
    func stateFlagsAndSteamAppFilter() throws {
        let installed = SteamAppManifest(
            appID: 620,
            name: "Portal 2",
            installDir: "Portal 2",
            stateFlags: 4,
            libraryRootPath: "/Steam"
        )
        let installedWithUpdate = SteamAppManifest(
            appID: 1145360,
            name: "Hades",
            installDir: "Hades",
            stateFlags: 68, // 64 | 4
            libraryRootPath: "/Steam"
        )
        let downloading = SteamAppManifest(
            appID: 1086940,
            name: "Baldur's Gate 3",
            installDir: "Baldurs Gate 3",
            stateFlags: 1026, // bit 4 NOT set
            libraryRootPath: "/Steam"
        )
        let uninstalled = SteamAppManifest(
            appID: 400,
            name: "Portal",
            installDir: "Portal",
            stateFlags: 0,
            libraryRootPath: "/Steam"
        )
        let redist = SteamAppManifest(
            appID: 228980,
            name: "Steamworks Common Redistributables",
            installDir: "Steamworks Shared",
            stateFlags: 4,
            libraryRootPath: "/Steam"
        )
        let proton = SteamAppManifest(
            appID: 1493710,
            name: "Proton Experimental",
            installDir: "Proton - Experimental",
            stateFlags: 4,
            libraryRootPath: "/Steam"
        )
        let linuxRuntime = SteamAppManifest(
            appID: 1628350,
            name: "Steam Linux Runtime 3.0 (sniper)",
            installDir: "SteamLinuxRuntime_sniper",
            stateFlags: 4,
            libraryRootPath: "/Steam"
        )
        let steamVR = SteamAppManifest(
            appID: 250820,
            name: "SteamVR",
            installDir: "SteamVR",
            stateFlags: 4,
            libraryRootPath: "/Steam"
        )
        let soundtrack = SteamAppManifest(
            appID: 999100,
            name: "Hades Original Soundtrack",
            installDir: "Hades OST",
            stateFlags: 4,
            libraryRootPath: "/Steam"
        )
        let dedicatedServer = SteamAppManifest(
            appID: 999101,
            name: "Valheim Dedicated Server",
            installDir: "Valheim dedicated server",
            stateFlags: 4,
            libraryRootPath: "/Steam"
        )
        let emptyName = SteamAppManifest(
            appID: 999102,
            name: "   ",
            installDir: "SomeDir",
            stateFlags: 4,
            libraryRootPath: "/Steam"
        )

        #expect(installed.isFullyInstalled)
        #expect(installedWithUpdate.isFullyInstalled)
        #expect(!downloading.isFullyInstalled)
        #expect(!uninstalled.isFullyInstalled)

        #expect(SteamAppFilter.shouldInclude(installed))
        #expect(SteamAppFilter.shouldInclude(installedWithUpdate))
        #expect(!SteamAppFilter.shouldInclude(downloading))
        #expect(!SteamAppFilter.shouldInclude(uninstalled))
        #expect(!SteamAppFilter.shouldInclude(redist))
        #expect(!SteamAppFilter.shouldInclude(proton))
        #expect(!SteamAppFilter.shouldInclude(linuxRuntime))
        #expect(!SteamAppFilter.shouldInclude(steamVR))
        #expect(!SteamAppFilter.shouldInclude(soundtrack))
        #expect(!SteamAppFilter.shouldInclude(dedicatedServer))
        #expect(!SteamAppFilter.shouldInclude(emptyName))
    }

    @Test("Discovers installed games across internal and external drives, merges multi-account LastPlayed with local timestamps, and sorts deterministically")
    func discoversMultiVolumeLibraryAndSortsByLastPlayedThenAlphabetically() throws {
        let fm = FileManager.default
        let tempRoot = fm.temporaryDirectory.appendingPathComponent("MacGameBar-SteamTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: tempRoot) }

        let steamRoot = tempRoot.appendingPathComponent("Steam", isDirectory: true)
        let internalApps = steamRoot.appendingPathComponent("steamapps", isDirectory: true)
        let externalRoot = tempRoot.appendingPathComponent("Volumes/GameSSD/SteamLibrary", isDirectory: true)
        let externalApps = externalRoot.appendingPathComponent("steamapps", isDirectory: true)
        let unmountedRoot = tempRoot.appendingPathComponent("Volumes/UnmountedSSD/SteamLibrary", isDirectory: true)
        let cacheDir = tempRoot.appendingPathComponent("Cache", isDirectory: true)

        try fm.createDirectory(at: internalApps, withIntermediateDirectories: true)
        try fm.createDirectory(at: externalApps, withIntermediateDirectories: true)
        try fm.createDirectory(at: cacheDir, withIntermediateDirectories: true)

        let libraryFoldersVDF = """
        "libraryfolders"
        {
            "0"
            {
                "path"      "\(steamRoot.path)"
                "label"     "Internal"
                "mounted"   "1"
            }
            "1"
            {
                "path"      "\(externalRoot.path)"
                "label"     "GameSSD"
                "mounted"   "1"
            }
            "2"
            {
                "path"      "\(unmountedRoot.path)"
                "label"     "Offline"
                "mounted"   "0"
            }
        }
        """
        try writeUTF8(libraryFoldersVDF, to: internalApps.appendingPathComponent("libraryfolders.vdf"))

        // Internal drive: Portal 2 (valid), Celeste (valid, never played), Redistributable (filtered), Downloading BG3 (filtered), Corrupt ACF (skipped)
        try writeUTF8(
            makeACF(appID: 620, name: "Portal 2", installDir: "Portal 2", stateFlags: 4, sizeOnDisk: 12_000_000_000),
            to: internalApps.appendingPathComponent("appmanifest_620.acf")
        )
        try writeUTF8(
            makeACF(appID: 504230, name: "Celeste", installDir: "Celeste", stateFlags: 4, sizeOnDisk: 1_200_000_000),
            to: internalApps.appendingPathComponent("appmanifest_504230.acf")
        )
        try writeUTF8(
            makeACF(appID: 228980, name: "Steamworks Common Redistributables", installDir: "Steamworks Shared", stateFlags: 4),
            to: internalApps.appendingPathComponent("appmanifest_228980.acf")
        )
        try writeUTF8(
            makeACF(appID: 1086940, name: "Baldur's Gate 3", installDir: "Baldurs Gate 3", stateFlags: 1026),
            to: internalApps.appendingPathComponent("appmanifest_1086940.acf")
        )
        try writeUTF8(
            "\"AppState\" { \"appid\" \"unclosed",
            to: internalApps.appendingPathComponent("appmanifest_999999.acf")
        )

        // External drive: Hades (StateFlags 68 = valid), Hollow Knight (valid, never played), Proton Experimental (filtered), SteamVR (filtered), Soundtrack (filtered), Empty name (filtered)
        try writeUTF8(
            makeACF(appID: 1145360, name: "Hades", installDir: "Hades", stateFlags: 68, sizeOnDisk: 11_000_000_000),
            to: externalApps.appendingPathComponent("appmanifest_1145360.acf")
        )
        try writeUTF8(
            makeACF(appID: 367520, name: "Hollow Knight", installDir: "Hollow Knight", stateFlags: 4, sizeOnDisk: 9_000_000_000),
            to: externalApps.appendingPathComponent("appmanifest_367520.acf")
        )
        try writeUTF8(
            makeACF(appID: 1493710, name: "Proton Experimental", installDir: "Proton - Experimental", stateFlags: 4),
            to: externalApps.appendingPathComponent("appmanifest_1493710.acf")
        )
        try writeUTF8(
            makeACF(appID: 250820, name: "SteamVR", installDir: "SteamVR", stateFlags: 4),
            to: externalApps.appendingPathComponent("appmanifest_250820.acf")
        )
        try writeUTF8(
            makeACF(appID: 888001, name: "Hollow Knight Soundtrack", installDir: "Hollow Knight OST", stateFlags: 4),
            to: externalApps.appendingPathComponent("appmanifest_888001.acf")
        )
        try writeUTF8(
            makeACF(appID: 888002, name: "", installDir: "EmptyTitle", stateFlags: 4),
            to: externalApps.appendingPathComponent("appmanifest_888002.acf")
        )

        // Two Steam userdata accounts with overlapping LastPlayed timestamps
        let user1ConfigDir = steamRoot.appendingPathComponent("userdata/111111/config", isDirectory: true)
        let user2ConfigDir = steamRoot.appendingPathComponent("userdata/222222/config", isDirectory: true)
        try fm.createDirectory(at: user1ConfigDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: user2ConfigDir, withIntermediateDirectories: true)

        try writeUTF8(
            """
            "UserLocalConfigStore"
            {
                "Software"
                {
                    "Valve"
                    {
                        "Steam"
                        {
                            "apps"
                            {
                                "620"
                                {
                                    "LastPlayed" "1700001000"
                                }
                                "1145360"
                                {
                                    "LastPlayed" "1700002000"
                                }
                            }
                        }
                    }
                }
            }
            """,
            to: user1ConfigDir.appendingPathComponent("localconfig.vdf")
        )
        try writeUTF8(
            """
            "UserLocalConfigStore"
            {
                "Software"
                {
                    "Valve"
                    {
                        "Steam"
                        {
                            "apps"
                            {
                                "620"
                                {
                                    "LastPlayed" "1700005000"
                                }
                            }
                        }
                    }
                }
            }
            """,
            to: user2ConfigDir.appendingPathComponent("localconfig.vdf")
        )

        // Local launch timestamp overrides Hades to be the most recent (1700009000 > 1700005000)
        let localOverrides: [Int: Date] = [
            1145360: Date(timeIntervalSince1970: 1_700_009_000)
        ]

        let games = SteamManifestParser.discoverInstalledGames(
            steamRootURL: steamRoot,
            artworkCacheDirectory: cacheDir,
            localLaunchTimestamps: localOverrides,
            fileManager: fm
        )

        // Expected order: Hades (1700009000), Portal 2 (1700005000), Celeste (nil, 'C'), Hollow Knight (nil, 'H')
        #expect(games.map(\.title) == ["Hades", "Portal 2", "Celeste", "Hollow Knight"])
        #expect(games.map(\.id) == ["steam:1145360", "steam:620", "steam:504230", "steam:367520"])
        #expect(games.allSatisfy { $0.ecosystem == .steam })

        #expect(games[0].lastPlayed == Date(timeIntervalSince1970: 1_700_009_000))
        #expect(games[0].launchTarget == .steamApp(appID: 1145360))
        #expect(games[0].launchTarget.launchURL?.absoluteString == "steam://rungameid/1145360")
        #expect(games[0].sizeOnDiskBytes == 11_000_000_000)

        #expect(games[1].lastPlayed == Date(timeIntervalSince1970: 1_700_005_000))
        #expect(games[2].lastPlayed == nil)
        #expect(games[3].lastPlayed == nil)
    }

    @Test("Empty or missing steamapps directory returns empty list without crashing")
    func handlesEmptyOrMissingSteamRootCleanly() throws {
        let fm = FileManager.default
        let nonexistentRoot = fm.temporaryDirectory.appendingPathComponent("MacGameBar-MissingSteam-\(UUID().uuidString)", isDirectory: true)
        let cacheDir = fm.temporaryDirectory.appendingPathComponent("MacGameBar-MissingCache-\(UUID().uuidString)", isDirectory: true)

        let missingResult = SteamManifestParser.discoverInstalledGames(
            steamRootURL: nonexistentRoot,
            artworkCacheDirectory: cacheDir,
            fileManager: fm
        )
        #expect(missingResult.isEmpty)

        // Fresh empty Steam root (no libraryfolders.vdf, empty steamapps)
        let freshSteamRoot = fm.temporaryDirectory.appendingPathComponent("MacGameBar-FreshSteam-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: freshSteamRoot) }
        try fm.createDirectory(
            at: freshSteamRoot.appendingPathComponent("steamapps", isDirectory: true),
            withIntermediateDirectories: true
        )

        let freshResult = SteamManifestParser.discoverInstalledGames(
            steamRootURL: freshSteamRoot,
            artworkCacheDirectory: cacheDir,
            fileManager: fm
        )
        #expect(freshResult.isEmpty)
    }

    @Test("GameLaunchTarget validates positive Steam AppIDs strictly and rejects zero or negative values")
    func validatesSteamRunGameURLStrictPositiveAppID() {
        #expect(GameLaunchTarget.validatedSteamRunGameURL(appID: 0) == nil)
        #expect(GameLaunchTarget.validatedSteamRunGameURL(appID: -1) == nil)
        #expect(GameLaunchTarget.validatedSteamRunGameURL(appID: -42) == nil)
        #expect(GameLaunchTarget.steamApp(appID: 0).launchURL == nil)
        #expect(GameLaunchTarget.steamApp(appID: -42).launchURL == nil)

        #expect(GameLaunchTarget.validatedSteamRunGameURL(appID: 620)?.absoluteString == "steam://rungameid/620")
        #expect(GameLaunchTarget.steamApp(appID: 620).launchURL?.absoluteString == "steam://rungameid/620")
        #expect(GameLaunchTarget.steamBigPicture.launchURL?.absoluteString == "steam://open/bigpicture")
    }

    private func makeACF(
        appID: Int,
        name: String,
        installDir: String,
        stateFlags: Int,
        sizeOnDisk: Int64 = 1_000_000
    ) -> String {
        """
        "AppState"
        {
            "appid"         "\(appID)"
            "name"          "\(name)"
            "StateFlags"    "\(stateFlags)"
            "installdir"    "\(installDir)"
            "LastUpdated"   "1700000000"
            "SizeOnDisk"    "\(sizeOnDisk)"
        }
        """
    }

    private func writeUTF8(_ text: String, to url: URL) throws {
        try Data(text.utf8).write(to: url)
    }
}
