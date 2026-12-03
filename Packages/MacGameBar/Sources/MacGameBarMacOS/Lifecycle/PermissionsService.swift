import AppKit
import ApplicationServices
import Foundation
import IOKit.hidsystem
import OSLog
import MacGameBarCore

public struct PermissionsService: PermissionsChecking, Sendable {
    private static let inputMonitoringPrimaryURL = URL(
        string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_ListenEvent"
    )
    private static let inputMonitoringFallbackURL = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"
    )
    private static let accessibilityPrimaryURL = URL(
        string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Accessibility"
    )
    private static let accessibilityFallbackURL = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
    )
    private static let gameControllerSettingsURL = URL(
        string: "x-apple.systempreferences:com.apple.Game-Controller-Settings.extension"
    )

    private let logger = Logger(
        subsystem: "com.macgamebar.MacGameBar",
        category: "PermissionsService"
    )

    public init() {}

    public func inputMonitoringStatus() -> InputMonitoringStatus {
        let access = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent)
        switch access {
        case kIOHIDAccessTypeGranted:
            return .granted
        case kIOHIDAccessTypeDenied:
            return .denied
        case kIOHIDAccessTypeUnknown:
            return .unknown
        default:
            return .unknown
        }
    }

    public func requestInputMonitoringAccess() -> Bool {
        let granted = IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
        logger.notice("Requested Input Monitoring TCC access (granted=\(granted, privacy: .public))")
        return granted
    }

    public func openInputMonitoringSettings() {
        if let primary = Self.inputMonitoringPrimaryURL,
           NSWorkspace.shared.open(primary) {
            logger.info("Opened Input Monitoring settings (primary URL)")
            return
        }

        if let fallback = Self.inputMonitoringFallbackURL,
           NSWorkspace.shared.open(fallback) {
            logger.info("Opened Input Monitoring settings (fallback URL)")
            return
        }

        logger.error("Failed to open Input Monitoring System Settings pane")
    }

    public func openGameControllerSettings() {
        if let url = Self.gameControllerSettingsURL,
           NSWorkspace.shared.open(url) {
            logger.info("Opened Game Controllers settings")
            return
        }

        logger.error("Failed to open Game Controllers System Settings pane")
    }

    public func accessibilityStatus() -> AccessibilityStatus {
        AXIsProcessTrusted() ? .granted : .notGranted
    }

    public func requestAccessibilityAccess() -> Bool {
        let options = [("AXTrustedCheckOptionPrompt" as CFString): true] as CFDictionary
        let granted = AXIsProcessTrustedWithOptions(options)
        logger.notice("Requested Accessibility TCC access (granted=\(granted, privacy: .public))")
        return granted
    }

    public func openAccessibilitySettings() {
        if let primary = Self.accessibilityPrimaryURL,
           NSWorkspace.shared.open(primary) {
            logger.info("Opened Accessibility settings (primary URL)")
            return
        }

        if let fallback = Self.accessibilityFallbackURL,
           NSWorkspace.shared.open(fallback) {
            logger.info("Opened Accessibility settings (fallback URL)")
            return
        }

        logger.error("Failed to open Accessibility System Settings pane")
    }

    public func openApplicationsFolder() {
        let applicationsURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        if NSWorkspace.shared.open(applicationsURL) {
            logger.info("Opened /Applications folder")
        } else {
            logger.error("Failed to open /Applications folder")
        }
    }
}
