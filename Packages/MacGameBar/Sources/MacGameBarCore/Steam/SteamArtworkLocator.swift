import Foundation

public struct SteamArtworkLocator: Sendable {
    private static let supportedImageExtensions: Set<String> = ["jpg", "jpeg", "png"]

    public static func remoteCDNURLs(for appID: Int) -> [URL] {
        guard appID > 0 else { return [] }
        let base = "https://shared.fastly.steamstatic.com/store_item_assets/steam/apps/\(appID)"
        return [
            "\(base)/library_600x900.jpg",
            "\(base)/header.jpg"
        ].compactMap(URL.init(string:))
    }

    public static func cacheFileURL(for appID: Int, in cacheDirectoryURL: URL) -> URL {
        cacheDirectoryURL.appendingPathComponent("\(appID).jpg", isDirectory: false)
    }

    public static func resolveArtwork(
        appID: Int,
        steamRootURL: URL,
        cacheDirectoryURL: URL,
        fileManager: FileManager = .default
    ) -> GameArtworkReference {
        guard appID > 0 else {
            return GameArtworkReference(
                cacheKey: "steam:invalid",
                localFileURL: nil,
                remoteFallbackURLs: []
            )
        }

        let libraryCacheURL = steamRootURL
            .appendingPathComponent("appcache", isDirectory: true)
            .appendingPathComponent("librarycache", isDirectory: true)

        let matchedURL =
            findModernSubfolderArtwork(
                appID: appID,
                libraryCacheURL: libraryCacheURL,
                fileManager: fileManager
            )
            ?? findLegacyFlatArtwork(
                appID: appID,
                libraryCacheURL: libraryCacheURL,
                fileManager: fileManager
            )
            ?? findCachedArtwork(
                appID: appID,
                cacheDirectoryURL: cacheDirectoryURL,
                fileManager: fileManager
            )

        return GameArtworkReference(
            cacheKey: "steam-\(appID)",
            localFileURL: matchedURL,
            remoteFallbackURLs: remoteCDNURLs(for: appID)
        )
    }

    private static func findModernSubfolderArtwork(
        appID: Int,
        libraryCacheURL: URL,
        fileManager: FileManager
    ) -> URL? {
        let appDirectoryURL = libraryCacheURL.appendingPathComponent(
            String(appID),
            isDirectory: true
        )
        guard isExistingDirectory(appDirectoryURL, fileManager: fileManager) else {
            return nil
        }

        var candidates: [(rank: Int, url: URL)] = []
        collectArtworkCandidates(
            in: appDirectoryURL,
            remainingSubdirectoryDepth: 1,
            fileManager: fileManager,
            candidates: &candidates
        )

        candidates.sort { lhs, rhs in
            if lhs.rank != rhs.rank {
                return lhs.rank < rhs.rank
            }
            return lhs.url.path < rhs.url.path
        }

        return candidates.first?.url
    }

    private static func collectArtworkCandidates(
        in directoryURL: URL,
        remainingSubdirectoryDepth: Int,
        fileManager: FileManager,
        candidates: inout [(rank: Int, url: URL)]
    ) {
        guard let entries = try? fileManager.contentsOfDirectory(atPath: directoryURL.path) else {
            return
        }

        for entry in entries.sorted() {
            let entryURL = directoryURL.appendingPathComponent(entry)
            var isDirectory: ObjCBool = false
            guard fileManager.fileExists(atPath: entryURL.path, isDirectory: &isDirectory) else {
                continue
            }

            if isDirectory.boolValue {
                if remainingSubdirectoryDepth > 0 {
                    collectArtworkCandidates(
                        in: entryURL,
                        remainingSubdirectoryDepth: remainingSubdirectoryDepth - 1,
                        fileManager: fileManager,
                        candidates: &candidates
                    )
                }
                continue
            }

            let fileExtension = entryURL.pathExtension.lowercased()
            guard supportedImageExtensions.contains(fileExtension) else {
                continue
            }

            if let rank = artworkRank(forFilename: entry) {
                candidates.append((rank: rank, url: entryURL.standardizedFileURL))
            }
        }
    }

    private static func artworkRank(forFilename filename: String) -> Int? {
        let lowered = filename.lowercased()
        if lowered.contains("library_600x900") {
            return 0
        }
        if lowered.contains("library_capsule") {
            return 1
        }
        if lowered.contains("header") {
            return 2
        }
        return nil
    }

    private static func findLegacyFlatArtwork(
        appID: Int,
        libraryCacheURL: URL,
        fileManager: FileManager
    ) -> URL? {
        let candidateFileNames = [
            "\(appID)_library_600x900.jpg",
            "\(appID)_library_600x900.png",
            "\(appID)_library_capsule.jpg",
            "\(appID)_library_capsule.png",
            "\(appID)_header.jpg",
            "\(appID)_header.png"
        ]

        for fileName in candidateFileNames {
            let candidateURL = libraryCacheURL.appendingPathComponent(fileName, isDirectory: false)
            if isExistingRegularFile(candidateURL, fileManager: fileManager) {
                return candidateURL.standardizedFileURL
            }
        }

        return nil
    }

    private static func findCachedArtwork(
        appID: Int,
        cacheDirectoryURL: URL,
        fileManager: FileManager
    ) -> URL? {
        let candidates = [
            cacheFileURL(for: appID, in: cacheDirectoryURL),
            cacheDirectoryURL.appendingPathComponent("\(appID).png", isDirectory: false)
        ]

        for candidateURL in candidates {
            if isExistingRegularFile(candidateURL, fileManager: fileManager) {
                return candidateURL.standardizedFileURL
            }
        }

        return nil
    }

    private static func isExistingDirectory(_ url: URL, fileManager: FileManager) -> Bool {
        var isDirectory: ObjCBool = false
        return fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory)
            && isDirectory.boolValue
    }

    private static func isExistingRegularFile(_ url: URL, fileManager: FileManager) -> Bool {
        var isDirectory: ObjCBool = false
        return fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory)
            && !isDirectory.boolValue
    }
}
