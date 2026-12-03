import Foundation

public enum OnboardingStep: Int, CaseIterable, Identifiable, Equatable, Hashable, Sendable, Codable {
    case installLocation = 0
    case permissions = 1
    case conflicts = 2
    case launchAtLogin = 3

    public var id: Int { rawValue }

    public var stepNumber: Int { rawValue + 1 }

    public var title: String {
        switch self {
        case .installLocation:
            return "Install Location"
        case .permissions:
            return "macOS Permissions"
        case .conflicts:
            return "Guide Button Conflicts"
        case .launchAtLogin:
            return "Launch at Login"
        }
    }

    public var shortTitle: String {
        switch self {
        case .installLocation:
            return "Install"
        case .permissions:
            return "Permissions"
        case .conflicts:
            return "Conflicts"
        case .launchAtLogin:
            return "Login"
        }
    }

    public var symbolName: String {
        switch self {
        case .installLocation:
            return "folder.fill"
        case .permissions:
            return "hand.raised.fill"
        case .conflicts:
            return "gamecontroller.fill"
        case .launchAtLogin:
            return "power.circle.fill"
        }
    }

    public var previous: OnboardingStep? {
        OnboardingStep(rawValue: rawValue - 1)
    }

    public var next: OnboardingStep? {
        OnboardingStep(rawValue: rawValue + 1)
    }
}

public enum InstallLocationCategory: String, Equatable, Hashable, Sendable, Codable {
    case systemApplications
    case userApplications
    case diskImageVolume
    case downloadsFolder
    case developmentBuild
    case otherLocation
}

public enum InstallLocationStatus: Equatable, Hashable, Sendable {
    case installedInApplications
    case installedInUserApplications
    case runningOutsideApplications(currentPath: String)

    public var isInstalledInApplications: Bool {
        switch self {
        case .installedInApplications, .installedInUserApplications:
            return true
        case .runningOutsideApplications:
            return false
        }
    }

    public var currentPathDescription: String {
        switch self {
        case .installedInApplications:
            return "/Applications"
        case .installedInUserApplications:
            return "~/Applications"
        case .runningOutsideApplications(let currentPath):
            return currentPath
        }
    }

    public var category: InstallLocationCategory {
        switch self {
        case .installedInApplications:
            return .systemApplications
        case .installedInUserApplications:
            return .userApplications
        case .runningOutsideApplications(let currentPath):
            return InstallLocationPolicy.classifyOutsidePath(currentPath)
        }
    }

    public var guidanceMessage: String {
        InstallLocationPolicy.guidanceMessage(for: self)
    }
}

public enum AccessibilityStatus: String, Equatable, Hashable, Sendable, Codable {
    case granted
    case notGranted
}

public enum UpdateCheckCapability: String, Equatable, Hashable, Sendable, Codable {
    case sparkle
    case gitHubReleasesFallback

    public var displayLabel: String {
        switch self {
        case .sparkle:
            return "Sparkle Auto-Updater"
        case .gitHubReleasesFallback:
            return "GitHub Releases"
        }
    }
}

public struct OnboardingReadinessSummary: Equatable, Sendable {
    public let isInstallLocationReady: Bool
    public let isInputMonitoringReady: Bool
    public let isAccessibilityReady: Bool
    public let areConflictsAcknowledged: Bool
    public let isLaunchAtLoginEnabled: Bool
    public let isFullyConfigured: Bool
    public let hasPendingWarnings: Bool
    public let canComplete: Bool
    public let pendingWarningMessages: [String]

    public init(
        isInstallLocationReady: Bool,
        isInputMonitoringReady: Bool,
        isAccessibilityReady: Bool,
        areConflictsAcknowledged: Bool,
        isLaunchAtLoginEnabled: Bool,
        isFullyConfigured: Bool,
        hasPendingWarnings: Bool,
        canComplete: Bool,
        pendingWarningMessages: [String]
    ) {
        self.isInstallLocationReady = isInstallLocationReady
        self.isInputMonitoringReady = isInputMonitoringReady
        self.isAccessibilityReady = isAccessibilityReady
        self.areConflictsAcknowledged = areConflictsAcknowledged
        self.isLaunchAtLoginEnabled = isLaunchAtLoginEnabled
        self.isFullyConfigured = isFullyConfigured
        self.hasPendingWarnings = hasPendingWarnings
        self.canComplete = canComplete
        self.pendingWarningMessages = pendingWarningMessages
    }
}

public struct OnboardingSnapshot: Equatable, Sendable {
    public var installLocation: InstallLocationStatus
    public var inputMonitoring: InputMonitoringStatus
    public var accessibility: AccessibilityStatus
    public var macOSConflictAcknowledged: Bool
    public var steamConflictAcknowledged: Bool
    public var loginItemStatus: LoginItemStatus
    public var connectedControllerCount: Int
    public var hasCompletedOnboarding: Bool

    public init(
        installLocation: InstallLocationStatus,
        inputMonitoring: InputMonitoringStatus,
        accessibility: AccessibilityStatus,
        macOSConflictAcknowledged: Bool,
        steamConflictAcknowledged: Bool,
        loginItemStatus: LoginItemStatus,
        connectedControllerCount: Int,
        hasCompletedOnboarding: Bool
    ) {
        self.installLocation = installLocation
        self.inputMonitoring = inputMonitoring
        self.accessibility = accessibility
        self.macOSConflictAcknowledged = macOSConflictAcknowledged
        self.steamConflictAcknowledged = steamConflictAcknowledged
        self.loginItemStatus = loginItemStatus
        self.connectedControllerCount = max(0, connectedControllerCount)
        self.hasCompletedOnboarding = hasCompletedOnboarding
    }

    public var readiness: OnboardingReadinessSummary {
        OnboardingReadinessPolicy.evaluate(self)
    }
}
