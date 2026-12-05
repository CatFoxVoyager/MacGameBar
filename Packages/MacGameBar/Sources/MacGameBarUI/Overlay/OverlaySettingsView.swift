import SwiftUI
import MacGameBarCore
import MacGameBarMacOS

public struct OverlaySettingsView: View {
    public enum NodeID {
        public static let tvMode: FocusNodeID = "settings.tv-mode"
        public static let overlayStyle: FocusNodeID = "settings.overlay-style"
        public static let audioOutput: FocusNodeID = "settings.audio-output"
        public static let volumeDown: FocusNodeID = "settings.volume-down"
        public static let volumeMute: FocusNodeID = "settings.volume-mute"
        public static let volumeUp: FocusNodeID = "settings.volume-up"
        public static let xboxBackend: FocusNodeID = "settings.xbox-backend"
        public static let uiSound: FocusNodeID = "settings.ui-sound"
        public static let haptics: FocusNodeID = "settings.haptics"
        public static let elevatedOverlay: FocusNodeID = "settings.elevated-overlay"
        public static let doNotDisturb: FocusNodeID = "settings.do-not-disturb"
        public static let rescanSteam: FocusNodeID = "settings.rescan-steam"
        public static let checkLAN: FocusNodeID = "settings.check-lan"
        public static let quitApp: FocusNodeID = "settings.quit-app"
    }

    public let coordinator: AgentCoordinator
    public let focusedNodeID: FocusNodeID?

    public init(coordinator: AgentCoordinator, focusedNodeID: FocusNodeID?) {
        self.coordinator = coordinator
        self.focusedNodeID = focusedNodeID
    }

    public static func focusGraph(systemAudio: SystemAudioState) -> FocusGraph {
        let displayZone = FocusZone(
            id: "zone.settings.display",
            title: "Display & TV Mode",
            layout: .grid(columns: 2),
            nodes: [
                FocusNode(
                    id: NodeID.tvMode,
                    title: "TV Mode",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Toggle TV Mode", isEmphasized: true)
                    ]
                ),
                FocusNode(
                    id: NodeID.overlayStyle,
                    title: "Default Overlay",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Switch Style", isEmphasized: true)
                    ]
                )
            ]
        )

        let audioZone = FocusZone(
            id: "zone.settings.audio",
            title: "Audio & Output",
            layout: .horizontalStrip,
            nodes: [
                FocusNode(
                    id: NodeID.audioOutput,
                    title: "Audio Output",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Switch Output", isEmphasized: true)
                    ]
                ),
                FocusNode(
                    id: NodeID.volumeDown,
                    title: "Volume Down",
                    isEnabled: systemAudio.isVolumeAvailable,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Volume -5%", isEmphasized: true)
                    ]
                ),
                FocusNode(
                    id: NodeID.volumeMute,
                    title: "Mute",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: systemAudio.isMuted ? "Unmute" : "Mute", isEmphasized: true)
                    ]
                ),
                FocusNode(
                    id: NodeID.volumeUp,
                    title: "Volume Up",
                    isEnabled: systemAudio.isVolumeAvailable,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Volume +5%", isEmphasized: true)
                    ]
                )
            ]
        )

        let gamingZone = FocusZone(
            id: "zone.settings.gaming",
            title: "Xbox, Feedback & Overlay",
            layout: .grid(columns: 2),
            nodes: [
                FocusNode(
                    id: NodeID.xboxBackend,
                    title: "Xbox Backend",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Switch Backend", isEmphasized: true)
                    ]
                ),
                FocusNode(
                    id: NodeID.elevatedOverlay,
                    title: "Elevated Overlay",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Toggle Level", isEmphasized: true)
                    ]
                ),
                FocusNode(
                    id: NodeID.uiSound,
                    title: "UI Focus Sound",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Toggle Sound", isEmphasized: true)
                    ]
                ),
                FocusNode(
                    id: NodeID.haptics,
                    title: "Controller Haptics",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Toggle Haptics", isEmphasized: true)
                    ]
                ),
                FocusNode(
                    id: NodeID.doNotDisturb,
                    title: "Do Not Disturb in Games",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Toggle Focus", isEmphasized: true)
                    ]
                )
            ]
        )

        let actionsZone = FocusZone(
            id: "zone.settings.actions",
            title: "Utilities & App",
            layout: .horizontalStrip,
            nodes: [
                FocusNode(
                    id: NodeID.rescanSteam,
                    title: "Rescan Steam",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Rescan Library", isEmphasized: true)
                    ]
                ),
                FocusNode(
                    id: NodeID.checkLAN,
                    title: "Check Network",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Run LAN Check", isEmphasized: true)
                    ]
                ),
                FocusNode(
                    id: NodeID.quitApp,
                    title: "Quit MacGameBar",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Quit App", isEmphasized: true)
                    ]
                )
            ]
        )

        return FocusGraph(
            zones: [displayZone, audioZone, gamingZone, actionsZone],
            initialFocusID: NodeID.tvMode,
            defaultPrompts: [
                XboxGlyphPrompt(button: .a, label: "Toggle", isEmphasized: true)
            ]
        )
    }

    private var metrics: DesignMetrics {
        DesignMetrics(isTVMode: coordinator.settings.tvModeEnabled)
    }

    public var body: some View {
        let isTV = coordinator.settings.tvModeEnabled
        let audio = coordinator.systemAudioState

        VStack(alignment: .leading, spacing: isTV ? DesignTokens.spaceL : DesignTokens.spaceM) {
            sectionHeader("Display & TV Mode")
            HStack(spacing: DesignTokens.spaceM) {
                settingToggleCard(
                    nodeID: NodeID.tvMode,
                    symbol: "tv.fill",
                    title: "TV Mode (10-Foot UI)",
                    subtitle: "Larger typography, 4-column library grid, and generous TV margins",
                    valueLabel: isTV ? "ON" : "OFF",
                    isOn: isTV
                )

                settingActionCard(
                    nodeID: NodeID.overlayStyle,
                    symbol: "rectangle.topthird.inset.filled",
                    title: "Default Overlay Style",
                    subtitle: LocalizedStringKey(coordinator.settings.defaultOverlayStyle.subtitle),
                    valueLabel: LocalizedStringKey(coordinator.settings.defaultOverlayStyle.displayName)
                )
            }

            sectionHeader("Audio & Output")
            HStack(spacing: DesignTokens.space12) {
                settingActionCard(
                    nodeID: NodeID.audioOutput,
                    symbol: "hifispeaker.fill",
                    title: "Audio Output",
                    subtitle: audio.canSwitchOutputDevice
                        ? "Press A to cycle between \(audio.outputDevices.count) macOS audio outputs"
                        : "macOS default audio output device",
                    valueLabel: LocalizedStringKey(audio.activeOutputDeviceName ?? "Default Output")
                )
                .frame(maxWidth: .infinity)

                audioControlButton(
                    nodeID: NodeID.volumeDown,
                    symbol: "speaker.minus.fill",
                    label: "-5%",
                    isEnabled: audio.isVolumeAvailable,
                    isEmphasized: false
                )

                audioMuteCard(audio: audio)

                audioControlButton(
                    nodeID: NodeID.volumeUp,
                    symbol: "speaker.plus.fill",
                    label: "+5%",
                    isEnabled: audio.isVolumeAvailable,
                    isEmphasized: false
                )
            }

            sectionHeader("Xbox, Feedback & Overlay")
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: DesignTokens.spaceM),
                    GridItem(.flexible(), spacing: DesignTokens.spaceM)
                ],
                spacing: DesignTokens.space12
            ) {
                settingActionCard(
                    nodeID: NodeID.xboxBackend,
                    symbol: "cloud.fill",
                    title: "Xbox Streaming Backend",
                    subtitle: "Active: \(coordinator.resolvedXboxBackend.resolved.displayName)",
                    valueLabel: LocalizedStringKey(coordinator.settings.xboxBackendKind.shortBadgeLabel)
                )

                settingToggleCard(
                    nodeID: NodeID.elevatedOverlay,
                    symbol: "square.stack.3d.up.fill",
                    title: "Elevated Overlay Level",
                    subtitle: "Render at .screenSaver level above stubborn borderless Metal games",
                    valueLabel: coordinator.settings.elevatedOverlayLevel ? "ON" : "OFF",
                    isOn: coordinator.settings.elevatedOverlayLevel
                )

                settingToggleCard(
                    nodeID: NodeID.uiSound,
                    symbol: "speaker.wave.2.fill",
                    title: "UI Focus Sound",
                    subtitle: "Play subtle audio cues while navigating with D-Pad or stick",
                    valueLabel: coordinator.settings.uiAudioFeedbackEnabled ? "ON" : "OFF",
                    isOn: coordinator.settings.uiAudioFeedbackEnabled
                )

                settingToggleCard(
                    nodeID: NodeID.haptics,
                    symbol: "waveform.path",
                    title: "Controller Haptics",
                    subtitle: "Subtle Xbox controller vibration cues on focus and confirm",
                    valueLabel: coordinator.settings.hapticFeedbackEnabled ? "ON" : "OFF",
                    isOn: coordinator.settings.hapticFeedbackEnabled
                )

                settingToggleCard(
                    nodeID: NodeID.doNotDisturb,
                    symbol: "moon.fill",
                    title: "Do Not Disturb in Games",
                    subtitle: doNotDisturbSubtitle,
                    valueLabel: coordinator.settings.autoDoNotDisturbInGames ? "ON" : "OFF",
                    isOn: coordinator.settings.autoDoNotDisturbInGames
                )
            }

            sectionHeader("Utilities & App")
            HStack(spacing: DesignTokens.spaceM) {
                utilityButtonCard(
                    nodeID: NodeID.rescanSteam,
                    symbol: "arrow.clockwise",
                    title: "Rescan Steam Library",
                    isDestructive: false
                )

                utilityButtonCard(
                    nodeID: NodeID.checkLAN,
                    symbol: "wifi",
                    title: "Check Local Network",
                    isDestructive: false
                )

                utilityButtonCard(
                    nodeID: NodeID.quitApp,
                    symbol: "power",
                    title: "Quit MacGameBar",
                    isDestructive: true
                )
            }
        }
        .padding(.horizontal, DesignTokens.spaceS)
        .padding(.vertical, DesignTokens.space12)
    }

    private var doNotDisturbSubtitle: LocalizedStringKey {
        if coordinator.gamingFocusState == .active {
            return "Gaming Focus active while in full-screen game"
        }
        if coordinator.gamingFocusShortcutStatus.isReady {
            return "Runs MacGameBar Focus ON / OFF Shortcuts during games"
        }
        return "Configure MacGameBar Focus ON/OFF in Shortcuts or macOS Gaming Focus"
    }

    private func sectionHeader(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(metrics.microFont)
            .tracking(0.8)
            .foregroundStyle(DesignTokens.textTertiary)
            .textCase(.uppercase)
    }

    private func settingToggleCard(
        nodeID: FocusNodeID,
        symbol: String,
        title: LocalizedStringKey,
        subtitle: LocalizedStringKey,
        valueLabel: LocalizedStringKey,
        isOn: Bool
    ) -> some View {
        let isFocused = focusedNodeID == nodeID
        let isTV = coordinator.settings.tvModeEnabled

        return Button {
            coordinator.activateNodeFromPointer(nodeID)
        } label: {
            HStack(spacing: DesignTokens.space12) {
                iconBox(symbol: symbol, tint: isOn ? DesignTokens.accent : DesignTokens.textSecondary)

                VStack(alignment: .leading, spacing: DesignTokens.spaceXS) {
                    Text(title)
                        .font(metrics.headingFont)
                        .foregroundStyle(DesignTokens.textPrimary)
                        .lineLimit(1)

                    Text(subtitle)
                        .font(metrics.captionFont)
                        .foregroundStyle(DesignTokens.textSecondary)
                        .lineLimit(2)
                }

                Spacer(minLength: DesignTokens.spaceS)

                Text(valueLabel)
                    .font(metrics.microFont)
                    .foregroundStyle(isOn ? DesignTokens.textPrimary : DesignTokens.textSecondary)
                    .padding(.horizontal, DesignTokens.space12)
                    .padding(.vertical, 6)
                    .background(
                        Capsule(style: .continuous)
                            .fill(isOn ? DesignTokens.accent : DesignTokens.canvasBase.opacity(0.65))
                    )
            }
            .padding(isTV ? DesignTokens.spaceM + 2 : DesignTokens.spaceM)
            .frame(maxWidth: .infinity, minHeight: isTV ? 92 : 76, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: DesignTokens.radiusL, style: .continuous)
                    .fill(isFocused ? DesignTokens.surfaceElevated : DesignTokens.surface)
            )
        }
        .buttonStyle(.plain)
        .couchFocusRing(isFocused: isFocused, cornerRadius: DesignTokens.radiusL, isTVMode: isTV)
        .id(nodeID)
    }

    private func settingActionCard(
        nodeID: FocusNodeID,
        symbol: String,
        title: LocalizedStringKey,
        subtitle: LocalizedStringKey,
        valueLabel: LocalizedStringKey
    ) -> some View {
        let isFocused = focusedNodeID == nodeID
        let isTV = coordinator.settings.tvModeEnabled

        return Button {
            coordinator.activateNodeFromPointer(nodeID)
        } label: {
            HStack(spacing: DesignTokens.space12) {
                iconBox(symbol: symbol, tint: DesignTokens.accent)

                VStack(alignment: .leading, spacing: DesignTokens.spaceXS) {
                    Text(title)
                        .font(metrics.headingFont)
                        .foregroundStyle(DesignTokens.textPrimary)
                        .lineLimit(1)

                    Text(subtitle)
                        .font(metrics.captionFont)
                        .foregroundStyle(DesignTokens.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: DesignTokens.spaceS)

                Text(valueLabel)
                    .font(metrics.microFont)
                    .foregroundStyle(DesignTokens.accentBright)
                    .lineLimit(1)
                    .padding(.horizontal, DesignTokens.space12)
                    .padding(.vertical, 6)
                    .background(
                        Capsule(style: .continuous)
                            .fill(DesignTokens.accentMuted)
                    )
            }
            .padding(isTV ? DesignTokens.spaceM + 2 : DesignTokens.spaceM)
            .frame(maxWidth: .infinity, minHeight: isTV ? 92 : 76, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: DesignTokens.radiusL, style: .continuous)
                    .fill(isFocused ? DesignTokens.surfaceElevated : DesignTokens.surface)
            )
        }
        .buttonStyle(.plain)
        .couchFocusRing(isFocused: isFocused, cornerRadius: DesignTokens.radiusL, isTVMode: isTV)
        .id(nodeID)
    }

    private func audioMuteCard(audio: SystemAudioState) -> some View {
        let isFocused = focusedNodeID == NodeID.volumeMute
        let isTV = coordinator.settings.tvModeEnabled
        let symbol = audio.isMuted ? "speaker.slash.fill" : (audio.volumePercent == 0 && audio.isVolumeAvailable ? "speaker.fill" : "speaker.wave.2.fill")
        let readout: String = {
            if audio.isMuted { return "Muted" }
            if audio.isVolumeAvailable { return "\(audio.volumePercent)%" }
            return "HDMI"
        }()

        return Button {
            coordinator.activateNodeFromPointer(NodeID.volumeMute)
        } label: {
            VStack(spacing: DesignTokens.spaceXS) {
                Image(systemName: symbol)
                    .font(.system(size: isTV ? 22 : 18, weight: .semibold))
                    .foregroundStyle(audio.isMuted ? DesignTokens.semanticDanger : DesignTokens.accent)

                Text(LocalizedStringKey(readout))
                    .font(metrics.subheadingFont.monospacedDigit())
                    .foregroundStyle(DesignTokens.textPrimary)
            }
            .padding(.horizontal, DesignTokens.spaceM)
            .frame(minWidth: isTV ? 116 : 96, minHeight: isTV ? 92 : 76)
            .background(
                RoundedRectangle(cornerRadius: DesignTokens.radiusL, style: .continuous)
                    .fill(isFocused ? DesignTokens.surfaceElevated : DesignTokens.surface)
            )
        }
        .buttonStyle(.plain)
        .couchFocusRing(isFocused: isFocused, cornerRadius: DesignTokens.radiusL, isTVMode: isTV)
        .id(NodeID.volumeMute)
    }

    private func audioControlButton(
        nodeID: FocusNodeID,
        symbol: String,
        label: LocalizedStringKey,
        isEnabled: Bool,
        isEmphasized: Bool
    ) -> some View {
        let isFocused = focusedNodeID == nodeID
        let isTV = coordinator.settings.tvModeEnabled

        return Button {
            if isEnabled {
                coordinator.activateNodeFromPointer(nodeID)
            }
        } label: {
            VStack(spacing: DesignTokens.spaceXS) {
                Image(systemName: symbol)
                    .font(.system(size: isTV ? 20 : 17, weight: .semibold))
                    .foregroundStyle(isEnabled ? DesignTokens.textPrimary : DesignTokens.textTertiary)
                Text(label)
                    .font(metrics.captionFont.monospacedDigit())
                    .foregroundStyle(isEnabled ? DesignTokens.textSecondary : DesignTokens.textTertiary)
            }
            .padding(.horizontal, DesignTokens.spaceM)
            .frame(minWidth: isTV ? 96 : 80, minHeight: isTV ? 92 : 76)
            .background(
                RoundedRectangle(cornerRadius: DesignTokens.radiusL, style: .continuous)
                    .fill(isFocused ? DesignTokens.surfaceElevated : DesignTokens.surface)
            )
            .opacity(isEnabled ? 1.0 : 0.48)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .couchFocusRing(isFocused: isFocused, cornerRadius: DesignTokens.radiusL, isTVMode: isTV)
        .id(nodeID)
    }

    private func utilityButtonCard(
        nodeID: FocusNodeID,
        symbol: String,
        title: LocalizedStringKey,
        isDestructive: Bool
    ) -> some View {
        let isFocused = focusedNodeID == nodeID
        let isTV = coordinator.settings.tvModeEnabled
        let tint = isDestructive ? DesignTokens.semanticDanger : DesignTokens.accent

        return Button {
            coordinator.activateNodeFromPointer(nodeID)
        } label: {
            HStack(spacing: DesignTokens.space12) {
                Image(systemName: symbol)
                    .font(.system(size: isTV ? 19 : 16, weight: .semibold))
                    .foregroundStyle(tint)

                Text(title)
                    .font(metrics.subheadingFont)
                    .foregroundStyle(isDestructive ? DesignTokens.semanticDanger : DesignTokens.textPrimary)
                    .lineLimit(1)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, DesignTokens.spaceM)
            .frame(maxWidth: .infinity, minHeight: isTV ? 66 : 54)
            .background(
                RoundedRectangle(cornerRadius: DesignTokens.radiusL, style: .continuous)
                    .fill(
                        isDestructive
                            ? DesignTokens.semanticDanger.opacity(isFocused ? 0.22 : 0.12)
                            : (isFocused ? DesignTokens.surfaceElevated : DesignTokens.surface)
                    )
            )
        }
        .buttonStyle(.plain)
        .couchFocusRing(
            isFocused: isFocused,
            cornerRadius: DesignTokens.radiusL,
            accentColor: isDestructive ? DesignTokens.semanticDanger : DesignTokens.accent,
            isTVMode: isTV
        )
        .id(nodeID)
    }

    private func iconBox(symbol: String, tint: Color) -> some View {
        let isTV = coordinator.settings.tvModeEnabled
        let boxSize: CGFloat = isTV ? 48 : 40
        return ZStack {
            RoundedRectangle(cornerRadius: DesignTokens.radiusM, style: .continuous)
                .fill(tint.opacity(0.16))
                .frame(width: boxSize, height: boxSize)
            Image(systemName: symbol)
                .font(.system(size: isTV ? 21 : 17, weight: .semibold))
                .foregroundStyle(tint)
        }
    }
}
