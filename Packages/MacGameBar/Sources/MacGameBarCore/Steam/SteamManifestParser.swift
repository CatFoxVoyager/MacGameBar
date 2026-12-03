import Foundation

public enum SteamManifestParseError: Error, Equatable, Sendable {
    case missingSection(String)
    case missingRequiredField(String)
    case invalidFieldValue(field: String, value: String)
}

public struct SteamLibraryFolder: Equatable, Hashable, Sendable {
    public let path: String
    public let label: String?
    public let mounted: Bool?

    public init(path: String, label: String? = nil, mounted: Bool? = nil) {
        self.path = path
        self.label = label
        self.mounted = mounted
    }
}

public struct SteamAppManifest: Equatable, Hashable, Sendable {
    public let appID: Int
    public let name: String
    public let installDir: String
    public let stateFlags: Int
    public let lastUpdated: Date?
    public let sizeOnDiskBytes: Int64?
    public let libraryRootPath: String

    public var isFullyInstalled: Bool {
        (stateFlags & 4) != 0
    }

    public init(
        appID: Int,
        name: String,
        installDir: String,
        stateFlags: Int,
        lastUpdated: Date? = nil,
        sizeOnDiskBytes: Int64? = nil,
        libraryRootPath: String
    ) {
        self.appID = appID
        self.name = name
        self.installDir = installDir
        self.stateFlags = stateFlags
        self.lastUpdated = lastUpdated
        self.sizeOnDiskBytes = sizeOnDiskBytes
        self.libraryRootPath = libraryRootPath
    }
}

public enum SteamAppFilter: Sendable {
    public static let excludedAppIDs: Set<Int> = [
        228980,  // Steamworks Common Redistributables
        250820,  // SteamVR
        1070560, // Steam Linux Runtime 1.0 (scout)
        1391110, // Steam Linux Runtime 2.0 (soldier)
        1628350, // Steam Linux Runtime 3.0 (sniper)
        1493710, // Proton Experimental
        858210,  // Proton 3.7
        961940,  // Proton 3.16
        1054830, // Proton 4.2
        1113280, // Proton 4.11
        1245040, // Proton 5.0
        1420170, // Proton 5.13
        1580130, // Proton 6.3
        1887720, // Proton 7.0
        2180100, // Proton Hotfix
        2348590, // Proton 8.0
        2805730, // Proton 9.0
        1826330, // Proton EasyAntiCheat Runtime
        1161040  // Proton BattlEye Runtime
    ]

    public static let excludedTitlePatterns: [String] = [
        "steamworks common redistributables",
        "steam linux runtime",
        "steamvr",
        "proton ",
        "proton-",
        "dedicated server",
        "soundtrack",
        "redistributable",
        " tool",
        " sdk"
    ]

    public static func shouldInclude(_ manifest: SteamAppManifest) -> Bool {
        guard manifest.appID > 0 else { return false }
        guard manifest.isFullyInstalled else { return false }

        let trimmedName = manifest.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedInstallDir = manifest.installDir.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty, !trimmedInstallDir.isEmpty else { return false }

        guard !excludedAppIDs.contains(manifest.appID) else { return false }

        let loweredName = trimmedName.lowercased()
        if loweredName == "proton" {
            return false
        }

        for pattern in excludedTitlePatterns where loweredName.contains(pattern) {
            return false
        }

        return true
    }
}

public struct SteamManifestParser: Sendable {
    public static func parseLibraryFolders(
        vdfText: String,
        defaultSteamRoot: String? = nil
    ) throws -> [SteamLibraryFolder] {
        let document = try VDFParser.parse(vdfText)
        let folderEntries = document.objectEntries(forKeyCaseInsensitive: "libraryfolders") ?? []

        var folders: [SteamLibraryFolder] = []
        var seenNormalizedPaths: Set<String> = []

        for entry in folderEntries {
            switch entry.value {
            case .object:
                guard let rawPath = entry.value.stringValue(forKeyCaseInsensitive: "path") else {
                    continue
                }
                let normalized = normalizeLibraryPath(rawPath)
                guard !normalized.isEmpty else { continue }
                let dedupeKey = normalized.lowercased()
                guard seenNormalizedPaths.insert(dedupeKey).inserted else { continue }

                let rawLabel = entry.value
                    .stringValue(forKeyCaseInsensitive: "label")?
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                let label = (rawLabel?.isEmpty == false) ? rawLabel : nil

                let mounted = parseOptionalBool(
                    entry.value.stringValue(forKeyCaseInsensitive: "mounted")
                )

                folders.append(
                    SteamLibraryFolder(path: normalized, label: label, mounted: mounted)
                )

            case .string(let rawPath):
                guard Int(entry.key) != nil else { continue }
                let normalized = normalizeLibraryPath(rawPath)
                guard !normalized.isEmpty else { continue }
                let dedupeKey = normalized.lowercased()
                guard seenNormalizedPaths.insert(dedupeKey).inserted else { continue }

                folders.append(SteamLibraryFolder(path: normalized, label: nil, mounted: nil))
            }
        }

        if let defaultSteamRoot {
            let normalizedDefault = normalizeLibraryPath(defaultSteamRoot)
            if !normalizedDefault.isEmpty {
                let dedupeKey = normalizedDefault.lowercased()
                if seenNormalizedPaths.insert(dedupeKey).inserted {
                    folders.insert(
                        SteamLibraryFolder(path: normalizedDefault, label: nil, mounted: true),
                        at: 0
                    )
                }
            }
        }

        return folders
    }

    public static func parseAppManifest(
        acfText: String,
        libraryRootPath: String
    ) throws -> SteamAppManifest {
        let document = try VDFParser.parse(acfText)
        guard let appState = document.value(forKeyCaseInsensitive: "AppState") else {
            throw SteamManifestParseError.missingSection("AppState")
        }

        guard let rawAppID = appState.stringValue(forKeyCaseInsensitive: "appid") else {
            throw SteamManifestParseError.missingRequiredField("appid")
        }
        let trimmedAppID = rawAppID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let appID = Int(trimmedAppID) else {
            throw SteamManifestParseError.invalidFieldValue(field: "appid", value: rawAppID)
        }

        guard let rawStateFlags = appState.stringValue(forKeyCaseInsensitive: "StateFlags") else {
            throw SteamManifestParseError.missingRequiredField("StateFlags")
        }
        let trimmedStateFlags = rawStateFlags.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let stateFlags = Int(trimmedStateFlags) else {
            throw SteamManifestParseError.invalidFieldValue(
                field: "StateFlags",
                value: rawStateFlags
            )
        }

        let name = appState.stringValue(forKeyCaseInsensitive: "name") ?? ""
        let installDir = appState.stringValue(forKeyCaseInsensitive: "installdir") ?? ""

        let lastUpdated: Date?
        if let rawLastUpdated = appState.stringValue(forKeyCaseInsensitive: "LastUpdated")?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           let seconds = TimeInterval(rawLastUpdated),
           seconds > 0 {
            lastUpdated = Date(timeIntervalSince1970: seconds)
        } else {
            lastUpdated = nil
        }

        let sizeOnDiskBytes: Int64?
        if let rawSize = appState.stringValue(forKeyCaseInsensitive: "SizeOnDisk")?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           let parsedSize = Int64(rawSize),
           parsedSize >= 0 {
            sizeOnDiskBytes = parsedSize
        } else {
            sizeOnDiskBytes = nil
        }

        return SteamAppManifest(
            appID: appID,
            name: name,
            installDir: installDir,
            stateFlags: stateFlags,
            lastUpdated: lastUpdated,
            sizeOnDiskBytes: sizeOnDiskBytes,
            libraryRootPath: normalizeLibraryPath(libraryRootPath)
        )
    }

    public static func parseLocalConfigLastPlayed(vdfText: String) throws -> [Int: Date] {
        let document = try VDFParser.parse(vdfText)
        guard let appsValue = document
            .value(forKeyCaseInsensitive: "UserLocalConfigStore")?
            .value(forKeyCaseInsensitive: "Software")?
            .value(forKeyCaseInsensitive: "Valve")?
            .value(forKeyCaseInsensitive: "Steam")?
            .value(forKeyCaseInsensitive: "apps")
        else {
            return [:]
        }

        var result: [Int: Date] = [:]
        for entry in appsValue.entries {
            guard let appID = Int(entry.key.trimmingCharacters(in: .whitespacesAndNewlines)),
                  appID > 0
            else {
                continue
            }

            guard let rawLastPlayed = entry.value
                .stringValue(forKeyCaseInsensitive: "LastPlayed")?
                .trimmingCharacters(in: .whitespacesAndNewlines),
                let seconds = TimeInterval(rawLastPlayed),
                seconds > 0
            else {
                continue
            }

            let date = Date(timeIntervalSince1970: seconds)
            if let existing = result[appID] {
                if date > existing {
                    result[appID] = date
                }
            } else {
                result[appID] = date
            }
        }

        return result
    }

    public static func discoverInstalledGames(
        steamRootURL: URL,
        artworkCacheDirectory: URL,
        localLaunchTimestamps: [Int: Date] = [:],
        fileManager: FileManager = .default
    ) -> [GameCatalogItem] {
        let normalizedSteamRoot = steamRootURL.standardizedFileURL
        let libraries = resolveLibraryFolders(
            steamRootURL: normalizedSteamRoot,
            fileManager: fileManager
        )

        var mergedLastPlayed = loadLocalConfigLastPlayed(
            steamRootURL: normalizedSteamRoot,
            fileManager: fileManager
        )
        for (appID, localDate) in localLaunchTimestamps where appID > 0 {
            if let existing = mergedLastPlayed[appID] {
                if localDate > existing {
                    mergedLastPlayed[appID] = localDate
                }
            } else {
                mergedLastPlayed[appID] = localDate
            }
        }

        var discoveredByAppID: [Int: GameCatalogItem] = [:]

        for library in libraries {
            if library.mounted == false {
                continue
            }

            let steamAppsURL = URL(fileURLWithPath: library.path, isDirectory: true)
                .appendingPathComponent("steamapps", isDirectory: true)

            var isDirectory: ObjCBool = false
            guard fileManager.fileExists(atPath: steamAppsURL.path, isDirectory: &isDirectory),
                  isDirectory.boolValue
            else {
                continue
            }

            guard let fileNames = try? fileManager.contentsOfDirectory(atPath: steamAppsURL.path)
            else {
                continue
            }

            let manifestNames = fileNames
                .filter { name in
                    let lowered = name.lowercased()
                    return lowered.hasPrefix("appmanifest_") && lowered.hasSuffix(".acf")
                }
                .sorted()

            for manifestName in manifestNames {
                let manifestURL = steamAppsURL.appendingPathComponent(manifestName)
                guard let data = try? Data(contentsOf: manifestURL),
                      let text = String(data: data, encoding: .utf8),
                      let manifest = try? parseAppManifest(
                          acfText: text,
                          libraryRootPath: library.path
                      )
                else {
                    continue
                }

                guard SteamAppFilter.shouldInclude(manifest) else { continue }
                guard discoveredByAppID[manifest.appID] == nil else { continue }

                let artwork = SteamArtworkLocator.resolveArtwork(
                    appID: manifest.appID,
                    steamRootURL: normalizedSteamRoot,
                    cacheDirectoryURL: artworkCacheDirectory,
                    fileManager: fileManager
                )

                let trimmedTitle = manifest.name.trimmingCharacters(in: .whitespacesAndNewlines)
                let trimmedInstallDir = manifest.installDir.trimmingCharacters(
                    in: .whitespacesAndNewlines
                )

                let item = GameCatalogItem(
                    id: "steam:\(manifest.appID)",
                    ecosystem: .steam,
                    title: trimmedTitle,
                    steamAppID: manifest.appID,
                    installDirectoryName: trimmedInstallDir,
                    libraryRootPath: manifest.libraryRootPath,
                    lastPlayed: mergedLastPlayed[manifest.appID],
                    sizeOnDiskBytes: manifest.sizeOnDiskBytes,
                    artwork: artwork,
                    launchTarget: .steamApp(appID: manifest.appID)
                )
                discoveredByAppID[manifest.appID] = item
            }
        }

        return discoveredByAppID.values.sorted { lhs, rhs in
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

    private static func resolveLibraryFolders(
        steamRootURL: URL,
        fileManager: FileManager
    ) -> [SteamLibraryFolder] {
        let libraryFoldersURL = steamRootURL
            .appendingPathComponent("steamapps", isDirectory: true)
            .appendingPathComponent("libraryfolders.vdf", isDirectory: false)

        if let data = try? Data(contentsOf: libraryFoldersURL),
           let text = String(data: data, encoding: .utf8),
           let parsed = try? parseLibraryFolders(
               vdfText: text,
               defaultSteamRoot: steamRootURL.path
           ),
           !parsed.isEmpty {
            return parsed
        }

        return [
            SteamLibraryFolder(
                path: normalizeLibraryPath(steamRootURL.path),
                label: nil,
                mounted: true
            )
        ]
    }

    private static func loadLocalConfigLastPlayed(
        steamRootURL: URL,
        fileManager: FileManager
    ) -> [Int: Date] {
        let userDataURL = steamRootURL.appendingPathComponent("userdata", isDirectory: true)
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: userDataURL.path, isDirectory: &isDirectory),
              isDirectory.boolValue,
              let userEntries = try? fileManager.contentsOfDirectory(atPath: userDataURL.path)
        else {
            return [:]
        }

        var merged: [Int: Date] = [:]

        for entry in userEntries.sorted() {
            guard !entry.isEmpty, entry.allSatisfy(\.isNumber) else { continue }
            let localConfigURL = userDataURL
                .appendingPathComponent(entry, isDirectory: true)
                .appendingPathComponent("config", isDirectory: true)
                .appendingPathComponent("localconfig.vdf", isDirectory: false)

            guard let data = try? Data(contentsOf: localConfigURL),
                  let text = String(data: data, encoding: .utf8),
                  let parsed = try? parseLocalConfigLastPlayed(vdfText: text)
            else {
                continue
            }

            for (appID, date) in parsed {
                if let existing = merged[appID] {
                    if date > existing {
                        merged[appID] = date
                    }
                } else {
                    merged[appID] = date
                }
            }
        }

        return merged
    }

    private static func normalizeLibraryPath(_ rawPath: String) -> String {
        let trimmed = rawPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        let unixSlashes = trimmed.replacingOccurrences(of: "\\", with: "/")
        return URL(fileURLWithPath: unixSlashes).standardizedFileURL.path
    }

    private static func parseOptionalBool(_ raw: String?) -> Bool? {
        guard let raw else { return nil }
        switch raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "1", "true":
            return true
        case "0", "false":
            return false
        default:
            return nil
        }
    }
}
