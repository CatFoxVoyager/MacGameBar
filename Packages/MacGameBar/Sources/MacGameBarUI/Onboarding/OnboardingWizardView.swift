import SwiftUI
import MacGameBarCore
import MacGameBarMacOS

public struct OnboardingWizardView: View {
    public let coordinator: AgentCoordinator

    public init(coordinator: AgentCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        let snapshot = coordinator.onboardingSnapshot
        let readiness = snapshot.readiness

        HStack(spacing: 0) {
            sidebarView(readiness: readiness)

            Divider()

            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        stepContent(readiness: readiness)
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                Divider()

                navigationFooter
            }
        }
        .frame(width: 720, height: 560)
        .tint(DesignTokens.accent)
        .onAppear {
            coordinator.refreshSystemStatuses()
        }
    }

    private func sidebarView(readiness: OnboardingReadinessSummary) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: DesignTokens.space12) {
                MacGameBarLogoView(size: 36)

                VStack(alignment: .leading, spacing: 1) {
                    Text("MacGameBar")
                        .font(.headline)
                    Text("Setup Wizard")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 6)

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                ForEach(OnboardingStep.allCases) { step in
                    sidebarStepButton(step: step, isComplete: isStepComplete(step, readiness: readiness))
                }
            }

            Spacer(minLength: 0)

            sidebarReadinessSummary(readiness: readiness)
        }
        .padding(DesignTokens.spaceM)
        .frame(width: 244, alignment: .leading)
        .frame(maxHeight: .infinity)
        .background(Color.primary.opacity(0.03))
    }

    private func sidebarStepButton(step: OnboardingStep, isComplete: Bool) -> some View {
        let isSelected = coordinator.onboardingStep == step

        return Button {
            coordinator.selectOnboardingStep(step)
        } label: {
            HStack(spacing: 10) {
                if isComplete {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.body)
                        .foregroundStyle(.green)
                        .frame(width: 22, height: 22)
                } else {
                    Text("\(step.stepNumber)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(isSelected ? Color.white : Color.secondary)
                        .frame(width: 22, height: 22)
                        .background(
                            Circle()
                                .fill(isSelected ? DesignTokens.accent : Color.secondary.opacity(0.16))
                        )
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(LocalizedStringKey(step.title))
                        .font(.subheadline.weight(isSelected ? .semibold : .regular))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Text(stepSidebarSubtitle(step))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: DesignTokens.radiusS, style: .continuous)
                    .fill(isSelected ? DesignTokens.accentMuted : Color.clear)
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func sidebarReadinessSummary(readiness: OnboardingReadinessSummary) -> some View {
        let tint: Color = readiness.isFullyConfigured
            ? DesignTokens.semanticSuccess
            : (readiness.isInputMonitoringReady ? DesignTokens.accent : DesignTokens.semanticWarning)

        let label: LocalizedStringKey = readiness.isFullyConfigured
            ? "All Steps Ready"
            : (readiness.isInputMonitoringReady ? "Ready to Finish" : "Input Monitoring Needed")

        let symbolName = readiness.isFullyConfigured
            ? "checkmark.seal.fill"
            : (readiness.isInputMonitoringReady ? "checkmark.circle" : "exclamationmark.circle.fill")

        return HStack(spacing: 8) {
            Image(systemName: symbolName)
                .font(.caption)
                .foregroundStyle(tint)

            Text(label)
                .font(.caption.weight(.medium))
                .foregroundStyle(.primary)
                .lineLimit(2)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(tint.opacity(0.12))
        )
    }

    @ViewBuilder
    private func stepContent(readiness: OnboardingReadinessSummary) -> some View {
        switch coordinator.onboardingStep {
        case .installLocation:
            installLocationStep
        case .permissions:
            permissionsStep
        case .conflicts:
            conflictsStep
        case .launchAtLogin:
            launchAtLoginStep(readiness: readiness)
        }
    }

    private var installLocationStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            stepHeader(
                symbol: OnboardingStep.installLocation.symbolName,
                title: "Install Location",
                subtitle: "Keeping MacGameBar in /Applications prevents macOS from resetting permissions or Launch at Login across updates."
            )

            VStack(alignment: .leading, spacing: 6) {
                Text("Current App Location")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                Text(coordinator.installLocationStatus.currentPathDescription)
                    .font(.caption.monospaced())
                    .foregroundStyle(.primary)
                    .textSelection(.enabled)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.primary.opacity(0.05))
                    )
            }

            if coordinator.installLocationStatus.isInstalledInApplications {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.green)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Installed in Applications")
                            .font(.headline)
                        Text(LocalizedStringKey(coordinator.installLocationStatus.guidanceMessage))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.green.opacity(0.11))
                )
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.title3)
                            .foregroundStyle(.orange)

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Move MacGameBar to Applications")
                                .font(.headline)
                            Text(LocalizedStringKey(coordinator.installLocationStatus.guidanceMessage))
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("How to move MacGameBar:")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text("1. Open /Applications using the button below.")
                            .font(.callout)
                        Text("2. Drag MacGameBar.app into the /Applications folder.")
                            .font(.callout)
                        Text("3. Quit this copy and launch MacGameBar from /Applications.")
                            .font(.callout)
                    }

                    Button {
                        coordinator.openApplicationsFolder()
                    } label: {
                        Label("Open /Applications", systemImage: "folder")
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.orange.opacity(0.12))
                )
            }
        }
    }

    private var permissionsStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                stepHeader(
                    symbol: OnboardingStep.permissions.symbolName,
                    title: "macOS Permissions",
                    subtitle: "Grant permissions in System Settings. Status updates automatically while this window is open."
                )

                Spacer(minLength: 8)

                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 7, height: 7)
                    Text("Checking live every 1.5s")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(
                    Capsule(style: .continuous)
                        .fill(Color.primary.opacity(0.06))
                )
            }

            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "lock.shield.fill")
                    .font(.body)
                    .foregroundStyle(Color.accentColor)

                Text("Privacy First: MacGameBar listens strictly for Xbox controller HID events and never captures or logs keyboard input.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.accentColor.opacity(0.08))
            )

            permissionCard(
                title: "Input Monitoring",
                requirementBadge: "Required",
                requirementColor: .orange,
                statusLabel: inputMonitoringStatusLabel,
                statusColor: inputMonitoringStatusColor,
                description: "Required to capture the Xbox Guide button from background apps and full-screen games.",
                isGranted: coordinator.permissionsStatus == .granted,
                requestAction: {
                    coordinator.requestInputMonitoringAccess()
                },
                openSettingsAction: {
                    coordinator.openInputMonitoringSettings()
                }
            )

            permissionCard(
                title: "Accessibility",
                requirementBadge: "Recommended",
                requirementColor: .secondary,
                statusLabel: accessibilityStatusLabel,
                statusColor: accessibilityStatusColor,
                description: "Improves switching focus back to running games and cleanly closing stubborn full-screen windows.",
                isGranted: coordinator.accessibilityStatus == .granted,
                requestAction: {
                    coordinator.requestAccessibilityAccess()
                },
                openSettingsAction: {
                    coordinator.openAccessibilitySettings()
                }
            )
        }
    }

    private func permissionCard(
        title: LocalizedStringKey,
        requirementBadge: LocalizedStringKey,
        requirementColor: Color,
        statusLabel: LocalizedStringKey,
        statusColor: Color,
        description: LocalizedStringKey,
        isGranted: Bool,
        requestAction: @escaping () -> Void,
        openSettingsAction: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.headline)

                Text(requirementBadge)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(requirementColor)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(
                        Capsule(style: .continuous)
                            .fill(requirementColor.opacity(0.14))
                    )

                Spacer(minLength: 0)

                HStack(spacing: 4) {
                    if isGranted {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                    }
                    Text(statusLabel)
                        .font(.caption.weight(.semibold))
                }
                .foregroundStyle(statusColor)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    Capsule(style: .continuous)
                        .fill(statusColor.opacity(0.15))
                )
            }

            Text(description)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                if !isGranted {
                    Button("Request Access", action: requestAction)
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                }

                Button("Open System Settings", action: openSettingsAction)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(0.04))
        )
    }

    private var conflictsStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            stepHeader(
                symbol: OnboardingStep.conflicts.symbolName,
                title: "Guide Button Conflicts",
                subtitle: "macOS and Steam can intercept the Xbox Guide button. Review both settings below so MacGameBar summons reliably."
            )

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "gearshape.2.fill")
                        .foregroundStyle(Color.accentColor)
                    Text("macOS Game Controllers Shortcut")
                        .font(.headline)
                }

                Text("Open System Settings -> Game Controllers -> Controller Shortcuts and disable the Home/Guide button shortcut so pressing Guide does not open the macOS Games app or Launchpad.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    coordinator.openGameControllerSettings()
                } label: {
                    Label("Open Game Controllers Settings", systemImage: "arrow.up.forward.app")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Toggle("I disabled or reviewed the macOS Game Controllers shortcut", isOn: macOSConflictBinding)
                    .toggleStyle(.checkbox)
                    .font(.callout)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.primary.opacity(0.04))
            )

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "slider.horizontal.3")
                        .foregroundStyle(Color.accentColor)
                    Text("Steam Controller Guide Chord")
                        .font(.headline)
                }

                Text("In Steam -> Settings -> Controller, disable \"Guide Button Focuses Steam\" and Guide Button Chord if Steam takes focus when you press Guide.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Text("Tip: MacGameBar also listens for the fallback chord (\(coordinator.settings.fallbackChordPreset.displayName)) at any time.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Toggle("I reviewed Steam Guide button settings", isOn: steamConflictBinding)
                    .toggleStyle(.checkbox)
                    .font(.callout)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.primary.opacity(0.04))
            )
        }
    }

    private func launchAtLoginStep(readiness: OnboardingReadinessSummary) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            stepHeader(
                symbol: OnboardingStep.launchAtLogin.symbolName,
                title: "Launch at Login & Ready",
                subtitle: "Start MacGameBar automatically at login so your Xbox controller works straight from the couch."
            )

            VStack(alignment: .leading, spacing: 10) {
                Toggle("Launch MacGameBar at Login", isOn: loginItemBinding)
                    .toggleStyle(.switch)
                    .font(.headline)

                Text("Runs silently in the menu bar with no Dock icon until you press the Xbox Guide button.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if coordinator.loginItemStatus == .requiresApproval {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                            Text("macOS requires your approval in System Settings -> General -> Login Items before MacGameBar starts automatically.")
                                .font(.caption)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Button("Open Login Items Settings") {
                            coordinator.openLoginItemsSettings()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.orange.opacity(0.14))
                    )
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.primary.opacity(0.04))
            )

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: coordinator.connectedControllers.isEmpty ? "gamecontroller" : "gamecontroller.fill")
                        .foregroundStyle(coordinator.connectedControllers.isEmpty ? Color.secondary : Color.green)
                    Text("Xbox Controller Detection")
                        .font(.headline)
                    Spacer(minLength: 0)
                    Text(coordinator.connectedControllers.isEmpty ? "Waiting" : "Connected")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(coordinator.connectedControllers.isEmpty ? Color.secondary : Color.green)
                }

                if coordinator.connectedControllers.isEmpty {
                    Text("No Xbox controller detected yet. Pair your Xbox Wireless Controller in System Settings -> Bluetooth or connect via USB-C at any time.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    VStack(spacing: 6) {
                        ForEach(coordinator.connectedControllers) { snapshot in
                            ControllerStatusRow(snapshot: snapshot)
                        }
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.primary.opacity(0.04))
            )

            readinessCard(readiness: readiness)
        }
    }

    private func readinessCard(readiness: OnboardingReadinessSummary) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if !readiness.hasPendingWarnings {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(.green)
                    Text("Everything is configured and ready for couch play.")
                        .font(.callout.weight(.medium))
                }
            } else {
                HStack(spacing: 8) {
                    Image(systemName: readiness.isInputMonitoringReady ? "info.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(readiness.isInputMonitoringReady ? Color.accentColor : Color.orange)
                    Text("You can finish setup now and revisit any remaining item later:")
                        .font(.callout.weight(.medium))
                }

                VStack(alignment: .leading, spacing: 4) {
                    ForEach(readiness.pendingWarningMessages, id: \.self) { warning in
                        HStack(alignment: .top, spacing: 6) {
                            Text("•")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(LocalizedStringKey(warning))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(
                    readiness.hasPendingWarnings
                        ? (readiness.isInputMonitoringReady ? Color.accentColor.opacity(0.08) : Color.orange.opacity(0.11))
                        : Color.green.opacity(0.11)
                )
        )
    }

    private var navigationFooter: some View {
        HStack {
            Button("Back") {
                if let previous = coordinator.onboardingStep.previous {
                    coordinator.selectOnboardingStep(previous)
                }
            }
            .buttonStyle(.bordered)
            .disabled(coordinator.onboardingStep.previous == nil)

            Spacer()

            Text("Step \(coordinator.onboardingStep.stepNumber) of \(OnboardingStep.allCases.count)")
                .font(.caption)
                .foregroundStyle(.secondary)

            Spacer()

            if let next = coordinator.onboardingStep.next {
                Button("Continue") {
                    coordinator.selectOnboardingStep(next)
                }
                .buttonStyle(.borderedProminent)
            } else {
                Button("Finish Setup") {
                    coordinator.completeOnboarding()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    private func stepHeader(
        symbol: String,
        title: LocalizedStringKey,
        subtitle: LocalizedStringKey
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.title3)
                    .foregroundStyle(Color.accentColor)
                Text(title)
                    .font(.title2.weight(.semibold))
            }

            Text(subtitle)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func isStepComplete(
        _ step: OnboardingStep,
        readiness: OnboardingReadinessSummary
    ) -> Bool {
        switch step {
        case .installLocation:
            return readiness.isInstallLocationReady
        case .permissions:
            return readiness.isInputMonitoringReady
        case .conflicts:
            return readiness.areConflictsAcknowledged
        case .launchAtLogin:
            return readiness.isLaunchAtLoginEnabled
        }
    }

    private func stepSidebarSubtitle(_ step: OnboardingStep) -> LocalizedStringKey {
        switch step {
        case .installLocation:
            return coordinator.installLocationStatus.isInstalledInApplications
                ? "In Applications"
                : "Move recommended"
        case .permissions:
            return coordinator.permissionsStatus == .granted
                ? "Monitoring granted"
                : "Action required"
        case .conflicts:
            return (coordinator.settings.macOSConflictAcknowledged && coordinator.settings.steamConflictAcknowledged)
                ? "Reviewed"
                : "Check shortcuts"
        case .launchAtLogin:
            return coordinator.loginItemStatus == .enabled
                ? "Enabled"
                : "Optional startup"
        }
    }

    private var macOSConflictBinding: Binding<Bool> {
        Binding(
            get: { coordinator.settings.macOSConflictAcknowledged },
            set: { coordinator.acknowledgeMacOSConflict($0) }
        )
    }

    private var steamConflictBinding: Binding<Bool> {
        Binding(
            get: { coordinator.settings.steamConflictAcknowledged },
            set: { coordinator.acknowledgeSteamConflict($0) }
        )
    }

    private var loginItemBinding: Binding<Bool> {
        Binding(
            get: {
                coordinator.loginItemStatus == .enabled
                    || coordinator.loginItemStatus == .requiresApproval
            },
            set: { coordinator.setLoginItemEnabled($0) }
        )
    }

    private var inputMonitoringStatusLabel: LocalizedStringKey {
        switch coordinator.permissionsStatus {
        case .granted:
            return "Granted"
        case .denied:
            return "Not Granted"
        case .unknown:
            return "Unknown"
        }
    }

    private var inputMonitoringStatusColor: Color {
        switch coordinator.permissionsStatus {
        case .granted:
            return .green
        case .denied:
            return .orange
        case .unknown:
            return .secondary
        }
    }

    private var accessibilityStatusLabel: LocalizedStringKey {
        switch coordinator.accessibilityStatus {
        case .granted:
            return "Granted"
        case .notGranted:
            return "Not Granted"
        }
    }

    private var accessibilityStatusColor: Color {
        switch coordinator.accessibilityStatus {
        case .granted:
            return .green
        case .notGranted:
            return .secondary
        }
    }
}
