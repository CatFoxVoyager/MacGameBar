import Foundation

public enum InstallLocationPolicy: Sendable {
    public static func evaluate(
        bundlePath: String,
        homeDirectory: String
    ) -> InstallLocationStatus {
        let normalizedBundlePath = normalizePath(bundlePath)
        let normalizedHomeDirectory = normalizePath(homeDirectory)

        if normalizedBundlePath.hasPrefix("/Applications/")
            || normalizedBundlePath.hasPrefix("/private/Applications/") {
            return .installedInApplications
        }

        if !normalizedHomeDirectory.isEmpty {
            let userApplicationsPrefix = normalizedHomeDirectory == "/"
                ? "/Applications/"
                : normalizedHomeDirectory + "/Applications/"
            let privateUserApplicationsPrefix = "/private" + userApplicationsPrefix

            if normalizedBundlePath.hasPrefix(userApplicationsPrefix)
                || normalizedBundlePath.hasPrefix(privateUserApplicationsPrefix) {
                return .installedInUserApplications
            }
        }

        return .runningOutsideApplications(currentPath: normalizedBundlePath)
    }

    public static func classifyOutsidePath(
        _ path: String,
        homeDirectory: String? = nil
    ) -> InstallLocationCategory {
        let normalizedPath = normalizePath(path)

        if normalizedPath.hasPrefix("/Volumes/") || normalizedPath.hasPrefix("/private/Volumes/") {
            return .diskImageVolume
        }

        let pathComponents = normalizedPath
            .split(separator: "/")
            .map(String.init)

        if pathComponents.contains(".build")
            || pathComponents.contains("dist")
            || pathComponents.contains("DerivedData") {
            return .developmentBuild
        }

        if let homeDirectory {
            let normalizedHome = normalizePath(homeDirectory)
            if !normalizedHome.isEmpty {
                let homeDownloadsPrefix = normalizedHome == "/"
                    ? "/Downloads/"
                    : normalizedHome + "/Downloads/"
                if normalizedPath.hasPrefix(homeDownloadsPrefix) {
                    return .downloadsFolder
                }
            }
        }

        if pathComponents.contains("Downloads") {
            return .downloadsFolder
        }

        return .otherLocation
    }

    public static func guidanceMessage(
        for status: InstallLocationStatus,
        homeDirectory: String? = nil
    ) -> String {
        switch status {
        case .installedInApplications:
            return "MacGameBar is installed in /Applications and ready for stable macOS permissions."
        case .installedInUserApplications:
            return "MacGameBar is installed in ~/Applications and ready for stable macOS permissions."
        case .runningOutsideApplications(let currentPath):
            switch classifyOutsidePath(currentPath, homeDirectory: homeDirectory) {
            case .diskImageVolume:
                return "MacGameBar is running from a mounted disk image (DMG). Drag MacGameBar.app into /Applications, eject the disk image, and relaunch it from /Applications."
            case .downloadsFolder:
                return "MacGameBar is running from your Downloads folder. Move MacGameBar.app to /Applications and relaunch it so macOS keeps your permissions across restarts."
            case .developmentBuild:
                return "MacGameBar is running from a local build directory. Copy MacGameBar.app to /Applications for everyday use and stable macOS permissions."
            case .otherLocation, .systemApplications, .userApplications:
                return "MacGameBar is running outside /Applications. Move MacGameBar.app into /Applications (or ~/Applications) and relaunch it for reliable permissions and updates."
            }
        }
    }

    private static func normalizePath(_ rawPath: String) -> String {
        let trimmed = rawPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return ""
        }

        var standardized = URL(fileURLWithPath: trimmed).standardizedFileURL.path
        while standardized.count > 1 && standardized.hasSuffix("/") {
            standardized.removeLast()
        }
        return standardized
    }
}

public enum OnboardingReadinessPolicy: Sendable {
    public static func evaluate(_ snapshot: OnboardingSnapshot) -> OnboardingReadinessSummary {
        let isInstallLocationReady = snapshot.installLocation.isInstalledInApplications
        let isInputMonitoringReady = snapshot.inputMonitoring == .granted
        let isAccessibilityReady = snapshot.accessibility == .granted
        let areConflictsAcknowledged = snapshot.macOSConflictAcknowledged
            && snapshot.steamConflictAcknowledged
        let isLaunchAtLoginEnabled = snapshot.loginItemStatus == .enabled

        let isFullyConfigured = isInstallLocationReady
            && isInputMonitoringReady
            && isAccessibilityReady
            && areConflictsAcknowledged
            && isLaunchAtLoginEnabled

        var warnings: [String] = []

        if !isInstallLocationReady {
            warnings.append(
                "Recommended: Move MacGameBar.app into /Applications so macOS preserves permissions across updates."
            )
        }

        if !isInputMonitoringReady {
            warnings.append(
                "Required: Grant Input Monitoring permission in System Settings for background Xbox Guide button detection."
            )
        }

        if !isAccessibilityReady {
            warnings.append(
                "Optional: Grant Accessibility permission for more reliable game window focus and quit escalation."
            )
        }

        if !snapshot.macOSConflictAcknowledged {
            warnings.append(
                "Recommended: Disable the macOS Game Controllers Home/Guide shortcut to avoid launching the Games app."
            )
        }

        if !snapshot.steamConflictAcknowledged {
            warnings.append(
                "Recommended: Disable Steam's Guide Button Chord if it conflicts with MacGameBar."
            )
        }

        if snapshot.loginItemStatus == .requiresApproval {
            warnings.append(
                "Action Needed: Approve MacGameBar in System Settings > General > Login Items."
            )
        } else if !isLaunchAtLoginEnabled {
            warnings.append(
                "Optional: Enable Launch at Login so MacGameBar starts automatically when your Mac boots."
            )
        }

        return OnboardingReadinessSummary(
            isInstallLocationReady: isInstallLocationReady,
            isInputMonitoringReady: isInputMonitoringReady,
            isAccessibilityReady: isAccessibilityReady,
            areConflictsAcknowledged: areConflictsAcknowledged,
            isLaunchAtLoginEnabled: isLaunchAtLoginEnabled,
            isFullyConfigured: isFullyConfigured,
            hasPendingWarnings: !warnings.isEmpty,
            canComplete: true,
            pendingWarningMessages: warnings
        )
    }
}

public struct OnboardingStateMachine: Equatable, Sendable {
    public private(set) var currentStep: OnboardingStep
    public private(set) var snapshot: OnboardingSnapshot

    public init(
        currentStep: OnboardingStep = .installLocation,
        snapshot: OnboardingSnapshot
    ) {
        self.currentStep = currentStep
        self.snapshot = snapshot
    }

    public var isFirstStep: Bool {
        currentStep == .installLocation
    }

    public var isLastStep: Bool {
        currentStep == .launchAtLogin
    }

    public var readiness: OnboardingReadinessSummary {
        snapshot.readiness
    }

    public var shouldAutoPresentOnLaunch: Bool {
        !snapshot.hasCompletedOnboarding
    }

    public mutating func goToNextStep() {
        if let next = currentStep.next {
            currentStep = next
        }
    }

    public mutating func goToPreviousStep() {
        if let previous = currentStep.previous {
            currentStep = previous
        }
    }

    public mutating func selectStep(_ step: OnboardingStep) {
        currentStep = step
    }

    public mutating func updateSnapshot(_ snapshot: OnboardingSnapshot) {
        self.snapshot = snapshot
    }

    public mutating func setMacOSConflictAcknowledged(_ acknowledged: Bool) {
        snapshot.macOSConflictAcknowledged = acknowledged
    }

    public mutating func setSteamConflictAcknowledged(_ acknowledged: Bool) {
        snapshot.steamConflictAcknowledged = acknowledged
    }

    public mutating func completeOnboarding() {
        snapshot.hasCompletedOnboarding = true
    }

    public mutating func resetForRerun() {
        currentStep = .installLocation
    }
}
