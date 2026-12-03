import Foundation
import Testing
import MacGameBarCore

@Suite("SteamArtworkLocator Priority & Fallback Tests")
struct SteamArtworkLocatorTests {
    @Test("Priority 1a: Modern hashed subfolder library_600x900 beats hashed header, legacy flat files, and local cache")
    func hashedSubfolder600x900TakesHighestPriority() throws {
        let fixture = try makeFixture()
        defer { fixture.cleanup() }

        let hashedDir = fixture.libraryCacheURL
            .appendingPathComponent("620/abcdef123456", isDirectory: true)
        try FileManager.default.createDirectory(at: hashedDir, withIntermediateDirectories: true)

        let hashed600x900 = hashedDir.appendingPathComponent("library_600x900.jpg")
        let hashedHeader = hashedDir.appendingPathComponent("header.jpg")
        let legacy600x900 = fixture.libraryCacheURL.appendingPathComponent("620_library_600x900.jpg")
        let localCache = fixture.cacheDirURL.appendingPathComponent("620.jpg")

        try createDummyFile(at: hashed600x900)
        try createDummyFile(at: hashedHeader)
        try createDummyFile(at: legacy600x900)
        try createDummyFile(at: localCache)

        let result = SteamArtworkLocator.resolveArtwork(
            appID: 620,
            steamRootURL: fixture.steamRootURL,
            cacheDirectoryURL: fixture.cacheDirURL
        )

        #expect(result.cacheKey == "steam-620")
        #expect(result.localFileURL == hashed600x900.standardizedFileURL)
        #expect(result.remoteFallbackURLs.count == 2)
    }

    @Test("Priority 1b: Hashed subfolder header beats legacy flat files when no 600x900 or capsule exists in subfolder")
    func hashedSubfolderHeaderBeatsLegacyFlat() throws {
        let fixture = try makeFixture()
        defer { fixture.cleanup() }

        let hashedDir = fixture.libraryCacheURL
            .appendingPathComponent("620/99887766", isDirectory: true)
        try FileManager.default.createDirectory(at: hashedDir, withIntermediateDirectories: true)

        let hashedHeader = hashedDir.appendingPathComponent("header.jpg")
        let legacy600x900 = fixture.libraryCacheURL.appendingPathComponent("620_library_600x900.jpg")
        let localCache = fixture.cacheDirURL.appendingPathComponent("620.jpg")

        try createDummyFile(at: hashedHeader)
        try createDummyFile(at: legacy600x900)
        try createDummyFile(at: localCache)

        let result = SteamArtworkLocator.resolveArtwork(
            appID: 620,
            steamRootURL: fixture.steamRootURL,
            cacheDirectoryURL: fixture.cacheDirURL
        )

        #expect(result.localFileURL == hashedHeader.standardizedFileURL)
    }

    @Test("Priority 2: Legacy flat 600x900 beats legacy flat header and local cache, and legacy header beats local cache")
    func legacyFlatPrecedenceOverLocalCache() throws {
        let fixture = try makeFixture()
        defer { fixture.cleanup() }

        // Unrelated non-capsule file in modern subfolder (e.g. logo.png) must not block legacy flat fallback
        let appSubfolder = fixture.libraryCacheURL.appendingPathComponent("1145360", isDirectory: true)
        try FileManager.default.createDirectory(at: appSubfolder, withIntermediateDirectories: true)
        try createDummyFile(at: appSubfolder.appendingPathComponent("logo.png"))

        let legacy600x900 = fixture.libraryCacheURL.appendingPathComponent("1145360_library_600x900.jpg")
        let legacyHeader = fixture.libraryCacheURL.appendingPathComponent("1145360_header.jpg")
        let localCache = fixture.cacheDirURL.appendingPathComponent("1145360.jpg")

        try createDummyFile(at: legacy600x900)
        try createDummyFile(at: legacyHeader)
        try createDummyFile(at: localCache)

        let with600x900 = SteamArtworkLocator.resolveArtwork(
            appID: 1145360,
            steamRootURL: fixture.steamRootURL,
            cacheDirectoryURL: fixture.cacheDirURL
        )
        #expect(with600x900.localFileURL == legacy600x900.standardizedFileURL)

        // Removing legacy 600x900 falls back to legacy header ahead of local cache
        try FileManager.default.removeItem(at: legacy600x900)
        let withHeaderOnly = SteamArtworkLocator.resolveArtwork(
            appID: 1145360,
            steamRootURL: fixture.steamRootURL,
            cacheDirectoryURL: fixture.cacheDirURL
        )
        #expect(withHeaderOnly.localFileURL == legacyHeader.standardizedFileURL)
    }

    @Test("Priority 3: Local MacGameBar disk cache is returned when Steam librarycache has no matching files")
    func localCacheUsedWhenSteamLibraryCacheAbsent() throws {
        let fixture = try makeFixture()
        defer { fixture.cleanup() }

        let localCache = fixture.cacheDirURL.appendingPathComponent("504230.jpg")
        try createDummyFile(at: localCache)

        let result = SteamArtworkLocator.resolveArtwork(
            appID: 504230,
            steamRootURL: fixture.steamRootURL,
            cacheDirectoryURL: fixture.cacheDirURL
        )

        #expect(result.cacheKey == "steam-504230")
        #expect(result.localFileURL == localCache.standardizedFileURL)
    }

    @Test("Priority 4: Missing local artwork returns nil localFileURL with exact HTTPS Steam CDN fallback URLs")
    func fallsBackToStrictHTTPSSteamCDNURLsWhenNoLocalFileExists() throws {
        let fixture = try makeFixture()
        defer { fixture.cleanup() }

        let result = SteamArtworkLocator.resolveArtwork(
            appID: 367520,
            steamRootURL: fixture.steamRootURL,
            cacheDirectoryURL: fixture.cacheDirURL
        )

        #expect(result.cacheKey == "steam-367520")
        #expect(result.localFileURL == nil)
        #expect(result.remoteFallbackURLs.map(\.absoluteString) == [
            "https://shared.fastly.steamstatic.com/store_item_assets/steam/apps/367520/library_600x900.jpg",
            "https://shared.fastly.steamstatic.com/store_item_assets/steam/apps/367520/header.jpg"
        ])
    }

    @Test("Invalid zero or negative AppIDs return empty artwork reference without CDN URLs")
    func rejectsInvalidAppIDs() throws {
        let fixture = try makeFixture()
        defer { fixture.cleanup() }

        for invalidID in [0, -1, -999] {
            let result = SteamArtworkLocator.resolveArtwork(
                appID: invalidID,
                steamRootURL: fixture.steamRootURL,
                cacheDirectoryURL: fixture.cacheDirURL
            )
            #expect(result.cacheKey == "steam:invalid")
            #expect(result.localFileURL == nil)
            #expect(result.remoteFallbackURLs.isEmpty)
            #expect(SteamArtworkLocator.remoteCDNURLs(for: invalidID).isEmpty)
        }
    }

    private struct ArtworkFixture {
        let rootURL: URL
        let steamRootURL: URL
        let libraryCacheURL: URL
        let cacheDirURL: URL

        func cleanup() {
            try? FileManager.default.removeItem(at: rootURL)
        }
    }

    private func makeFixture() throws -> ArtworkFixture {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(
            "MacGameBar-ArtworkTests-\(UUID().uuidString)",
            isDirectory: true
        )
        let steamRoot = root.appendingPathComponent("Steam", isDirectory: true)
        let libraryCache = steamRoot.appendingPathComponent("appcache/librarycache", isDirectory: true)
        let cacheDir = root.appendingPathComponent("Cache", isDirectory: true)

        try fm.createDirectory(at: libraryCache, withIntermediateDirectories: true)
        try fm.createDirectory(at: cacheDir, withIntermediateDirectories: true)

        return ArtworkFixture(
            rootURL: root,
            steamRootURL: steamRoot,
            libraryCacheURL: libraryCache,
            cacheDirURL: cacheDir
        )
    }

    private func createDummyFile(at url: URL) throws {
        try Data([0xFF, 0xD8, 0xFF, 0xD9]).write(to: url)
    }
}
