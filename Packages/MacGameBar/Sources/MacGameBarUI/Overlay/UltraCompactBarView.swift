import SwiftUI
import MacGameBarCore
import MacGameBarMacOS

public struct UltraCompactBarView: View {
    public enum NodeID {
        public static let expandDashboard: FocusNodeID = "action.expand-compact"
        public static let openSettings: FocusNodeID = "action.open-settings"
        public static let closeOverlay: FocusNodeID = "action.close"
        public static let xboxCloud: FocusNodeID = CompactOverlayView.NodeID.xboxCloud
        public static let xboxRemote: FocusNodeID = CompactOverlayView.NodeID.xboxRemote
        public static let steamBigPicture: FocusNodeID = CompactOverlayView.NodeID.steamBigPicture
    }

    private struct StripActionModel: Identifiable {
        let id: FocusNodeID
        let title: LocalizedStringKey?
        let subtitle: LocalizedStringKey?
        let symbolName: String
        let tint: Color
        let isLiveSession: Bool
    }

    public let coordinator: AgentCoordinator

    public init(coordinator: AgentCoordinator) {
        self.coordinator = coordinator
    }

    public static func focusGraph(
        activeSessions: [ActiveGameSession],
        continuePlayingItems: [GameCatalogItem]
    ) -> FocusGraph {
        var nodes: [FocusNode] = []

        if let session = activeSessions.first {
            nodes.append(
                FocusNode(
                    id: ActiveSessionStripView.sessionNodeID(for: session.id),
                    title: session.title,
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Switch", isEmphasized: true),
                        XboxGlyphPrompt(button: .x, label: "Quit")
                    ]
                )
            )
        }

        nodes.append(
            FocusNode(
                id: NodeID.xboxCloud,
                title: "Xbox Cloud",
                isEnabled: true,
                contextualPrompts: [
                    XboxGlyphPrompt(button: .a, label: "Launch Cloud", isEmphasized: true),
                    XboxGlyphPrompt(button: .x, label: "Runtime Info")
                ]
            )
        )

        nodes.append(
            FocusNode(
                id: NodeID.xboxRemote,
                title: "Remote Play",
                isEnabled: true,
                contextualPrompts: [
                    XboxGlyphPrompt(button: .a, label: "Launch Remote", isEmphasized: true),
                    XboxGlyphPrompt(button: .x, label: "Check Network")
                ]
            )
        )

        nodes.append(
            FocusNode(
                id: NodeID.steamBigPicture,
                title: "Steam",
                isEnabled: true,
                contextualPrompts: [
                    XboxGlyphPrompt(button: .a, label: "Big Picture", isEmphasized: true),
                    XboxGlyphPrompt(button: .x, label: "Rescan")
                ]
            )
        )

        if let recentSteam = continuePlayingItems.first(where: { $0.ecosystem == .steam && ($0.steamAppID ?? 0) > 0 }) {
            nodes.append(
                FocusNode(
                    id: CompactOverlayView.NodeID.continuePlayingNodeID(for: recentSteam),
                    title: recentSteam.title,
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Launch \(recentSteam.title)", isEmphasized: true),
                        XboxGlyphPrompt(button: .x, label: "Rescan")
                    ]
                )
            )
        }

        nodes.append(
            FocusNode(
                id: NodeID.expandDashboard,
                title: "Dashboard",
                isEnabled: true,
                contextualPrompts: [
                    XboxGlyphPrompt(button: .a, label: "Open Dashboard", isEmphasized: true)
                ]
            )
        )

        nodes.append(
            FocusNode(
                id: NodeID.openSettings,
                title: "Settings",
                isEnabled: true,
                contextualPrompts: [
                    XboxGlyphPrompt(button: .a, label: "Audio & Settings", isEmphasized: true)
                ]
            )
        )

        nodes.append(
            FocusNode(
                id: NodeID.closeOverlay,
                title: "Close",
                isEnabled: true,
                contextualPrompts: [
                    XboxGlyphPrompt(button: .a, label: "Close Overlay", isEmphasized: true)
                ]
            )
        )

        let stripZone = FocusZone(
            id: "zone.ultra-compact",
            title: "Quick Bar",
            layout: .horizontalStrip,
            nodes: nodes
        )

        return FocusGraph(
            zones: [stripZone],
            initialFocusID: nodes.first?.id,
            defaultPrompts: [
                XboxGlyphPrompt(button: .a, label: "Select", isEmphasized: true)
            ]
        )
    }

    public var body: some View {
        ZStack {
            TranslucentSurfaceView(cornerRadius: 22)
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(DesignTokens.canvasOverlayTint)
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    RadialGradient(
                        colors: [
                            DesignTokens.accent.opacity(0.08),
                            Color.clear
                        ],
                        center: .leading,
                        startRadius: 10,
                        endRadius: 340
                    )
                )

            VStack(spacing: 0) {
                topActionStrip
                microPromptBar
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(DesignTokens.hairlineStrong, lineWidth: 1)
        }
        .preferredColorScheme(.dark)
        .onAppear {
            syncFocusGraph()
        }
        .onChange(of: coordinator.overlayPresentation) { _, _ in
            syncFocusGraph()
        }
        .onChange(of: coordinator.activeSessions) { _, _ in
            syncFocusGraph()
        }
        .onChange(of: coordinator.steamGames) { _, _ in
            syncFocusGraph()
        }
        .onChange(of: coordinator.activeModal.isPresented) { _, isPresented in
            if isPresented && coordinator.overlayPresentation == .ultraCompactStrip {
                coordinator.setOverlayPresentation(.compactBar)
            }
        }
        .onChange(of: coordinator.remotePlayDiagnosticState.isActiveBanner) { _, isBanner in
            if isBanner && coordinator.overlayPresentation == .ultraCompactStrip {
                coordinator.setOverlayPresentation(.compactBar)
            }
        }
    }

    private var metrics: DesignMetrics {
        DesignMetrics(isTVMode: coordinator.settings.tvModeEnabled)
    }

    private var topActionStrip: some View {
        let isTV = coordinator.settings.tvModeEnabled

        return HStack(spacing: DesignTokens.space12) {
            MacGameBarLogoView(size: metrics.logoSizeStrip)

            Rectangle()
                .fill(DesignTokens.hairline)
                .frame(width: 1, height: isTV ? 36 : 28)

            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: isTV ? DesignTokens.space12 : DesignTokens.spaceS) {
                        ForEach(stripActions) { action in
                            stripButton(action)
                                .id(action.id)
                        }
                    }
                    .padding(.vertical, DesignTokens.spaceXS)
                    .padding(.horizontal, DesignTokens.spaceXS)
                }
                .onChange(of: coordinator.focusedNodeID) { _, newID in
                    guard let newID, coordinator.overlayPresentation == .ultraCompactStrip else { return }
                    withAnimation(.easeOut(duration: 0.16)) {
                        proxy.scrollTo(newID, anchor: .center)
                    }
                }
            }
            .frame(maxWidth: .infinity)

            Rectangle()
                .fill(DesignTokens.hairline)
                .frame(width: 1, height: isTV ? 36 : 28)

            compactTelemetryCluster
        }
        .padding(.horizontal, isTV ? DesignTokens.spaceL : DesignTokens.spaceM)
        .padding(.vertical, DesignTokens.space12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var stripActions: [StripActionModel] {
        var items: [StripActionModel] = []

        if let session = coordinator.activeSessions.first {
            items.append(
                StripActionModel(
                    id: ActiveSessionStripView.sessionNodeID(for: session.id),
                    title: LocalizedStringKey(session.title),
                    subtitle: "Live",
                    symbolName: symbolName(for: session.ecosystem),
                    tint: DesignTokens.accent,
                    isLiveSession: true
                )
            )
        }

        items.append(
            StripActionModel(
                id: NodeID.xboxCloud,
                title: "Cloud",
                subtitle: nil,
                symbolName: "cloud.fill",
                tint: DesignTokens.ecosystemXbox,
                isLiveSession: false
            )
        )

        items.append(
            StripActionModel(
                id: NodeID.xboxRemote,
                title: "Remote",
                subtitle: nil,
                symbolName: "tv.and.mediabox",
                tint: DesignTokens.ecosystemRemote,
                isLiveSession: false
            )
        )

        items.append(
            StripActionModel(
                id: NodeID.steamBigPicture,
                title: "Steam",
                subtitle: nil,
                symbolName: "gamecontroller.fill",
                tint: DesignTokens.ecosystemSteam,
                isLiveSession: false
            )
        )

        if let recentSteam = coordinator.continuePlayingItems.first(where: {
            $0.ecosystem == .steam && ($0.steamAppID ?? 0) > 0
        }) {
            items.append(
                StripActionModel(
                    id: CompactOverlayView.NodeID.continuePlayingNodeID(for: recentSteam),
                    title: LocalizedStringKey(recentSteam.title),
                    subtitle: "Recent",
                    symbolName: "play.fill",
                    tint: DesignTokens.ecosystemSteam,
                    isLiveSession: false
                )
            )
        }

        items.append(
            StripActionModel(
                id: NodeID.expandDashboard,
                title: "Dashboard",
                subtitle: nil,
                symbolName: "square.grid.2x2.fill",
                tint: DesignTokens.textSecondary,
                isLiveSession: false
            )
        )

        items.append(
            StripActionModel(
                id: NodeID.openSettings,
                title: nil,
                subtitle: nil,
                symbolName: "gearshape.fill",
                tint: DesignTokens.textSecondary,
                isLiveSession: false
            )
        )

        items.append(
            StripActionModel(
                id: NodeID.closeOverlay,
                title: nil,
                subtitle: nil,
                symbolName: "xmark",
                tint: DesignTokens.textSecondary,
                isLiveSession: false
            )
        )

        return items
    }

    private func stripButton(_ action: StripActionModel) -> some View {
        let isFocused = coordinator.focusedNodeID == action.id && !coordinator.activeModal.isPresented
        let isTV = coordinator.settings.tvModeEnabled

        return Button {
            coordinator.activateNodeFromPointer(action.id)
        } label: {
            HStack(spacing: DesignTokens.spaceS) {
                ZStack {
                    RoundedRectangle(cornerRadius: DesignTokens.radiusS, style: .continuous)
                        .fill(action.tint.opacity(isFocused ? 0.24 : 0.14))
                        .frame(width: metrics.stripIconBoxSize, height: metrics.stripIconBoxSize)

                    Image(systemName: action.symbolName)
                        .font(.system(size: metrics.stripIconFontSize, weight: .semibold))
                        .foregroundStyle(isFocused ? DesignTokens.textPrimary : action.tint)
                }

                if let title = action.title {
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: DesignTokens.spaceXS) {
                            if action.isLiveSession {
                                Circle()
                                    .fill(DesignTokens.accent)
                                    .frame(width: isTV ? 7 : 6, height: isTV ? 7 : 6)
                            }
                            Text(title)
                                .font(metrics.bodyFont.weight(.semibold))
                                .foregroundStyle(DesignTokens.textPrimary)
                                .lineLimit(1)
                        }

                        if let subtitle = action.subtitle {
                            Text(subtitle)
                                .font(.system(size: isTV ? 12 : 10, weight: .semibold))
                                .foregroundStyle(action.isLiveSession ? DesignTokens.accentBright : DesignTokens.textTertiary)
                                .lineLimit(1)
                        }
                    }
                }
            }
            .padding(.horizontal, action.title == nil ? DesignTokens.spaceS : DesignTokens.space12)
            .padding(.vertical, DesignTokens.spaceS)
            .frame(minHeight: metrics.stripTileMinHeight)
            .background(
                RoundedRectangle(cornerRadius: DesignTokens.radiusM, style: .continuous)
                    .fill(isFocused ? DesignTokens.surfaceElevated : DesignTokens.surface)
            )
        }
        .buttonStyle(.plain)
        .couchFocusRing(
            isFocused: isFocused,
            cornerRadius: DesignTokens.radiusM,
            accentColor: DesignTokens.accent,
            isTVMode: isTV
        )
    }

    private var compactTelemetryCluster: some View {
        let isTV = coordinator.settings.tvModeEnabled
        let audio = coordinator.systemAudioState

        return HStack(spacing: DesignTokens.space12) {
            if audio.isVolumeAvailable || audio.isMuted {
                HStack(spacing: DesignTokens.spaceXS) {
                    Image(systemName: audio.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.system(size: isTV ? 14 : 11, weight: .medium))
                        .foregroundStyle(audio.isMuted ? DesignTokens.semanticDanger : DesignTokens.textSecondary)
                    if !audio.isMuted {
                        Text("\(audio.volumePercent)%")
                            .font(metrics.captionFont.monospacedDigit())
                            .foregroundStyle(DesignTokens.textSecondary)
                    }
                }
            }

            if let controller = primaryController {
                HStack(spacing: DesignTokens.spaceXS) {
                    Circle()
                        .fill(DesignTokens.accent)
                        .frame(width: isTV ? 7 : 6, height: isTV ? 7 : 6)

                    if let percentage = controller.batteryPercentage {
                        Image(systemName: batterySymbol(for: controller, percentage: percentage))
                            .font(.system(size: isTV ? 14 : 12, weight: .medium))
                            .foregroundStyle(batteryColor(for: controller, percentage: percentage))
                        Text("\(percentage)%")
                            .font(metrics.captionFont.monospacedDigit())
                            .foregroundStyle(DesignTokens.textSecondary)
                    } else {
                        Text(controller.transport.displayLabel)
                            .font(metrics.microFont)
                            .foregroundStyle(DesignTokens.textSecondary)
                    }
                }
            } else {
                Image(systemName: "gamecontroller")
                    .font(.system(size: isTV ? 14 : 12, weight: .medium))
                    .foregroundStyle(DesignTokens.textTertiary)
            }

            if coordinator.isOverlayVisible {
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    Text(context.date, format: .dateTime.hour().minute())
                        .font(metrics.clockFont)
                        .foregroundStyle(DesignTokens.textPrimary)
                }
            }
        }
        .padding(.horizontal, DesignTokens.space12)
        .padding(.vertical, DesignTokens.spaceS)
        .background(
            Capsule(style: .continuous)
                .fill(DesignTokens.surface)
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(DesignTokens.hairline, lineWidth: 1)
        )
    }

    private var microPromptBar: some View {
        let isTV = coordinator.settings.tvModeEnabled

        return HStack(spacing: DesignTokens.spaceM) {
            HStack(spacing: DesignTokens.spaceXS) {
                XboxGlyphBadge(button: .dpad, isCompact: !isTV)
                Text("Navigate")
                    .font(metrics.captionFont)
                    .foregroundStyle(DesignTokens.textSecondary)
            }

            Rectangle()
                .fill(DesignTokens.hairline)
                .frame(width: 1, height: isTV ? 16 : 12)

            HStack(spacing: DesignTokens.spaceM) {
                ForEach(coordinator.activeGlyphPrompts) { prompt in
                    HStack(spacing: 6) {
                        XboxGlyphBadge(button: prompt.button, isCompact: !isTV)
                        Text(LocalizedStringKey(prompt.label))
                            .font(prompt.isEmphasized ? metrics.captionFont.weight(.semibold) : metrics.captionFont)
                            .foregroundStyle(prompt.isEmphasized ? DesignTokens.textPrimary : DesignTokens.textSecondary)
                            .lineLimit(1)
                    }
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, isTV ? DesignTokens.spaceL : DesignTokens.spaceM)
        .frame(height: metrics.stripPromptBarHeight)
        .frame(maxWidth: .infinity)
        .background(DesignTokens.surfaceSubtle.opacity(0.92))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(DesignTokens.hairline)
                .frame(height: 1)
        }
    }

    private func syncFocusGraph() {
        guard coordinator.overlayPresentation == .ultraCompactStrip else { return }
        coordinator.registerFocusGraph(
            Self.focusGraph(
                activeSessions: coordinator.activeSessions,
                continuePlayingItems: coordinator.continuePlayingItems
            ),
            preservingFocus: true
        )
    }

    private func symbolName(for ecosystem: GameEcosystem) -> String {
        switch ecosystem {
        case .steam:
            return "gamecontroller.fill"
        case .xboxCloud:
            return "cloud.fill"
        case .xboxRemotePlay:
            return "tv.and.mediabox"
        }
    }

    private var primaryController: ControllerSnapshot? {
        if let activeID = coordinator.activeControllerID,
           let match = coordinator.connectedControllers.first(where: { $0.id == activeID }) {
            return match
        }
        return coordinator.connectedControllers.first
    }

    private func batterySymbol(for snapshot: ControllerSnapshot, percentage: Int) -> String {
        if snapshot.batteryState == .charging {
            return "battery.100.bolt"
        }
        switch percentage {
        case 88...100: return "battery.100"
        case 63..<88: return "battery.75"
        case 38..<63: return "battery.50"
        case 13..<38: return "battery.25"
        default: return "battery.0"
        }
    }

    private func batteryColor(for snapshot: ControllerSnapshot, percentage: Int) -> Color {
        if snapshot.batteryState == .charging {
            return DesignTokens.accent
        }
        if percentage <= 20 {
            return DesignTokens.semanticWarning
        }
        return DesignTokens.textSecondary
    }
}
