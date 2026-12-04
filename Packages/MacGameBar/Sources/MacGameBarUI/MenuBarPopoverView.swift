import AppKit
import SwiftUI
import MacGameBarCore
import MacGameBarMacOS

public struct MenuBarPopoverView: View {
    public let coordinator: AgentCoordinator
    @Environment(\.openSettings) private var openSettings
    @Environment(\.dismiss) private var dismiss

    public init(coordinator: AgentCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            headerSection

            overlayQuickActionSection

            Divider()

            controllersSection

            Divider()

            permissionsSection

            Divider()

            launchAtLoginSection

            Divider()

            diagnosticsSection

            Divider()

            footerSection
        }
        .padding(DesignTokens.spaceM)
        .frame(width: 344)
        .tint(DesignTokens.accent)
        .onAppear {
            coordinator.refreshSystemStatuses()
        }
        .onChange(of: coordinator.isOverlayVisible) { _, isVisible in
            if isVisible {
                dismiss()
            }
        }
    }

    private var headerSection: some View {
        HStack(alignment: .center, spacing: 10) {
            MacGameBarLogoView(size: 32)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("MacGameBar")
                        .font(.headline)

                    Circle()
                        .fill(statusDotColor)
                        .frame(width: 7, height: 7)
                }

                Text(activeChordSummary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text(coordinator.isRunning ? "Running" : "Stopped")
                .font(.caption2.weight(.medium))
                .foregroundStyle(coordinator.isRunning ? .green : .secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(
                    Capsule()
                        .fill((coordinator.isRunning ? Color.green : Color.secondary).opacity(0.14))
                )
        }
    }

    private var overlayQuickActionSection: some View {
        Button {
            let willShow = !coordinator.isOverlayVisible
            if willShow {
                dismiss()
            }
            coordinator.toggleOverlay()
        } label: {
            Label(
                coordinator.isOverlayVisible
                    ? LocalizedStringKey("Hide Game Bar Overlay")
                    : LocalizedStringKey("Show Game Bar Overlay"),
                systemImage: "rectangle.on.rectangle.angled"
            )
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.regular)
    }

    private var controllersSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Controllers")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if !coordinator.connectedControllers.isEmpty {
                    Text("\(coordinator.connectedControllers.count) connected")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            if coordinator.connectedControllers.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "gamecontroller")
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("No Xbox controller connected")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text("Connect via Bluetooth or USB-C to start capturing triggers.")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.primary.opacity(0.03))
                )
            } else {
                VStack(spacing: 6) {
                    ForEach(coordinator.connectedControllers) { snapshot in
                        ControllerStatusRow(snapshot: snapshot)
                    }
                }
            }
        }
    }

    private var permissionsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Input Monitoring")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                Spacer()

                Text(permissionStatusLabel)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(permissionStatusColor)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(
                        Capsule()
                            .fill(permissionStatusColor.opacity(0.15))
                    )
            }

            if coordinator.permissionsStatus != .granted {
                Text("Required to capture the Xbox Guide button from background apps. Fallback chord (\(coordinator.settings.fallbackChordPreset.displayName)) still works via GameController.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    Button("Request Permission") {
                        coordinator.requestInputMonitoringAccess()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)

                    Button("Open System Settings") {
                        coordinator.openInputMonitoringSettings()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            } else {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.shield.fill")
                        .font(.caption)
                        .foregroundStyle(.green)
                    Text("Background Xbox Guide capture is ready.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var launchAtLoginSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle("Launch at Login", isOn: loginItemBinding)
                .toggleStyle(.switch)
                .controlSize(.small)

            if coordinator.loginItemStatus == .requiresApproval {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                        Text("Requires approval in System Settings under Login Items before macOS launches MacGameBar at login.")
                            .font(.caption2)
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Button("Open Login Items Settings") {
                        coordinator.openLoginItemsSettings()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.orange.opacity(0.14))
                )
            }

            if !coordinator.isInstalledInApplications {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "info.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("Move MacGameBar.app to /Applications for reliable Launch at Login behavior.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var diagnosticsSection: some View {
        VStack(alignment: .leading, spacing: DesignTokens.spaceS) {
            Text("Trigger Diagnostics")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            HStack(spacing: 14) {
                Toggle("Diagnostic Sound", isOn: diagnosticSoundBinding)
                    .toggleStyle(.checkbox)
                    .controlSize(.small)

                Toggle("Test Banner", isOn: diagnosticBannerBinding)
                    .toggleStyle(.checkbox)
                    .controlSize(.small)
            }

            TriggerLogListView(
                entries: coordinator.triggerLog.entries,
                activeChordName: coordinator.settings.fallbackChordPreset.displayName,
                onClear: {
                    coordinator.clearTriggerLog()
                }
            )
        }
    }

    private var footerSection: some View {
        VStack(spacing: 8) {
            Button {
                dismiss()
                coordinator.openOnboardingWizard()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "wand.and.stars")
                    Text("Setup Wizard…")
                    Spacer(minLength: 0)
                    if needsSetupAttention {
                        Circle()
                            .fill(Color.orange)
                            .frame(width: 7, height: 7)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            HStack {
                Button("Settings…") {
                    dismiss()
                    NSApp.activate()
                    openSettings()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .keyboardShortcut(",", modifiers: .command)

                Spacer()

                Button("Quit MacGameBar") {
                    NSApp.terminate(nil)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .keyboardShortcut("q", modifiers: .command)
            }
        }
    }

    private var loginItemBinding: Binding<Bool> {
        Binding(
            get: {
                coordinator.loginItemStatus == .enabled
                    || coordinator.loginItemStatus == .requiresApproval
            },
            set: { enabled in
                coordinator.setLoginItemEnabled(enabled)
            }
        )
    }

    private var diagnosticSoundBinding: Binding<Bool> {
        Binding(
            get: { coordinator.settings.diagnosticSoundEnabled },
            set: { coordinator.setDiagnosticSoundEnabled($0) }
        )
    }

    private var diagnosticBannerBinding: Binding<Bool> {
        Binding(
            get: { coordinator.settings.diagnosticBannerEnabled },
            set: { coordinator.setDiagnosticBannerEnabled($0) }
        )
    }

    private var statusDotColor: Color {
        if coordinator.isPulsing {
            return DesignTokens.accentBright
        }
        return coordinator.isRunning ? DesignTokens.accent : .secondary
    }

    private var needsSetupAttention: Bool {
        !coordinator.settings.hasCompletedOnboarding || coordinator.permissionsStatus != .granted
    }

    private var activeChordSummary: LocalizedStringKey {
        if coordinator.settings.fallbackChordPreset == .disabled {
            return "Fallback chord: Disabled"
        }
        return "Fallback chord: \(coordinator.settings.fallbackChordPreset.displayName)"
    }

    private var permissionStatusLabel: LocalizedStringKey {
        switch coordinator.permissionsStatus {
        case .granted:
            return "Granted"
        case .denied:
            return "Not Granted"
        case .unknown:
            return "Unknown"
        }
    }

    private var permissionStatusColor: Color {
        switch coordinator.permissionsStatus {
        case .granted:
            return .green
        case .denied:
            return .orange
        case .unknown:
            return .secondary
        }
    }
}
