import AppKit
import Foundation
import ImageIO
import OSLog
import MacGameBarCore

public final class ArtworkCacheService: @unchecked Sendable {
    public static let allowedRemoteHosts: Set<String> = [
        "shared.fastly.steamstatic.com"
    ]
    public static let maxDownloadBytes: Int = 5 * 1024 * 1024

    public static var defaultCacheDirectoryURL: URL {
        let cachesRoot = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Caches", isDirectory: true)
        return cachesRoot
            .appendingPathComponent("com.macgamebar.MacGameBar", isDirectory: true)
            .appendingPathComponent("artwork", isDirectory: true)
    }

    private let logger = Logger(
        subsystem: "com.macgamebar.MacGameBar",
        category: "ArtworkCacheService"
    )
    private let cacheDirectoryURL: URL
    private let maxPixelDimension: Int
    private let urlSession: URLSession
    private let cacheLock = NSLock()
    private let memoryCache = NSCache<NSString, NSImage>()
    private var inFlightTasks: [String: Task<CGImage?, Never>] = [:]

    public init(
        cacheDirectoryURL: URL = ArtworkCacheService.defaultCacheDirectoryURL,
        maxPixelDimension: Int = 600,
        countLimit: Int = 100,
        totalCostLimit: Int = 50 * 1024 * 1024,
        urlSession: URLSession? = nil
    ) {
        self.cacheDirectoryURL = cacheDirectoryURL
        self.maxPixelDimension = max(64, maxPixelDimension)
        self.memoryCache.countLimit = max(1, countLimit)
        self.memoryCache.totalCostLimit = max(1024 * 1024, totalCostLimit)

        if let urlSession {
            self.urlSession = urlSession
        } else {
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForRequest = 10
            configuration.timeoutIntervalForResource = 15
            configuration.httpMaximumConnectionsPerHost = 4
            configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
            self.urlSession = URLSession(configuration: configuration)
        }
    }

    public func cachedImage(for cacheKey: String) -> NSImage? {
        cacheLock.lock()
        defer { cacheLock.unlock() }
        return memoryCache.object(forKey: cacheKey as NSString)
    }

    public func clearMemoryCache() {
        cacheLock.lock()
        memoryCache.removeAllObjects()
        cacheLock.unlock()
    }

    @MainActor
    public func loadImage(for reference: GameArtworkReference) async -> NSImage? {
        if let cached = cachedImage(for: reference.cacheKey) {
            return cached
        }

        let task = coalesceLoadTask(for: reference)
        guard let cgImage = await task.value else {
            return nil
        }

        let image = NSImage(
            cgImage: cgImage,
            size: NSSize(width: cgImage.width, height: cgImage.height)
        )
        let byteCost = max(1, cgImage.width * cgImage.height * 4)
        storeInMemoryCache(image, forKey: reference.cacheKey, cost: byteCost)

        return image
    }

    private func storeInMemoryCache(_ image: NSImage, forKey cacheKey: String, cost: Int) {
        cacheLock.lock()
        memoryCache.setObject(image, forKey: cacheKey as NSString, cost: cost)
        cacheLock.unlock()
    }

    private func coalesceLoadTask(for reference: GameArtworkReference) -> Task<CGImage?, Never> {
        let key = reference.cacheKey

        cacheLock.lock()
        if let existing = inFlightTasks[key] {
            cacheLock.unlock()
            return existing
        }

        let cacheDir = cacheDirectoryURL
        let maxPixels = maxPixelDimension
        let session = urlSession
        let log = logger

        let task = Task.detached(priority: .utility) { [weak self] () -> CGImage? in
            defer {
                self?.removeInFlightTask(forKey: key)
            }

            if let localURL = reference.localFileURL,
               let decoded = Self.decodeThumbnail(fromFileURL: localURL, maxPixelDimension: maxPixels) {
                return decoded
            }

            let diskCacheURL = Self.diskCacheFileURL(forCacheKey: key, in: cacheDir)
            if diskCacheURL != reference.localFileURL,
               FileManager.default.fileExists(atPath: diskCacheURL.path),
               let decoded = Self.decodeThumbnail(fromFileURL: diskCacheURL, maxPixelDimension: maxPixels) {
                return decoded
            }

            return await Self.fetchAndCacheRemoteArtwork(
                urls: reference.remoteFallbackURLs,
                diskCacheURL: diskCacheURL,
                cacheDirectoryURL: cacheDir,
                maxPixelDimension: maxPixels,
                urlSession: session,
                logger: log
            )
        }

        inFlightTasks[key] = task
        cacheLock.unlock()
        return task
    }

    private func removeInFlightTask(forKey key: String) {
        cacheLock.lock()
        inFlightTasks.removeValue(forKey: key)
        cacheLock.unlock()
    }

    private static func fetchAndCacheRemoteArtwork(
        urls: [URL],
        diskCacheURL: URL,
        cacheDirectoryURL: URL,
        maxPixelDimension: Int,
        urlSession: URLSession,
        logger: Logger
    ) async -> CGImage? {
        for url in urls {
            guard isAllowedRemoteURL(url) else {
                logger.debug("Rejected non-allowlisted artwork URL: \(url.absoluteString, privacy: .public)")
                continue
            }

            do {
                let (data, response) = try await urlSession.data(from: url)
                guard let httpResponse = response as? HTTPURLResponse,
                      httpResponse.statusCode == 200
                else {
                    continue
                }

                guard !data.isEmpty, data.count <= maxDownloadBytes else {
                    logger.debug("Rejected artwork payload outside size bounds (\(data.count, privacy: .public) bytes)")
                    continue
                }

                guard let cgImage = decodeThumbnail(fromData: data, maxPixelDimension: maxPixelDimension) else {
                    logger.debug("Rejected invalid artwork payload from \(url.absoluteString, privacy: .public)")
                    continue
                }

                do {
                    try FileManager.default.createDirectory(
                        at: cacheDirectoryURL,
                        withIntermediateDirectories: true
                    )
                    try data.write(to: diskCacheURL, options: [.atomic])
                } catch {
                    logger.debug("Failed to persist artwork cache file: \(error.localizedDescription, privacy: .public)")
                }

                return cgImage
            } catch {
                logger.debug("Artwork download failed for \(url.lastPathComponent, privacy: .public): \(error.localizedDescription, privacy: .public)")
            }
        }

        return nil
    }

    private static func isAllowedRemoteURL(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased(),
              allowedRemoteHosts.contains(host)
        else {
            return false
        }
        return true
    }

    private static func diskCacheFileURL(forCacheKey cacheKey: String, in cacheDirectoryURL: URL) -> URL {
        if cacheKey.hasPrefix("steam-") {
            let suffix = String(cacheKey.dropFirst("steam-".count))
            if let appID = Int(suffix), appID > 0 {
                return SteamArtworkLocator.cacheFileURL(for: appID, in: cacheDirectoryURL)
            }
        }

        let sanitized = cacheKey
            .unicodeScalars
            .map { scalar -> Character in
                if CharacterSet.alphanumerics.contains(scalar) || scalar == "-" || scalar == "_" {
                    return Character(scalar)
                }
                return "_"
            }
        let stem = sanitized.isEmpty ? "artwork" : String(sanitized)
        return cacheDirectoryURL.appendingPathComponent("\(stem).jpg", isDirectory: false)
    }

    private static func decodeThumbnail(fromFileURL url: URL, maxPixelDimension: Int) -> CGImage? {
        let sourceOptions: [CFString: Any] = [
            kCGImageSourceShouldCache: false
        ]
        guard let imageSource = CGImageSourceCreateWithURL(url as CFURL, sourceOptions as CFDictionary) else {
            return nil
        }
        return createThumbnail(from: imageSource, maxPixelDimension: maxPixelDimension)
    }

    private static func decodeThumbnail(fromData data: Data, maxPixelDimension: Int) -> CGImage? {
        let sourceOptions: [CFString: Any] = [
            kCGImageSourceShouldCache: false
        ]
        guard let imageSource = CGImageSourceCreateWithData(data as CFData, sourceOptions as CFDictionary) else {
            return nil
        }
        return createThumbnail(from: imageSource, maxPixelDimension: maxPixelDimension)
    }

    private static func createThumbnail(from imageSource: CGImageSource, maxPixelDimension: Int) -> CGImage? {
        let thumbnailOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelDimension,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true
        ]
        return CGImageSourceCreateThumbnailAtIndex(imageSource, 0, thumbnailOptions as CFDictionary)
    }
}
