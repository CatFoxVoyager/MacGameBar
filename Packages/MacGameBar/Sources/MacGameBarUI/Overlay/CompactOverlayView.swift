import SwiftUI
import MacGameBarCore
import MacGameBarMacOS

public struct CompactOverlayView: View {
    public enum NodeID {
        public static let activeSession: FocusNodeID = "action.test-modal"
        public static let closeOverlay: FocusNodeID = "action.close"
        public static let xboxCloud: FocusNodeID = "launcher.xbox-cloud"
        public static let xboxRemote: FocusNodeID = "launcher.xbox-remote"
        public static let steamBigPicture: FocusNodeID = "launcher.steam-big-picture"
        public static let steamLibrary: FocusNodeID = "launcher.steam-library"
    }

    private enum ZoneID {
        static let session = "zone.session"
        static let launchers = "zone.launchers"
    }

    private struct LauncherCardModel: Identifiable {
        let id: FocusNodeID
        let title: LocalizedStringKey
        let subtitle: LocalizedStringKey
        let symbolName: String
        let badge: LocalizedStringKey
        let tint: Color
    }

    private static let launcherCards: [LauncherCardModel] = [
        LauncherCardModel(
            id: NodeID.xboxCloud,
            title: "Xbox Cloud Gaming",
            subtitle: "Stream Xbox Game Pass titles in full screen (Phase 4)",
            symbolName: "cloud.fill",
            badge: "Xbox",
            tint: Color(red: 0.16, green: 0.84, blue: 0.48)
        ),
        LauncherCardModel(
            id: NodeID.xboxRemote,
            title: "Xbox Remote Play",
            subtitle: "Stream directly from your home Xbox console (Phase 4)",
            symbolName: "tv.and.mediabox",
            badge: "Console",
            tint: Color(red: 0.22, green: 0.78, blue: 0.62)
        ),
        LauncherCardModel(
            id: NodeID.steamBigPicture,
            title: "Steam Big Picture",
            subtitle: "Launch Steam 10-foot controller interface (Phase 3)",
            symbolName: "gamecontroller.fill",
            badge: "Steam",
            tint: Color(red: 0.30, green: 0.62, blue: 0.98)
        ),
        LauncherCardModel(
            id: NodeID.steamLibrary,
            title: "Installed Steam Games",
            subtitle: "Browse local and external Steam libraries (Phase 3)",
            symbolName: "square.grid.2x2.fill",
            badge: "Library",
            tint: Color(red: 0.46, green: 0.56, blue: 0.96)
        )
    ]

    public let coordinator: AgentCoordinator

    public init(coordinator: AgentCoordinator) {
        self.coordinator = coordinator
    }

    public static func defaultFocusGraph() -> FocusGraph {
        let sessionZone = FocusZone(
            id: ZoneID.session,
            title: "Active Session",
            layout: .horizontalStrip,
            nodes: [
                FocusNode(
                    id: NodeID.activeSession,
                    title: "Active Session",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Test Focus Trap", isEmphasized: true),
                        XboxGlyphPrompt(button: .x, label: "Details")
                    ]
                ),
                FocusNode(
                    id: NodeID.closeOverlay,
                    title: "Close Overlay",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Close Overlay", isEmphasized: true)
                    ]
                )
            ]
        )

        let launchersZone = FocusZone(
            id: ZoneID.launchers,
            title: "Quick Launchers",
            layout: .grid(columns: 2),
            nodes: [
                FocusNode(
                    id: NodeID.xboxCloud,
                    title: "Xbox Cloud Gaming",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Select", isEmphasized: true),
                        XboxGlyphPrompt(button: .x, label: "Inspect")
                    ]
                ),
                FocusNode(
                    id: NodeID.xboxRemote,
                    title: "Xbox Remote Play",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Select", isEmphasized: true),
                        XboxGlyphPrompt(button: .x, label: "Inspect")
                    ]
                ),
                FocusNode(
                    id: NodeID.steamBigPicture,
                    title: "Steam Big Picture",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Select", isEmphasized: true),
                        XboxGlyphPrompt(button: .x, label: "Inspect")
                    ]
                ),
                FocusNode(
                    id: NodeID.steamLibrary,
                    title: "Installed Steam Games",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Select", isEmphasized: true),
                        XboxGlyphPrompt(button: .x, label: "Inspect")
                    ]
                )
            ]
        )

        return FocusGraph(
            zones: [sessionZone, launchersZone],
            initialFocusID: NodeID.activeSession,
            defaultPrompts: [
                XboxGlyphPrompt(button: .a, label: "Select", isEmphasized: true)
            ]
        )
    }

    public var body: some View {
        ZStack {
            TranslucentSurfaceView(cornerRadius: 24)
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.black.opacity(0.32))

            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 14) {
                    headerBar
                    sectionTabsStrip
                    activeSessionZone
                    quickLaunchersZone
                }
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .padding(.bottom, 14)

                Spacer(minLength: 0)

                if let statusMessage = coordinator.overlayStatusMessage, !statusMessage.isEmpty {
                    statusToastStrip(message: statusMessage)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 10)
                }

                XboxGlyphPromptBar(prompts: coordinator.activeGlyphPrompts)
            }

            if case .confirmation(let modal) = coordinator.activeModal {
                OverlayConfirmationModalView(
                    modal: modal,
                    focusedNodeID: coordinator.focusedNodeID,
                    onSelectCancel: {
                        coordinator.cancelActiveModal()
                    },
                    onSelectConfirm: {
                        coordinator.confirmActiveModal()
                    }
                )
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
        }
        .preferredColorScheme(.dark)
        .onAppear {
            coordinator.registerFocusGraph(Self.defaultFocusGraph(), preservingFocus: true)
        }
    }

    private var headerBar: some View {
        HStack(spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "gamecontroller.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(CouchFocusRingModifier.defaultAccentColor)

                Text("MacGameBar")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.white)
            }

            Text(modeIndicatorLabel)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Color.white.opacity(0.92))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.14))
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                )

            Spacer(minLength: 12)

            controllerSummaryPill

            if coordinator.isOverlayVisible {
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    Text(context.date, format: .dateTime.hour().minute())
                        .font(.system(size: 16, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(Color.white.opacity(0.92))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color.white.opacity(0.10))
                        )
                }
            }
        }
    }

    private var controllerSummaryPill: some View {
        HStack(spacing: 8) {
            if let controller = primaryController {
                Circle()
                    .fill(CouchFocusRingModifier.defaultAccentColor)
                    .frame(width: 8, height: 8)

                Text(controller.name)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .lineLimit(1)

                Text(controller.transport.displayLabel)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color.white.opacity(0.86))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Color.white.opacity(0.14))
                    )

                if let percentage = controller.batteryPercentage {
                    HStack(spacing: 4) {
                        Image(systemName: batterySymbol(for: controller, percentage: percentage))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(batteryColor(for: controller, percentage: percentage))
                        Text("\(percentage)%")
                            .font(.system(size: 12, weight: .semibold).monospacedDigit())
                            .foregroundStyle(Color.white.opacity(0.86))
                    }
                }
            } else {
                Image(systemName: "gamecontroller")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.65))
                Text("No Controller")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.76))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(
            Capsule(style: .continuous)
                .fill(Color.white.opacity(0.10))
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
        )
    }

    private var sectionTabsStrip: some View {
        HStack(spacing: 10) {
            XboxGlyphBadge(button: .lb, isCompact: true)

            sectionTabPill(
                title: "Active Session",
                isActive: activeZoneID == ZoneID.session,
                action: {
                    coordinator.focusNode(NodeID.activeSession)
                }
            )

            sectionTabPill(
                title: "Quick Launchers",
                isActive: activeZoneID == ZoneID.launchers,
                action: {
                    coordinator.focusNode(NodeID.xboxCloud)
                }
            )

            XboxGlyphBadge(button: .rb, isCompact: true)

            Spacer(minLength: 0)
        }
    }

    private func sectionTabPill(
        title: LocalizedStringKey,
        isActive: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: isActive ? .bold : .semibold))
                .foregroundStyle(isActive ? Color.white : Color.white.opacity(0.68))
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(
                    Capsule(style: .continuous)
                        .fill(isActive ? Color.white.opacity(0.18) : Color.white.opacity(0.06))
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(
                            isActive ? CouchFocusRingModifier.defaultAccentColor.opacity(0.75) : Color.white.opacity(0.10),
                            lineWidth: 1
                        )
                )
        }
        .buttonStyle(.plain)
    }

    private var activeSessionZone: some View {
        HStack(spacing: 16) {
            let isSessionFocused = isNodeFocused(NodeID.activeSession)
            let isCloseFocused = isNodeFocused(NodeID.closeOverlay)

            Button {
                coordinator.activateNodeFromPointer(NodeID.activeSession)
            } label: {
                HStack(spacing: 16) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(CouchFocusRingModifier.defaultAccentColor.opacity(0.18))
                            .frame(width: 48, height: 48)
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundStyle(CouchFocusRingModifier.defaultAccentColor)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text("Active Session")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(Color.white)

                            Text("Ready")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(CouchFocusRingModifier.defaultAccentColor)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(CouchFocusRingModifier.defaultAccentColor.opacity(0.16))
                                )
                        }

                        Text("No game running. Press A to test focus-trapped confirmation or X for details.")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.76))
                            .lineLimit(2)
                    }

                    Spacer(minLength: 8)

                    HStack(spacing: 6) {
                        XboxGlyphBadge(button: .x, isCompact: true)
                        Text("Details")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color.white.opacity(0.86))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Color.white.opacity(0.10))
                    )
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, minHeight: 84, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(isSessionFocused ? Color.white.opacity(0.14) : Color.white.opacity(0.08))
                )
            }
            .buttonStyle(.plain)
            .couchFocusRing(isFocused: isSessionFocused, cornerRadius: 16)

            Button {
                coordinator.activateNodeFromPointer(NodeID.closeOverlay)
            } label: {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(Color.white.opacity(0.9))
                        Text("Close Overlay")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(Color.white)
                    }

                    Text("Return immediately to your active game or app.")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.74))
                        .lineLimit(2)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .frame(minWidth: 232, maxWidth: 232, minHeight: 84, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(isCloseFocused ? Color.white.opacity(0.14) : Color.white.opacity(0.08))
                )
            }
            .buttonStyle(.plain)
            .couchFocusRing(isFocused: isCloseFocused, cornerRadius: 16)
        }
    }

    private var quickLaunchersZone: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Quick Launchers")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Color.white.opacity(0.70))
                .textCase(.uppercase)

            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 16),
                    GridItem(.flexible(), spacing: 16)
                ],
                spacing: 16
            ) {
                ForEach(Self.launcherCards) { card in
                    launcherCardView(card)
                }
            }
        }
    }

    private func launcherCardView(_ card: LauncherCardModel) -> some View {
        let isFocused = isNodeFocused(card.id)

        return Button {
            coordinator.activateNodeFromPointer(card.id)
        } label: {
            HStack(alignment: .center, spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(card.tint.opacity(0.22))
                        .frame(width: 48, height: 48)
                    Image(systemName: card.symbolName)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(card.tint)
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(card.title)
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(Color.white)
                            .lineLimit(1)

                        Spacer(minLength: 4)

                        Text(card.badge)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(card.tint)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(card.tint.opacity(0.16))
                            )
                    }

                    Text(card.subtitle)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.76))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 92, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isFocused ? Color.white.opacity(0.15) : Color.white.opacity(0.08))
            )
        }
        .buttonStyle(.plain)
        .couchFocusRing(
            isFocused: isFocused,
            cornerRadius: 16,
            accentColor: card.tint
        )
    }

    private func statusToastStrip(message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(CouchFocusRingModifier.defaultAccentColor)

            Text(LocalizedStringKey(message))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.92))
                .lineLimit(1)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.10))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
        )
    }

    private func isNodeFocused(_ id: FocusNodeID) -> Bool {
        !coordinator.activeModal.isPresented && coordinator.focusedNodeID == id
    }

    private var activeZoneID: String {
        guard let focusedNodeID = coordinator.focusedNodeID else {
            return ZoneID.session
        }
        if focusedNodeID == NodeID.activeSession || focusedNodeID == NodeID.closeOverlay {
            return ZoneID.session
        }
        if focusedNodeID == NodeID.xboxCloud
            || focusedNodeID == NodeID.xboxRemote
            || focusedNodeID == NodeID.steamBigPicture
            || focusedNodeID == NodeID.steamLibrary {
            return ZoneID.launchers
        }
        return ZoneID.session
    }

    private var modeIndicatorLabel: LocalizedStringKey {
        switch coordinator.overlayPresentation {
        case .fullScreenHub:
            return "Expanded Hub"
        case .compactBar, .hidden:
            return "Compact Bar"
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
        case 88...100:
            return "battery.100"
        case 63..<88:
            return "battery.75"
        case 38..<63:
            return "battery.50"
        case 13..<38:
            return "battery.25"
        default:
            return "battery.0"
        }
    }

    private func batteryColor(for snapshot: ControllerSnapshot, percentage: Int) -> Color {
        if snapshot.batteryState == .charging {
            return CouchFocusRingModifier.defaultAccentColor
        }
        if percentage <= 20 {
            return .orange
        }
        return Color.white.opacity(0.82)
    }
}
