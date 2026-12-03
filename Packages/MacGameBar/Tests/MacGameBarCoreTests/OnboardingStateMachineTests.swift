import Foundation
import Testing
import MacGameBarCore

private struct MinimalPermissionsStub: PermissionsChecking {
    func inputMonitoringStatus() -> InputMonitoringStatus { .unknown }
    func requestInputMonitoringAccess() -> Bool { false }
    func openInputMonitoringSettings() {}
    func openGameControllerSettings() {}
}

@Suite("Onboarding State Machine & Policy Tests")
struct OnboardingStateMachineTests {
    private let home = "/Users/alex"

    @Test("InstallLocationPolicy accepts /Applications, trailing slashes, nested subfolders, symlink prefix, and ~/Applications")
    func installLocationAcceptsValidApplicationsPaths() {
        let systemApp = InstallLocationPolicy.evaluate(
            bundlePath: "/Applications/MacGameBar.app",
            homeDirectory: home
        )
        #expect(systemApp == .installedInApplications)
        #expect(systemApp.isInstalledInApplications)
        #expect(systemApp.category == .systemApplications)
        #expect(systemApp.currentPathDescription == "/Applications")
        #expect(!systemApp.guidanceMessage.isEmpty)

        let trailingSlash = InstallLocationPolicy.evaluate(
            bundlePath: "/Applications/MacGameBar.app/",
            homeDirectory: home + "/"
        )
        #expect(trailingSlash == .installedInApplications)

        let nestedSubfolder = InstallLocationPolicy.evaluate(
            bundlePath: "/Applications/Utilities/MacGameBar.app",
            homeDirectory: home
        )
        #expect(nestedSubfolder == .installedInApplications)

        let symlinkResolved = InstallLocationPolicy.evaluate(
            bundlePath: "/private/Applications/MacGameBar.app",
            homeDirectory: home
        )
        #expect(symlinkResolved == .installedInApplications)

        let userApplications = InstallLocationPolicy.evaluate(
            bundlePath: "/Users/alex/Applications/MacGameBar.app",
            homeDirectory: home
        )
        #expect(userApplications == .installedInUserApplications)
        #expect(userApplications.isInstalledInApplications)
        #expect(userApplications.category == .userApplications)
        #expect(userApplications.currentPathDescription == "~/Applications")
        #expect(!userApplications.guidanceMessage.isEmpty)

        #expect(
            ApplicationInstallLocation.isInstalledInApplications(
                bundlePath: "/Applications/MacGameBar.app/",
                homeDirectory: home
            )
        )
        #expect(
            ApplicationInstallLocation.isInstalledInApplications(
                bundlePath: "/Users/alex/Applications/MacGameBar.app",
                homeDirectory: home
            )
        )
    }

    @Test("InstallLocationPolicy flags DMG volumes, Downloads, dist, .build, and other paths with guidance")
    func installLocationFlagsOutsidePathsWithCategories() {
        let dmg = InstallLocationPolicy.evaluate(
            bundlePath: "/Volumes/MacGameBar/MacGameBar.app",
            homeDirectory: home
        )
        #expect(dmg == .runningOutsideApplications(currentPath: "/Volumes/MacGameBar/MacGameBar.app"))
        #expect(!dmg.isInstalledInApplications)
        #expect(dmg.category == .diskImageVolume)
        #expect(dmg.guidanceMessage.contains("DMG"))

        let downloads = InstallLocationPolicy.evaluate(
            bundlePath: "/Users/alex/Downloads/MacGameBar.app",
            homeDirectory: home
        )
        #expect(downloads == .runningOutsideApplications(currentPath: "/Users/alex/Downloads/MacGameBar.app"))
        #expect(!downloads.isInstalledInApplications)
        #expect(downloads.category == .downloadsFolder)
        #expect(downloads.guidanceMessage.contains("Downloads"))

        let distBuild = InstallLocationPolicy.evaluate(
            bundlePath: "/Users/alex/Developer/MacGameBar/dist/MacGameBar.app",
            homeDirectory: home
        )
        #expect(distBuild == .runningOutsideApplications(currentPath: "/Users/alex/Developer/MacGameBar/dist/MacGameBar.app"))
        #expect(!distBuild.isInstalledInApplications)
        #expect(distBuild.category == .developmentBuild)
        #expect(distBuild.guidanceMessage.contains("/Applications"))

        let swiftPMBuild = InstallLocationPolicy.evaluate(
            bundlePath: ".build/release/MacGameBar",
            homeDirectory: home
        )
        #expect(!swiftPMBuild.isInstalledInApplications)
        #expect(swiftPMBuild.category == .developmentBuild)
        #expect(!swiftPMBuild.guidanceMessage.isEmpty)

        let other = InstallLocationPolicy.evaluate(
            bundlePath: "/opt/local/MacGameBar.app",
            homeDirectory: home
        )
        #expect(other == .runningOutsideApplications(currentPath: "/opt/local/MacGameBar.app"))
        #expect(other.category == .otherLocation)
        #expect(!other.guidanceMessage.isEmpty)
    }

    @Test("InstallLocationPolicy rejects prefix spoofing and parent-directory traversal")
    func installLocationRejectsPrefixSpoofingAndTraversal() {
        let evilSystemPrefix = InstallLocationPolicy.evaluate(
            bundlePath: "/Applications-evil/MacGameBar.app",
            homeDirectory: home
        )
        #expect(!evilSystemPrefix.isInstalledInApplications)
        #expect(evilSystemPrefix == .runningOutsideApplications(currentPath: "/Applications-evil/MacGameBar.app"))

        let systemTraversal = InstallLocationPolicy.evaluate(
            bundlePath: "/Applications/../Downloads/MacGameBar.app",
            homeDirectory: home
        )
        #expect(!systemTraversal.isInstalledInApplications)
        #expect(systemTraversal == .runningOutsideApplications(currentPath: "/Downloads/MacGameBar.app"))
        #expect(systemTraversal.category == .downloadsFolder)

        let evilUserPrefix = InstallLocationPolicy.evaluate(
            bundlePath: "/Users/alex/Applications-copy/MacGameBar.app",
            homeDirectory: home
        )
        #expect(!evilUserPrefix.isInstalledInApplications)
        #expect(evilUserPrefix == .runningOutsideApplications(currentPath: "/Users/alex/Applications-copy/MacGameBar.app"))

        let userTraversal = InstallLocationPolicy.evaluate(
            bundlePath: "/Users/alex/Applications/../Downloads/MacGameBar.app",
            homeDirectory: home
        )
        #expect(!userTraversal.isInstalledInApplications)
        #expect(userTraversal == .runningOutsideApplications(currentPath: "/Users/alex/Downloads/MacGameBar.app"))

        let bareDirectory = InstallLocationPolicy.evaluate(
            bundlePath: "/Applications",
            homeDirectory: home
        )
        #expect(!bareDirectory.isInstalledInApplications)
        #expect(
            !ApplicationInstallLocation.isInstalledInApplications(
                bundlePath: "/Applications/../Downloads/MacGameBar.app",
                homeDirectory: home
            )
        )
    }

    @Test("OnboardingReadinessPolicy distinguishes required Input Monitoring from optional Accessibility and Launch at Login")
    func readinessPolicyDistinguishesRequiredAndOptionalItems() {
        let skippedOptionalSnapshot = OnboardingSnapshot(
            installLocation: .installedInApplications,
            inputMonitoring: .granted,
            accessibility: .notGranted,
            macOSConflictAcknowledged: true,
            steamConflictAcknowledged: true,
            loginItemStatus: .notRegistered,
            connectedControllerCount: 1,
            hasCompletedOnboarding: false
        )

        let skippedSummary = skippedOptionalSnapshot.readiness
        #expect(skippedSummary.isInstallLocationReady)
        #expect(skippedSummary.isInputMonitoringReady)
        #expect(!skippedSummary.isAccessibilityReady)
        #expect(skippedSummary.areConflictsAcknowledged)
        #expect(!skippedSummary.isLaunchAtLoginEnabled)
        #expect(!skippedSummary.isFullyConfigured)
        #expect(skippedSummary.hasPendingWarnings)
        #expect(skippedSummary.canComplete)
        #expect(skippedSummary.pendingWarningMessages.count == 2)
        #expect(skippedSummary.pendingWarningMessages.allSatisfy { $0.hasPrefix("Optional:") })

        let deniedRequiredSnapshot = OnboardingSnapshot(
            installLocation: .runningOutsideApplications(currentPath: "/Volumes/MacGameBar/MacGameBar.app"),
            inputMonitoring: .denied,
            accessibility: .notGranted,
            macOSConflictAcknowledged: false,
            steamConflictAcknowledged: false,
            loginItemStatus: .requiresApproval,
            connectedControllerCount: -2,
            hasCompletedOnboarding: false
        )
        #expect(deniedRequiredSnapshot.connectedControllerCount == 0)

        let deniedSummary = OnboardingReadinessPolicy.evaluate(deniedRequiredSnapshot)
        #expect(!deniedSummary.isInputMonitoringReady)
        #expect(!deniedSummary.isFullyConfigured)
        #expect(deniedSummary.hasPendingWarnings)
        #expect(deniedSummary.canComplete)
        #expect(deniedSummary.pendingWarningMessages.contains { $0.contains("Required:") && $0.contains("Input Monitoring") })
        #expect(deniedSummary.pendingWarningMessages.contains { $0.contains("Action Needed:") && $0.contains("Login Items") })

        let completeSnapshot = OnboardingSnapshot(
            installLocation: .installedInUserApplications,
            inputMonitoring: .granted,
            accessibility: .granted,
            macOSConflictAcknowledged: true,
            steamConflictAcknowledged: true,
            loginItemStatus: .enabled,
            connectedControllerCount: 1,
            hasCompletedOnboarding: true
        )

        let completeSummary = OnboardingReadinessPolicy.evaluate(completeSnapshot)
        #expect(completeSummary.isInstallLocationReady)
        #expect(completeSummary.isInputMonitoringReady)
        #expect(completeSummary.isAccessibilityReady)
        #expect(completeSummary.areConflictsAcknowledged)
        #expect(completeSummary.isLaunchAtLoginEnabled)
        #expect(completeSummary.isFullyConfigured)
        #expect(!completeSummary.hasPendingWarnings)
        #expect(completeSummary.pendingWarningMessages.isEmpty)
        #expect(completeSummary.canComplete)
    }

    @Test("OnboardingStateMachine handles bounded step navigation, acknowledgments, completion, and rerun reset")
    func stateMachineStepNavigationAndLifecycle() {
        #expect(OnboardingStep.allCases == [.installLocation, .permissions, .conflicts, .launchAtLogin])
        #expect(OnboardingStep.installLocation.stepNumber == 1)
        #expect(OnboardingStep.installLocation.previous == nil)
        #expect(OnboardingStep.installLocation.next == .permissions)
        #expect(OnboardingStep.launchAtLogin.stepNumber == 4)
        #expect(OnboardingStep.launchAtLogin.next == nil)
        for step in OnboardingStep.allCases {
            #expect(step.id == step.rawValue)
            #expect(!step.title.isEmpty)
            #expect(!step.shortTitle.isEmpty)
            #expect(!step.symbolName.isEmpty)
        }

        let initialSnapshot = OnboardingSnapshot(
            installLocation: .installedInApplications,
            inputMonitoring: .unknown,
            accessibility: .notGranted,
            macOSConflictAcknowledged: false,
            steamConflictAcknowledged: false,
            loginItemStatus: .notRegistered,
            connectedControllerCount: 0,
            hasCompletedOnboarding: false
        )

        var machine = OnboardingStateMachine(snapshot: initialSnapshot)
        #expect(machine.currentStep == .installLocation)
        #expect(machine.isFirstStep)
        #expect(!machine.isLastStep)
        #expect(machine.shouldAutoPresentOnLaunch)

        machine.goToPreviousStep()
        #expect(machine.currentStep == .installLocation)

        machine.goToNextStep()
        #expect(machine.currentStep == .permissions)
        machine.goToNextStep()
        #expect(machine.currentStep == .conflicts)
        machine.goToNextStep()
        #expect(machine.currentStep == .launchAtLogin)
        #expect(machine.isLastStep)

        machine.goToNextStep()
        #expect(machine.currentStep == .launchAtLogin)

        machine.selectStep(.conflicts)
        #expect(machine.currentStep == .conflicts)
        machine.setMacOSConflictAcknowledged(true)
        machine.setSteamConflictAcknowledged(true)
        #expect(machine.snapshot.macOSConflictAcknowledged)
        #expect(machine.snapshot.steamConflictAcknowledged)
        #expect(machine.readiness.areConflictsAcknowledged)

        var updatedSnapshot = machine.snapshot
        updatedSnapshot.inputMonitoring = .granted
        machine.updateSnapshot(updatedSnapshot)
        #expect(machine.readiness.isInputMonitoringReady)

        machine.selectStep(.launchAtLogin)
        machine.completeOnboarding()
        #expect(machine.snapshot.hasCompletedOnboarding)
        #expect(!machine.shouldAutoPresentOnLaunch)

        machine.resetForRerun()
        #expect(machine.currentStep == .installLocation)
        #expect(machine.isFirstStep)
        #expect(machine.snapshot.macOSConflictAcknowledged)
        #expect(machine.snapshot.steamConflictAcknowledged)
        #expect(machine.snapshot.hasCompletedOnboarding)
    }

    @Test("AgentSettings preserves Phase 1-5 initializer compatibility, PermissionsChecking defaults are safe, and UpdateCheckCapability labels are populated")
    func agentSettingsPermissionsDefaultsAndUpdateCapabilities() {
        let defaultSettings = AgentSettings.default
        #expect(!defaultSettings.hasCompletedOnboarding)
        #expect(!defaultSettings.macOSConflictAcknowledged)
        #expect(!defaultSettings.steamConflictAcknowledged)

        let legacyInitialized = AgentSettings(
            fallbackChordPreset: .lbRbMenu,
            diagnosticSoundEnabled: true,
            diagnosticBannerEnabled: true,
            uiAudioFeedbackEnabled: false,
            hapticFeedbackEnabled: false,
            elevatedOverlayLevel: true,
            xboxBackendKind: .wkWebView,
            showXboxGuideHint: false
        )
        #expect(legacyInitialized.fallbackChordPreset == .lbRbMenu)
        #expect(legacyInitialized.xboxBackendKind == .wkWebView)
        #expect(!legacyInitialized.hasCompletedOnboarding)
        #expect(!legacyInitialized.macOSConflictAcknowledged)
        #expect(!legacyInitialized.steamConflictAcknowledged)

        let configuredOnboarding = AgentSettings(
            hasCompletedOnboarding: true,
            macOSConflictAcknowledged: true,
            steamConflictAcknowledged: true
        )
        #expect(configuredOnboarding.hasCompletedOnboarding)
        #expect(configuredOnboarding.macOSConflictAcknowledged)
        #expect(configuredOnboarding.steamConflictAcknowledged)

        let stub = MinimalPermissionsStub()
        #expect(stub.accessibilityStatus() == .notGranted)
        #expect(!stub.requestAccessibilityAccess())
        stub.openAccessibilitySettings()
        stub.openApplicationsFolder()

        #expect(UpdateCheckCapability.sparkle.displayLabel == "Sparkle Auto-Updater")
        #expect(UpdateCheckCapability.gitHubReleasesFallback.displayLabel == "GitHub Releases")
    }
}
