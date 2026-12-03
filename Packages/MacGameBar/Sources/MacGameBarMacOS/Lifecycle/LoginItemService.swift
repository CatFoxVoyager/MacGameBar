import Foundation
import OSLog
import ServiceManagement
import MacGameBarCore

public struct LoginItemService: LoginItemManaging, Sendable {
    private let logger = Logger(
        subsystem: "com.macgamebar.MacGameBar",
        category: "LoginItemService"
    )

    public init() {}

    public func currentStatus() -> LoginItemStatus {
        switch SMAppService.mainApp.status {
        case .notRegistered:
            return .notRegistered
        case .enabled:
            return .enabled
        case .requiresApproval:
            return .requiresApproval
        case .notFound:
            return .notFound
        @unknown default:
            return .notFound
        }
    }

    public func setEnabled(_ enabled: Bool) throws {
        if enabled {
            try SMAppService.mainApp.register()
            logger.info("Registered SMAppService.mainApp login item")
        } else {
            try SMAppService.mainApp.unregister()
            logger.info("Unregistered SMAppService.mainApp login item")
        }
    }

    public func openLoginItemsSettings() {
        SMAppService.openSystemSettingsLoginItems()
        logger.info("Opened macOS System Settings -> Login Items")
    }

    public static func isInstalledInApplications(
        bundlePath: String = Bundle.main.bundlePath,
        homeDirectory: String = NSHomeDirectory()
    ) -> Bool {
        ApplicationInstallLocation.isInstalledInApplications(
            bundlePath: bundlePath,
            homeDirectory: homeDirectory
        )
    }
}
