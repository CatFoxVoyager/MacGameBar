import SwiftUI
import MacGameBarCore
import MacGameBarMacOS

public struct SettingsView: View {
    public let coordinator: AgentCoordinator

    public init(coordinator: AgentCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        Form {
            Section("Xbox Play") {
                Picker("Streaming Backend", selection: xboxBackendBinding) {
                    ForEach(XboxStreamingBackendKind.allCases) { kind in
                        Text(LocalizedStringKey(kind.displayName)).tag(kind)
                    }
                }

                LabeledContent("Active Runtime") {
                    Text(LocalizedStringKey(coordinator.resolvedXboxBackend.resolved.displayName))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(activeXboxRuntimeColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            Capsule(style: .continuous)
                                .fill(activeXboxRuntimeColor.opacity(0.14))
                        )
                }

                if coordinator.resolvedXboxBackend.didFallback,
                   let fallbackReason = coordinator.resolvedXboxBackend.fallbackReason,
                   !fallbackReason.isEmpty {
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                            .font(.caption)
                        Text(LocalizedStringKey(fallbackReason))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                LabeledContent("Detected Browsers") {
                    HStack(spacing: 8) {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(LocalizedStringKey(detectedBrowsersSummary))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.trailing)

                            if coordinator.xboxRuntimeEnvironment.isGreenlightInstalled {
                                Text("Greenlight.app detected")
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(.green)
                            }
                        }

                        Button("Refresh") {
                            coordinator.refreshXboxRuntimeEnvironment()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }

                HStack {
                    Toggle("Show Xbox Stream Guide Hint", isOn: showXboxGuideHintBinding)
                    Spacer(minLength: 8)
                    Button("Preview Hint Badge") {
                        coordinator.previewXboxGuideHint()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                Text("Displays a brief non-activating banner when entering a game reminding you that the Xbox Guide button passes through to the game while \(coordinator.settings.fallbackChordPreset.displayName) summons MacGameBar.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Button("Check Local Network") {
                            coordinator.runRemotePlayDiagnostics()
                        }
                        .buttonStyle(.bordered)

                        Button("Open Local Network Settings…") {
                            coordinator.openLocalNetworkSettings()
                        }
                        .buttonStyle(.bordered)
                    }

                    if coordinator.remotePlayDiagnosticState != .idle {
                        HStack(alignment: .top, spacing: 6) {
                            if case .probing = coordinator.remotePlayDiagnosticState {
                                ProgressView()
                                    .controlSize(.small)
                                    .scaleEffect(0.75)
                            } else {
                                Image(systemName: remotePlayDiagnosticSymbol)
                                    .foregroundStyle(remotePlayDiagnosticColor)
                                    .font(.caption)
                            }
                            Text(LocalizedStringKey(coordinator.remotePlayDiagnosticState.detailMessage))
                                .font(.caption)
                                .foregroundStyle(remotePlayDiagnosticColor)
                        }
                    }

                    Text("macOS Local Network Privacy must allow MacGameBar so Xbox Remote Play can discover and wake consoles on your home network.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Overlay & Feedback") {
                Toggle("TV Mode (10-Foot Large Screen UI)", isOn: tvModeBinding)

                Text("Enlarges typography, cover-art cards, and overlay controls for comfortable reading from 2–3 meters on a TV.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Picker("Default Overlay Mode", selection: defaultOverlayStyleBinding) {
                    ForEach(DefaultOverlayStyle.allCases) { style in
                        Text(LocalizedStringKey(style.displayName)).tag(style)
                    }
                }

                Text(LocalizedStringKey(coordinator.settings.defaultOverlayStyle.subtitle))
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Toggle("UI Focus Sound", isOn: uiAudioFeedbackBinding)
                Toggle("Controller Haptics", isOn: hapticFeedbackBinding)
                Toggle("Elevated Overlay Level (.screenSaver)", isOn: elevatedOverlayLevelBinding)

                Text("Keep UI Focus Sound and Controller Haptics on for couch navigation cues. Enable Elevated Overlay Level if a borderless Metal game renders above the default .statusBar overlay.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Notifications & Gaming Focus") {
                Toggle("Do Not Disturb in Games (Apple Shortcuts)", isOn: autoDoNotDisturbBinding)

                LabeledContent("Shortcuts Status") {
                    HStack(spacing: 8) {
                        Text(gamingFocusShortcutLabel)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(gamingFocusShortcutColor)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(gamingFocusShortcutColor.opacity(0.14))
                            )

                        Button("Refresh") {
                            coordinator.refreshGamingFocusShortcutStatus()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }

                HStack(spacing: 8) {
                    Button("Open Focus Settings…") {
                        coordinator.openFocusSystemSettings()
                    }
                    .buttonStyle(.bordered)

                    Button("Open Shortcuts…") {
                        coordinator.openShortcutsApp()
                    }
                    .buttonStyle(.bordered)
                }

                Text("Tip: For zero-setup auto mute whenever your Xbox controller connects, enable System Settings → Focus → Gaming → Turn On Automatically. Or create two 1-action Apple Shortcuts named \"MacGameBar Focus ON\" and \"MacGameBar Focus OFF\" (Set Focus → Do Not Disturb On/Off) to mute notifications only while a game or Xbox stream is running.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("In-Game Trigger Combo") {
                Picker("In-Game / Fallback Combo", selection: fallbackChordBinding) {
                    ForEach(FallbackChordPreset.allCases) { preset in
                        Text(preset.displayName).tag(preset)
                    }
                }

                Text("Hold the selected buttons simultaneously for ~250 ms to open MacGameBar during an active game (Xbox Cloud, Remote Play, or Steam). Outside of games, the Xbox Guide button opens MacGameBar directly.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Trigger Diagnostics") {
                Toggle("Diagnostic Sound", isOn: diagnosticSoundBinding)
                Toggle("Test Banner", isOn: diagnosticBannerBinding)

                Text("Play a subtle cue or show a brief non-activating HUD banner whenever Guide or the fallback chord triggers. Never requests macOS Notification permissions.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("System Shortcuts & Permissions") {
                LabeledContent("Input Monitoring") {
                    Text(permissionStatusLabel)
                        .font(.callout.weight(.medium))
                        .foregroundStyle(permissionStatusColor)
                }

                HStack(spacing: 8) {
                    if coordinator.permissionsStatus != .granted {
                        Button("Request Permission") {
                            coordinator.requestInputMonitoringAccess()
                        }
                        .buttonStyle(.borderedProminent)
                    }

                    Button("Open Input Monitoring Settings…") {
                        coordinator.openInputMonitoringSettings()
                    }
                    .buttonStyle(.bordered)
                }

                LabeledContent("Accessibility") {
                    Text(accessibilityStatusLabel)
                        .font(.callout.weight(.medium))
                        .foregroundStyle(accessibilityStatusColor)
                }

                HStack(spacing: 8) {
                    if coordinator.accessibilityStatus != .granted {
                        Button("Request Access") {
                            coordinator.requestAccessibilityAccess()
                        }
                        .buttonStyle(.bordered)
                    }

                    Button("Open Accessibility Settings…") {
                        coordinator.openAccessibilitySettings()
                    }
                    .buttonStyle(.bordered)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Button("Open Game Controller Shortcuts…") {
                        coordinator.openGameControllerSettings()
                    }
                    .buttonStyle(.bordered)

                    Text("Disable macOS's built-in Guide button shortcut under Game Controllers so the Xbox Guide button summons MacGameBar instead of opening the system app launcher.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Startup") {
                Toggle("Launch at Login", isOn: loginItemBinding)

                if coordinator.loginItemStatus == .requiresApproval {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Approval required in System Settings -> Login Items.")
                                .font(.caption)
                            Button("Open Login Items Settings…") {
                                coordinator.openLoginItemsSettings()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                }

                if !coordinator.isInstalledInApplications {
                    Text("Install MacGameBar.app in /Applications for reliable Launch at Login across restarts.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Setup & Updates") {
                HStack(spacing: 8) {
                    Button("Re-run Setup Wizard…") {
                        coordinator.openOnboardingWizard()
                    }
                    .buttonStyle(.bordered)

                    Button("Check for Updates…") {
                        coordinator.checkForUpdates()
                    }
                    .buttonStyle(.bordered)
                }

                LabeledContent("Update Channel") {
                    Text(LocalizedStringKey(coordinator.updateCheckCapability.displayLabel))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }

                Text(updateCapabilityDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 460, maxWidth: 460, minHeight: 560, maxHeight: 740)
        .onAppear {
            coordinator.refreshSystemStatuses()
            coordinator.refreshXboxRuntimeEnvironment()
        }
    }

    private var xboxBackendBinding: Binding<XboxStreamingBackendKind> {
        Binding(
            get: { coordinator.settings.xboxBackendKind },
            set: { coordinator.updateXboxBackendKind($0) }
        )
    }

    private var showXboxGuideHintBinding: Binding<Bool> {
        Binding(
            get: { coordinator.settings.showXboxGuideHint },
            set: { coordinator.setShowXboxGuideHint($0) }
        )
    }

    private var activeXboxRuntimeColor: Color {
        switch coordinator.resolvedXboxBackend.resolved {
        case .chromiumAppMode, .greenlightSidecar:
            return .green
        case .wkWebView:
            return .blue
        }
    }

    private var detectedBrowsersSummary: String {
        let browsers = coordinator.xboxRuntimeEnvironment.installedChromiumBrowsers
        if browsers.isEmpty {
            return "None installed — using Built-in WebKit"
        }
        return browsers.map(\.displayName).joined(separator: ", ")
    }

    private var remotePlayDiagnosticSymbol: String {
        switch coordinator.remotePlayDiagnosticState {
        case .ready:
            return "checkmark.circle.fill"
        case .localNetworkDenied:
            return "lock.shield.fill"
        case .consoleUnreachable:
            return "wifi.exclamationmark"
        case .probing, .wakingConsole, .idle:
            return "network"
        }
    }

    private var remotePlayDiagnosticColor: Color {
        switch coordinator.remotePlayDiagnosticState {
        case .ready:
            return .green
        case .localNetworkDenied, .consoleUnreachable:
            return .orange
        case .probing, .wakingConsole, .idle:
            return .secondary
        }
    }

    private var uiAudioFeedbackBinding: Binding<Bool> {
        Binding(
            get: { coordinator.settings.uiAudioFeedbackEnabled },
            set: { coordinator.setUIAudioFeedbackEnabled($0) }
        )
    }

    private var hapticFeedbackBinding: Binding<Bool> {
        Binding(
            get: { coordinator.settings.hapticFeedbackEnabled },
            set: { coordinator.setHapticFeedbackEnabled($0) }
        )
    }

    private var elevatedOverlayLevelBinding: Binding<Bool> {
        Binding(
            get: { coordinator.settings.elevatedOverlayLevel },
            set: { coordinator.setElevatedOverlayLevel($0) }
        )
    }

    private var fallbackChordBinding: Binding<FallbackChordPreset> {
        Binding(
            get: { coordinator.settings.fallbackChordPreset },
            set: { coordinator.updateFallbackChordPreset($0) }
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

    private var tvModeBinding: Binding<Bool> {
        Binding(
            get: { coordinator.settings.tvModeEnabled },
            set: { coordinator.setTVModeEnabled($0) }
        )
    }

    private var autoDoNotDisturbBinding: Binding<Bool> {
        Binding(
            get: { coordinator.settings.autoDoNotDisturbInGames },
            set: { coordinator.setAutoDoNotDisturbInGames($0) }
        )
    }

    private var gamingFocusShortcutLabel: LocalizedStringKey {
        switch coordinator.gamingFocusShortcutStatus {
        case .ready:
            return coordinator.gamingFocusState == .active ? "Active" : "Shortcuts Ready"
        case .missing:
            return "Shortcuts Not Created"
        case .unknown:
            return "Checking…"
        }
    }

    private var gamingFocusShortcutColor: Color {
        switch coordinator.gamingFocusShortcutStatus {
        case .ready:
            return .green
        case .missing:
            return .orange
        case .unknown:
            return .secondary
        }
    }

    private var defaultOverlayStyleBinding: Binding<DefaultOverlayStyle> {
        Binding(
            get: { coordinator.settings.defaultOverlayStyle },
            set: { coordinator.updateDefaultOverlayStyle($0) }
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

    private var updateCapabilityDescription: LocalizedStringKey {
        switch coordinator.updateCheckCapability {
        case .sparkle:
            return "Signed release build using Sparkle automatic updates with EdDSA signature verification."
        case .gitHubReleasesFallback:
            return "Local SwiftPM build without Sparkle linked. Checking for updates opens the GitHub Releases page."
        }
    }
}
