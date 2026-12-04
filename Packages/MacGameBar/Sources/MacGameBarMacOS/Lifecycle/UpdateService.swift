import AppKit
import Foundation
import OSLog
import MacGameBarCore
#if canImport(Sparkle)
import Sparkle
#endif

public final class UpdateService: UpdateChecking, @unchecked Sendable {
    public static let releasesURL = URL(string: "https://github.com/CatFoxVoyager/MacGameBar/releases")

    private let logger = Logger(
        subsystem: "com.macgamebar.MacGameBar",
        category: "UpdateService"
    )

    #if canImport(Sparkle)
    @MainActor
    private var updaterController: SPUStandardUpdaterController?
    #endif

    public init() {
        #if canImport(Sparkle)
        Task { @MainActor [self] in
            _ = self.ensureUpdaterController()
        }
        #endif
    }

    public var capability: UpdateCheckCapability {
        #if canImport(Sparkle)
        return .sparkle
        #else
        return .gitHubReleasesFallback
        #endif
    }

    public func checkForUpdates() {
        #if canImport(Sparkle)
        Task { @MainActor [self] in
            let controller = self.ensureUpdaterController()
            self.logger.info("Starting Sparkle update check")
            controller.checkForUpdates(nil)
        }
        #else
        Task { @MainActor [self] in
            guard let url = Self.releasesURL else {
                self.logger.error("GitHub Releases fallback URL is unavailable")
                return
            }

            if NSWorkspace.shared.open(url) {
                self.logger.info("Opened GitHub Releases page for manual update check")
            } else {
                self.logger.error("Failed to open GitHub Releases page for manual update check")
            }
        }
        #endif
    }

    #if canImport(Sparkle)
    @MainActor
    private func ensureUpdaterController() -> SPUStandardUpdaterController {
        if let existing = updaterController {
            return existing
        }
        let created = SPUStandardUpdaterController(
            startingUpdater: true,
            updaterDelegate: nil,
            userDriverDelegate: nil
        )
        updaterController = created
        return created
    }
    #endif
}
