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
        public static let expandHub: FocusNodeID = "action.expand-hub"
        public static let steamLibrary: FocusNodeID = "launcher.steam-library"
        public static let steamEmptyRescan: FocusNodeID = "steam.empty-rescan"

        public static func steamGameNodeID(appID: Int) -> FocusNodeID {
            FocusNodeID(rawValue: "steam.game.\(appID)")
        }

        public static func continuePlayingNodeID(for item: GameCatalogItem) -> FocusNodeID {
            FocusNodeID(rawValue: "continue.\(item.id)")
        }
    }

    private enum ZoneID {
        static let session = "zone.session"
        static let launchers = "zone.launchers"
        static let continuePlaying = "zone.continue-playing"
    }

    private struct LauncherCardModel: Identifiable {
        let id: FocusNodeID
        let title: LocalizedStringKey
        let subtitle: LocalizedStringKey
        let symbolName: String
        let badge: LocalizedStringKey
        let tint: Color
        let isPrimary: Bool
    }

    public let coordinator: AgentCoordinator

    public init(coordinator: AgentCoordinator) {
        self.coordinator = coordinator
    }

    public static func defaultFocusGraph(
        activeSessions: [ActiveGameSession] = [],
        continuePlayingItems: [GameCatalogItem] = []
    ) -> FocusGraph {
        let sessionLeadingNodes: [FocusNode]
        if activeSessions.isEmpty {
            sessionLeadingNodes = [
                FocusNode(
                    id: NodeID.activeSession,
                    title: "Active Session",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Test Focus Trap", isEmphasized: true),
                        XboxGlyphPrompt(button: .x, label: "Details")
                    ]
                )
            ]
        } else {
            sessionLeadingNodes = activeSessions.map { session in
                FocusNode(
                    id: ActiveSessionStripView.sessionNodeID(for: session.id),
                    title: session.title,
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Switch / Resume", isEmphasized: true),
                        XboxGlyphPrompt(button: .x, label: "Quit")
                    ]
                )
            }
        }

        let closeNode = FocusNode(
            id: NodeID.closeOverlay,
            title: "Close Overlay",
            isEnabled: true,
            contextualPrompts: [
                XboxGlyphPrompt(button: .a, label: "Close Overlay", isEmphasized: true)
            ]
        )

        let sessionZone = FocusZone(
            id: ZoneID.session,
            title: "Active Sessions",
            layout: .horizontalStrip,
            nodes: sessionLeadingNodes + [closeNode]
        )

        let launchersZone = FocusZone(
            id: ZoneID.launchers,
            title: "Quick Shortcuts",
            layout: .grid(columns: 2),
            nodes: [
                FocusNode(
                    id: NodeID.xboxCloud,
                    title: "Xbox Cloud Gaming",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Launch Cloud Gaming", isEmphasized: true),
                        XboxGlyphPrompt(button: .x, label: "Runtime Info")
                    ]
                ),
                FocusNode(
                    id: NodeID.xboxRemote,
                    title: "Xbox Remote Play",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Launch Remote Play", isEmphasized: true),
                        XboxGlyphPrompt(button: .x, label: "Check Network")
                    ]
                ),
                FocusNode(
                    id: NodeID.steamBigPicture,
                    title: "Steam Big Picture",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Launch Big Picture", isEmphasized: true),
                        XboxGlyphPrompt(button: .x, label: "Rescan Steam")
                    ]
                ),
                FocusNode(
                    id: NodeID.expandHub,
                    title: "Full-Screen Hub",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Expand Hub", isEmphasized: true)
                    ]
                )
            ]
        )

        let continueNodes: [FocusNode] = continuePlayingItems.map { item in
            FocusNode(
                id: NodeID.continuePlayingNodeID(for: item),
                title: item.title,
                isEnabled: true,
                contextualPrompts: [
                    XboxGlyphPrompt(button: .a, label: "Launch", isEmphasized: true),
                    XboxGlyphPrompt(button: .x, label: secondaryPromptLabel(for: item.ecosystem))
                ]
            )
        }

        let resolvedContinueNodes: [FocusNode] = continueNodes.isEmpty
            ? [
                FocusNode(
                    id: NodeID.steamEmptyRescan,
                    title: "Rescan Steam Library",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Rescan Library", isEmphasized: true),
                        XboxGlyphPrompt(button: .x, label: "Rescan")
                    ]
                )
            ]
            : continueNodes

        let continuePlayingZone = FocusZone(
            id: ZoneID.continuePlaying,
            title: "Continue Playing",
            layout: .horizontalStrip,
            nodes: resolvedContinueNodes
        )

        return FocusGraph(
            zones: [sessionZone, launchersZone, continuePlayingZone],
            initialFocusID: sessionLeadingNodes.first?.id ?? NodeID.activeSession,
            defaultPrompts: [
                XboxGlyphPrompt(button: .a, label: "Select", isEmphasized: true)
            ]
        )
    }

    public static func defaultFocusGraph(steamGames: [GameCatalogItem]) -> FocusGraph {
        let unified = UnifiedLibraryService.continuePlayingItems(
            steamGames: steamGames,
            lastXboxLaunchTimestamps: [:]
        )
        return defaultFocusGraph(activeSessions: [], continuePlayingItems: unified)
    }

    public var body: some View {
        ZStack {
            TranslucentSurfaceView(cornerRadius: DesignTokens.radiusXL)
            RoundedRectangle(cornerRadius: DesignTokens.radiusXL, style: .continuous)
                .fill(DesignTokens.canvasOverlayTint)
            RoundedRectangle(cornerRadius: DesignTokens.radiusXL, style: .continuous)
                .fill(
                    RadialGradient(
                        colors: [
                            DesignTokens.accent.opacity(0.07),
                            Color.clear
                        ],
                        center: .topLeading,
                        startRadius: 20,
                        endRadius: 520
                    )
                )

            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: DesignTokens.spaceM) {
                    headerBar
                    sectionTabsStrip
                    activeSessionZone
                    quickLaunchersZone
                    continuePlayingZone
                }
                .padding(.horizontal, DesignTokens.spaceL)
                .padding(.top, DesignTokens.spaceL)
                .padding(.bottom, DesignTokens.space12)

                Spacer(minLength: 0)

                if let statusMessage = coordinator.overlayStatusMessage, !statusMessage.isEmpty {
                    statusToastStrip(message: statusMessage)
                        .padding(.horizontal, DesignTokens.spaceL)
                        .padding(.bottom, DesignTokens.spaceS)
                }

                XboxGlyphPromptBar(
                    prompts: coordinator.activeGlyphPrompts,
                    isTVMode: coordinator.settings.tvModeEnabled
                )
            }

            if case .launching(let targetTitle, let detailMessage, let isColdStart) = coordinator.launchProgress {
                launchProgressOverlayBanner(
                    targetTitle: targetTitle,
                    detailMessage: detailMessage,
                    isColdStart: isColdStart
                )
                .transition(.opacity)
            }

            if isShowingRemotePlayDiagnosticBanner {
                RemotePlayDiagnosticBannerView(
                    state: coordinator.remotePlayDiagnosticState,
                    focusedNodeID: coordinator.activeModal.isPresented ? nil : coordinator.focusedNodeID,
                    onRetry: {
                        coordinator.retryRemotePlayLaunch()
                    },
                    onLaunchAnyway: {
                        coordinator.dismissRemotePlayDiagnostic()
                        coordinator.launchXboxStream(.remotePlay, bypassRemotePlayProbe: true)
                    },
                    onOpenLocalNetworkSettings: {
                        coordinator.openLocalNetworkSettings()
                    },
                    onDismiss: {
                        coordinator.dismissRemotePlayDiagnostic()
                    }
                )
                .transition(.opacity)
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
        .animation(.easeInOut(duration: 0.18), value: coordinator.launchProgress.isLaunching)
        .animation(.easeInOut(duration: 0.18), value: isShowingRemotePlayDiagnosticBanner)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.radiusXL, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: DesignTokens.radiusXL, style: .continuous)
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
        .onChange(of: coordinator.lastXboxLaunchTimestamps) { _, _ in
            syncFocusGraph()
        }
        .onChange(of: coordinator.steamBigPictureLastPlayed) { _, _ in
            syncFocusGraph()
        }
        .onChange(of: coordinator.remotePlayDiagnosticState) { _, _ in
            syncFocusGraph()
        }
        .onChange(of: coordinator.launchProgress.isLaunching) { _, _ in
            syncFocusGraph()
        }
    }

    private var launcherCards: [LauncherCardModel] {
        let gameCount = visibleSteamGames.count
        let resolvedBackendLabel = coordinator.resolvedXboxBackend.resolved.shortLabel
        let resolvedBadgeLabel = compactXboxBackendBadgeLabel

        let isCloudActive = coordinator.activeXboxStream?.mode == .cloudGaming
        let xboxCloudSubtitle: LocalizedStringKey = isCloudActive
            ? "Active stream — press A to relaunch"
            : "Stream Xbox Game Pass full screen via \(resolvedBackendLabel)"
        let xboxCloudBadge: LocalizedStringKey = isCloudActive
            ? "Active"
            : LocalizedStringKey(resolvedBadgeLabel)

        let isRemoteActive = coordinator.activeXboxStream?.mode == .remotePlay
        let xboxRemoteSubtitle: LocalizedStringKey
        if isRemoteActive {
            xboxRemoteSubtitle = "Active stream — press A to relaunch"
        } else if coordinator.remotePlayDiagnosticState.isActiveBanner {
            xboxRemoteSubtitle = LocalizedStringKey(coordinator.remotePlayDiagnosticState.headline)
        } else {
            xboxRemoteSubtitle = "Stream your home Xbox console via \(resolvedBackendLabel)"
        }
        let xboxRemoteBadge: LocalizedStringKey = isRemoteActive
            ? "Active"
            : LocalizedStringKey(resolvedBadgeLabel)

        let steamBigPictureBadge: LocalizedStringKey = coordinator.isSteamInstalled ? "Ready" : "Not Found"

        let expandHubSubtitle: LocalizedStringKey
        if coordinator.isScanningSteamLibrary {
            expandHubSubtitle = "Scanning Steam libraries..."
        } else if gameCount == 1 {
            expandHubSubtitle = "Browse 1 Steam game & Xbox Play in 10-foot grid"
        } else if gameCount > 1 {
            expandHubSubtitle = "Browse \(gameCount) Steam games & Xbox Play in 10-foot grid"
        } else {
            expandHubSubtitle = "Open 10-foot Library Hub for Steam, Xbox & Active Sessions"
        }

        let hubTotalCount = coordinator.hubCatalogItems(for: .continuePlaying).count
        let expandHubBadge: LocalizedStringKey = hubTotalCount > 0 ? "\(hubTotalCount) Items" : "Hub"

        return [
            LauncherCardModel(
                id: NodeID.xboxCloud,
                title: "Xbox Cloud Gaming",
                subtitle: xboxCloudSubtitle,
                symbolName: "cloud.fill",
                badge: xboxCloudBadge,
                tint: DesignTokens.ecosystemXbox,
                isPrimary: true
            ),
            LauncherCardModel(
                id: NodeID.xboxRemote,
                title: "Xbox Remote Play",
                subtitle: xboxRemoteSubtitle,
                symbolName: "tv.and.mediabox",
                badge: xboxRemoteBadge,
                tint: DesignTokens.ecosystemRemote,
                isPrimary: true
            ),
            LauncherCardModel(
                id: NodeID.steamBigPicture,
                title: "Steam Big Picture",
                subtitle: "Launch or focus Steam 10-foot interface",
                symbolName: "gamecontroller.fill",
                badge: steamBigPictureBadge,
                tint: DesignTokens.ecosystemSteam,
                isPrimary: false
            ),
            LauncherCardModel(
                id: NodeID.expandHub,
                title: "Full-Screen Hub",
                subtitle: expandHubSubtitle,
                symbolName: "square.grid.2x2.fill",
                badge: expandHubBadge,
                tint: DesignTokens.ecosystemHub,
                isPrimary: false
            )
        ]
    }

    private var visibleSteamGames: [GameCatalogItem] {
        coordinator.steamGames.filter { ($0.steamAppID ?? 0) > 0 }
    }

    private var firstSessionZoneNodeID: FocusNodeID {
        if let firstSession = coordinator.activeSessions.first {
            return ActiveSessionStripView.sessionNodeID(for: firstSession.id)
        }
        return NodeID.activeSession
    }

    private var firstContinuePlayingNodeID: FocusNodeID {
        if let firstItem = coordinator.continuePlayingItems.first {
            return NodeID.continuePlayingNodeID(for: firstItem)
        }
        return NodeID.steamEmptyRescan
    }

    private var metrics: DesignMetrics {
        DesignMetrics(isTVMode: coordinator.settings.tvModeEnabled)
    }

    private var headerBar: some View {
        let activeCount = coordinator.activeSessions.count

        return HStack(spacing: DesignTokens.spaceM) {
            HStack(spacing: DesignTokens.space12) {
                MacGameBarLogoView(size: metrics.logoSizeCompact)

                Text("MacGameBar")
                    .font(metrics.titleFont)
                    .foregroundStyle(DesignTokens.textPrimary)

                Text("·")
                    .font(metrics.headingFont)
                    .foregroundStyle(DesignTokens.textTertiary)

                Text(coordinator.settings.tvModeEnabled ? "TV Dashboard" : modeIndicatorLabel)
                    .font(metrics.bodyFont)
                    .foregroundStyle(DesignTokens.textSecondary)

                if activeCount > 0 {
                    Button {
                        coordinator.focusNode(firstSessionZoneNodeID)
                    } label: {
                        HStack(spacing: DesignTokens.spaceXS) {
                            Circle()
                                .fill(DesignTokens.accent)
                                .frame(width: 6, height: 6)
                            Text("\(activeCount) Active")
                                .font(DesignTokens.microFont)
                                .foregroundStyle(DesignTokens.accentBright)
                        }
                        .padding(.horizontal, DesignTokens.spaceS)
                        .padding(.vertical, DesignTokens.spaceXS)
                        .background(
                            Capsule(style: .continuous)
                                .fill(DesignTokens.accentMuted)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            Spacer(minLength: DesignTokens.spaceM)

            unifiedTelemetryCapsule
        }
    }

    private var unifiedTelemetryCapsule: some View {
        HStack(spacing: DesignTokens.space12) {
            if let controller = primaryController {
                HStack(spacing: DesignTokens.spaceS) {
                    Circle()
                        .fill(DesignTokens.accent)
                        .frame(width: 7, height: 7)

                    Text(controller.name)
                        .font(DesignTokens.bodyFont)
                        .foregroundStyle(DesignTokens.textPrimary)
                        .lineLimit(1)

                    Text(controller.transport.displayLabel)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(DesignTokens.textSecondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule(style: .continuous)
                                .fill(DesignTokens.surfaceElevated)
                        )

                    if let percentage = controller.batteryPercentage {
                        HStack(spacing: DesignTokens.spaceXS) {
                            Image(systemName: batterySymbol(for: controller, percentage: percentage))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(batteryColor(for: controller, percentage: percentage))
                            Text("\(percentage)%")
                                .font(DesignTokens.captionFont.monospacedDigit())
                                .foregroundStyle(DesignTokens.textSecondary)
                        }
                    }
                }
            } else {
                HStack(spacing: DesignTokens.spaceS) {
                    Image(systemName: "gamecontroller")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(DesignTokens.textTertiary)
                    Text("No Controller")
                        .font(DesignTokens.captionFont)
                        .foregroundStyle(DesignTokens.textSecondary)
                }
            }

            if coordinator.isOverlayVisible {
                Rectangle()
                    .fill(DesignTokens.hairline)
                    .frame(width: 1, height: 14)

                TimelineView(.periodic(from: .now, by: 30)) { context in
                    Text(context.date, format: .dateTime.hour().minute())
                        .font(DesignTokens.clockCompactFont)
                        .foregroundStyle(DesignTokens.textPrimary)
                }
            }
        }
        .padding(.horizontal, DesignTokens.spaceM)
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

    private var sectionTabsStrip: some View {
        let activeCount = coordinator.activeSessions.count
        let continueCount = coordinator.continuePlayingItems.count

        return HStack(spacing: DesignTokens.spaceS) {
            XboxGlyphBadge(button: .lb, isCompact: true)

            sectionTabPill(
                title: "Active Sessions",
                countBadge: activeCount > 0 ? activeCount : nil,
                isActive: activeZoneID == ZoneID.session,
                action: {
                    coordinator.focusNode(firstSessionZoneNodeID)
                }
            )

            sectionTabPill(
                title: "Quick Launch",
                countBadge: nil,
                isActive: activeZoneID == ZoneID.launchers,
                action: {
                    coordinator.focusNode(NodeID.xboxCloud)
                }
            )

            sectionTabPill(
                title: "Continue Playing",
                countBadge: continueCount > 0 ? continueCount : nil,
                isActive: activeZoneID == ZoneID.continuePlaying,
                action: {
                    coordinator.focusNode(firstContinuePlayingNodeID)
                }
            )

            XboxGlyphBadge(button: .rb, isCompact: true)

            Spacer(minLength: 0)
        }
    }

    private func sectionTabPill(
        title: LocalizedStringKey,
        countBadge: Int?,
        isActive: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: DesignTokens.spaceS) {
                Text(title)
                    .font(DesignTokens.captionFont.weight(isActive ? .semibold : .medium))
                    .foregroundStyle(isActive ? DesignTokens.textPrimary : DesignTokens.textSecondary)

                if let countBadge {
                    Text("\(countBadge)")
                        .font(DesignTokens.microFont.monospacedDigit())
                        .foregroundStyle(isActive ? DesignTokens.textPrimary : DesignTokens.textSecondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(
                            Capsule(style: .continuous)
                                .fill(isActive ? DesignTokens.accent.opacity(0.32) : DesignTokens.surfaceElevated)
                        )
                }
            }
            .padding(.horizontal, DesignTokens.space12)
            .padding(.vertical, 6)
            .background(
                Capsule(style: .continuous)
                    .fill(isActive ? DesignTokens.surfaceElevated : Color.clear)
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(
                        isActive ? DesignTokens.accentBorder : DesignTokens.hairline,
                        lineWidth: 1
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private var activeSessionZone: some View {
        let isCloseFocused = isNodeFocused(NodeID.closeOverlay)

        return HStack(spacing: DesignTokens.spaceM) {
            ActiveSessionStripView(
                sessions: coordinator.activeSessions,
                focusedNodeID: effectiveFocusedNodeID,
                isCompact: true,
                livePreviewProvider: { ecosystem in
                    coordinator.livePreviewImage(for: ecosystem)
                },
                onResume: { session in
                    coordinator.focusActiveSession(session)
                },
                onQuit: { session in
                    coordinator.requestQuitActiveSession(session)
                },
                onSelectIdle: {
                    coordinator.activateNodeFromPointer(NodeID.activeSession)
                }
            )
            .frame(maxWidth: .infinity)

            Button {
                coordinator.activateNodeFromPointer(NodeID.closeOverlay)
            } label: {
                VStack(alignment: .leading, spacing: DesignTokens.spaceXS) {
                    HStack(spacing: DesignTokens.spaceS) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(DesignTokens.textSecondary)
                        Text("Close Overlay")
                            .font(DesignTokens.subheadingFont)
                            .foregroundStyle(DesignTokens.textPrimary)
                            .lineLimit(1)
                    }

                    Text("Return to current app")
                        .font(DesignTokens.captionFont)
                        .foregroundStyle(DesignTokens.textSecondary)
                        .lineLimit(1)
                }
                .padding(.horizontal, DesignTokens.spaceM)
                .padding(.vertical, DesignTokens.space12)
                .frame(minWidth: 200, maxWidth: 200, minHeight: 72, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: DesignTokens.radiusL, style: .continuous)
                        .fill(isCloseFocused ? DesignTokens.surfaceElevated : DesignTokens.surface)
                )
            }
            .buttonStyle(.plain)
            .couchFocusRing(isFocused: isCloseFocused, cornerRadius: DesignTokens.radiusL)
        }
    }

    private var quickLaunchersZone: some View {
        let cards = launcherCards
        let primaryCards = cards.filter { $0.isPrimary }
        let secondaryCards = cards.filter { !$0.isPrimary }

        return VStack(alignment: .leading, spacing: DesignTokens.space12) {
            Text("Quick Launch")
                .font(DesignTokens.microFont)
                .tracking(0.8)
                .foregroundStyle(DesignTokens.textTertiary)
                .textCase(.uppercase)

            // Asymmetric hierarchy: larger Hero Play cards on row 1, sleeker Utility cards on row 2
            HStack(spacing: DesignTokens.spaceM) {
                ForEach(primaryCards) { card in
                    launcherCardView(card)
                }
            }

            HStack(spacing: DesignTokens.spaceM) {
                ForEach(secondaryCards) { card in
                    launcherCardView(card)
                }
            }
        }
    }

    private func launcherCardView(_ card: LauncherCardModel) -> some View {
        let isFocused = isNodeFocused(card.id)
        let isTV = coordinator.settings.tvModeEnabled
        let cardHeight: CGFloat = card.isPrimary ? (isTV ? 98 : 84) : (isTV ? 74 : 64)
        let iconSize: CGFloat = card.isPrimary ? (isTV ? 50 : 44) : (isTV ? 42 : 36)
        let livePreview: NSImage? = {
            if card.id == NodeID.xboxCloud {
                return coordinator.livePreviewImage(for: .cloudGaming)
            }
            if card.id == NodeID.xboxRemote {
                return coordinator.livePreviewImage(for: .remotePlay)
            }
            return nil
        }()

        return Button {
            coordinator.activateNodeFromPointer(card.id)
        } label: {
            HStack(alignment: .center, spacing: DesignTokens.space12) {
                if let livePreview {
                    Image(nsImage: livePreview)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: isTV ? 96 : 82, height: iconSize)
                        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.radiusS, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: DesignTokens.radiusS, style: .continuous)
                                .strokeBorder(DesignTokens.accentBorder, lineWidth: 1)
                        )
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: DesignTokens.radiusM, style: .continuous)
                            .fill(card.tint.opacity(card.isPrimary ? 0.18 : 0.12))
                            .frame(width: iconSize, height: iconSize)
                        Image(systemName: card.symbolName)
                            .font(.system(size: card.isPrimary ? (isTV ? 24 : 20) : (isTV ? 19 : 16), weight: .semibold))
                            .foregroundStyle(card.tint)
                    }
                }

                VStack(alignment: .leading, spacing: DesignTokens.spaceXS) {
                    HStack(spacing: DesignTokens.spaceS) {
                        Text(card.title)
                            .font(card.isPrimary ? metrics.headingFont : metrics.subheadingFont)
                            .foregroundStyle(DesignTokens.textPrimary)
                            .lineLimit(1)

                        Spacer(minLength: DesignTokens.spaceXS)

                        Text(livePreview != nil ? LocalizedStringKey("LIVE") : card.badge)
                            .font(metrics.microFont)
                            .foregroundStyle(card.isPrimary ? DesignTokens.accentBright : DesignTokens.textSecondary)
                            .padding(.horizontal, DesignTokens.spaceS)
                            .padding(.vertical, 2)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(card.isPrimary ? DesignTokens.accentMuted : DesignTokens.canvasBase.opacity(0.60))
                            )
                    }

                    Text(card.subtitle)
                        .font(metrics.captionFont)
                        .foregroundStyle(livePreview != nil ? DesignTokens.textPrimary.opacity(0.84) : DesignTokens.textSecondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, DesignTokens.spaceM)
            .padding(.vertical, card.isPrimary ? DesignTokens.space12 : DesignTokens.spaceS)
            .frame(maxWidth: .infinity, minHeight: cardHeight, alignment: .leading)
            .background {
                ZStack {
                    if let livePreview {
                        Image(nsImage: livePreview)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(maxWidth: .infinity, minHeight: cardHeight, maxHeight: cardHeight)
                            .clipped()
                            .overlay(
                                LinearGradient(
                                    colors: [
                                        DesignTokens.canvasBase.opacity(isFocused ? 0.62 : 0.72),
                                        DesignTokens.canvasBase.opacity(isFocused ? 0.78 : 0.86)
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                    } else {
                        RoundedRectangle(cornerRadius: DesignTokens.radiusL, style: .continuous)
                            .fill(isFocused ? DesignTokens.surfaceElevated : DesignTokens.surface)

                        if card.isPrimary {
                            RoundedRectangle(cornerRadius: DesignTokens.radiusL, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            card.tint.opacity(isFocused ? 0.14 : 0.06),
                                            Color.clear
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.radiusL, style: .continuous))
            }
        }
        .buttonStyle(.plain)
        .couchFocusRing(
            isFocused: isFocused,
            cornerRadius: DesignTokens.radiusL,
            accentColor: DesignTokens.accent,
            isTVMode: isTV
        )
    }

    private var continuePlayingZone: some View {
        let items = coordinator.continuePlayingItems

        return VStack(alignment: .leading, spacing: DesignTokens.spaceS) {
            HStack(spacing: DesignTokens.space12) {
                Text("Continue Playing")
                    .font(DesignTokens.microFont)
                    .tracking(0.8)
                    .foregroundStyle(DesignTokens.textTertiary)
                    .textCase(.uppercase)

                if coordinator.isScanningSteamLibrary {
                    HStack(spacing: DesignTokens.spaceS) {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.72)
                        Text("Scanning...")
                            .font(DesignTokens.captionFont)
                            .foregroundStyle(DesignTokens.textSecondary)
                    }
                } else if !items.isEmpty {
                    Text(items.count == 1 ? "1 Ready" : "\(items.count) Ready")
                        .font(DesignTokens.microFont)
                        .foregroundStyle(DesignTokens.textSecondary)
                }

                Spacer(minLength: DesignTokens.spaceS)

                Button {
                    coordinator.setOverlayPresentation(.fullScreenHub)
                } label: {
                    HStack(spacing: DesignTokens.spaceS) {
                        XboxGlyphBadge(button: .y, isCompact: true)
                        Text("Expand Hub")
                            .font(DesignTokens.captionFont.weight(.semibold))
                            .foregroundStyle(DesignTokens.textPrimary)
                    }
                    .padding(.horizontal, DesignTokens.space12)
                    .padding(.vertical, DesignTokens.spaceXS)
                    .background(
                        Capsule(style: .continuous)
                            .fill(DesignTokens.surface)
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(DesignTokens.hairline, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)

                Button {
                    coordinator.refreshSteamLibrary(showStatusToast: true)
                } label: {
                    HStack(spacing: DesignTokens.spaceS) {
                        XboxGlyphBadge(button: .x, isCompact: true)
                        Text("Rescan")
                            .font(DesignTokens.captionFont.weight(.semibold))
                            .foregroundStyle(DesignTokens.textSecondary)
                    }
                    .padding(.horizontal, DesignTokens.space12)
                    .padding(.vertical, DesignTokens.spaceXS)
                    .background(
                        Capsule(style: .continuous)
                            .fill(DesignTokens.surface)
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(DesignTokens.hairline, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }

            if items.isEmpty {
                steamEmptyStateCard
            } else {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: DesignTokens.spaceM) {
                            ForEach(items) { item in
                                let nodeID = NodeID.continuePlayingNodeID(for: item)
                                GameCoverCardView(
                                    game: item,
                                    artworkCache: coordinator.artworkCache,
                                    isFocused: isNodeFocused(nodeID),
                                    cardWidth: metrics.compactCardWidth,
                                    cardHeight: metrics.compactCardHeight,
                                    subtitleBadge: subtitleBadge(for: item),
                                    isTVMode: coordinator.settings.tvModeEnabled,
                                    livePreviewImage: coordinator.livePreviewImage(for: item.ecosystem),
                                    onActivate: {
                                        coordinator.activateNodeFromPointer(nodeID)
                                    }
                                )
                                .id(nodeID)
                            }
                        }
                        .padding(.vertical, DesignTokens.spaceS)
                        .padding(.horizontal, DesignTokens.spaceXS)
                    }
                    .onChange(of: coordinator.focusedNodeID) { _, newFocusedID in
                        guard let focusedID = newFocusedID,
                              focusedID.rawValue.hasPrefix("continue.")
                        else {
                            return
                        }
                        withAnimation(.easeOut(duration: 0.18)) {
                            proxy.scrollTo(focusedID, anchor: .center)
                        }
                    }
                }
            }
        }
    }

    private var steamEmptyStateCard: some View {
        let isFocused = isNodeFocused(NodeID.steamEmptyRescan)
        let symbolName = coordinator.isSteamInstalled
            ? "externaldrive.badge.questionmark"
            : "gamecontroller"
        let subtitle: LocalizedStringKey = coordinator.isSteamInstalled
            ? "Install games in Steam on internal or external drives, then press A or X to rescan."
            : "Install Steam in /Applications to discover local and external Steam game libraries."

        return Button {
            coordinator.activateNodeFromPointer(NodeID.steamEmptyRescan)
        } label: {
            HStack(spacing: 16) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(GameCoverCardView.steamAccentColor.opacity(0.20))
                        .frame(width: 52, height: 52)
                    Image(systemName: symbolName)
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(GameCoverCardView.steamAccentColor)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("No Installed Steam Games Found")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Color.white)

                    Text(subtitle)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.76))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 12)

                HStack(spacing: 8) {
                    if coordinator.isScanningSteamLibrary {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.8)
                    } else {
                        XboxGlyphBadge(button: .a, isCompact: true)
                    }
                    Text("Rescan Library")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color.white)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    Capsule(style: .continuous)
                        .fill(GameCoverCardView.steamAccentColor.opacity(isFocused ? 0.36 : 0.22))
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(GameCoverCardView.steamAccentColor.opacity(0.65), lineWidth: 1)
                )
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isFocused ? Color.white.opacity(0.14) : Color.white.opacity(0.07))
            )
        }
        .buttonStyle(.plain)
        .couchFocusRing(
            isFocused: isFocused,
            cornerRadius: 16,
            accentColor: GameCoverCardView.steamAccentColor
        )
        .padding(.vertical, 6)
    }

    private func launchProgressOverlayBanner(
        targetTitle: String,
        detailMessage: String,
        isColdStart: Bool
    ) -> some View {
        let isXboxRemotePlay = targetTitle == XboxStreamMode.remotePlay.displayName
        let isXboxCloudGaming = targetTitle == XboxStreamMode.cloudGaming.displayName
        let isXboxLaunch = isXboxRemotePlay || isXboxCloudGaming
        let accentColor = isXboxLaunch
            ? CouchFocusRingModifier.defaultAccentColor
            : GameCoverCardView.steamAccentColor

        let subtitle: LocalizedStringKey
        if isXboxRemotePlay {
            subtitle = "Waking Xbox console and opening stream..."
        } else if isXboxCloudGaming {
            subtitle = "Preparing full-screen controller stream..."
        } else if isColdStart {
            subtitle = "Waiting for Steam to start and take focus..."
        } else {
            subtitle = "Handing focus to \(targetTitle)..."
        }

        return ZStack {
            Color.black.opacity(0.58)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                ProgressView()
                    .controlSize(.large)
                    .tint(accentColor)

                Text(LocalizedStringKey(targetTitle))
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(accentColor)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(
                        Capsule(style: .continuous)
                            .fill(accentColor.opacity(0.18))
                    )
                    .lineLimit(1)

                Text(LocalizedStringKey(detailMessage))
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Color.white)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)

                Text(subtitle)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.80))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 26)
            .frame(maxWidth: 460)
            .background {
                ZStack {
                    TranslucentSurfaceView(cornerRadius: 20)
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Color.black.opacity(0.62))
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(accentColor.opacity(0.45), lineWidth: 1.2)
            }
            .shadow(color: Color.black.opacity(0.55), radius: 28, x: 0, y: 12)
        }
        .accessibilityElement(children: .combine)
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
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.10))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
        )
    }

    private var isShowingRemotePlayDiagnosticBanner: Bool {
        coordinator.remotePlayDiagnosticState.isActiveBanner && !coordinator.launchProgress.isLaunching
    }

    private func syncFocusGraph() {
        guard coordinator.overlayPresentation == .compactBar else { return }

        if isShowingRemotePlayDiagnosticBanner {
            coordinator.registerFocusGraph(
                RemotePlayDiagnosticBannerView.focusGraph(for: coordinator.remotePlayDiagnosticState),
                preservingFocus: false
            )
        } else {
            coordinator.registerFocusGraph(
                Self.defaultFocusGraph(
                    activeSessions: coordinator.activeSessions,
                    continuePlayingItems: coordinator.continuePlayingItems
                ),
                preservingFocus: true
            )
        }
    }

    private func subtitleBadge(for item: GameCatalogItem) -> String? {
        switch item.ecosystem {
        case .xboxCloud:
            return coordinator.activeXboxStream?.mode == .cloudGaming
                ? "Live"
                : compactXboxBackendBadgeLabel
        case .xboxRemotePlay:
            return coordinator.activeXboxStream?.mode == .remotePlay
                ? "Live"
                : compactXboxBackendBadgeLabel
        case .steam:
            if let appID = item.steamAppID,
               coordinator.activeSessions.contains(where: { $0.steamAppID == appID }) {
                return "Live"
            }
            return nil
        }
    }

    private var compactXboxBackendBadgeLabel: String {
        switch coordinator.resolvedXboxBackend.resolved {
        case .chromiumAppMode(let browser):
            switch browser.brand {
            case .microsoftEdge:
                return "Edge"
            case .googleChrome:
                return "Chrome"
            case .braveBrowser:
                return "Brave"
            case .chromium:
                return "Chromium"
            }
        case .wkWebView:
            return "WebKit"
        case .greenlightSidecar:
            return "Greenlight"
        }
    }

    private static func secondaryPromptLabel(for ecosystem: GameEcosystem) -> String {
        switch ecosystem {
        case .steam:
            return "Rescan"
        case .xboxCloud:
            return "Runtime Info"
        case .xboxRemotePlay:
            return "Check Network"
        }
    }

    private var effectiveFocusedNodeID: FocusNodeID? {
        guard !coordinator.activeModal.isPresented && !isShowingRemotePlayDiagnosticBanner else {
            return nil
        }
        return coordinator.focusedNodeID
    }

    private func isNodeFocused(_ id: FocusNodeID) -> Bool {
        effectiveFocusedNodeID == id
    }

    private var activeZoneID: String {
        guard let focusedNodeID = coordinator.focusedNodeID else {
            return ZoneID.session
        }
        if focusedNodeID == NodeID.activeSession
            || focusedNodeID == NodeID.closeOverlay
            || focusedNodeID.rawValue.hasPrefix("session.active.") {
            return ZoneID.session
        }
        if focusedNodeID == NodeID.xboxCloud
            || focusedNodeID == NodeID.xboxRemote
            || focusedNodeID == NodeID.steamBigPicture
            || focusedNodeID == NodeID.expandHub
            || focusedNodeID == NodeID.steamLibrary {
            return ZoneID.launchers
        }
        if focusedNodeID == NodeID.steamEmptyRescan
            || focusedNodeID.rawValue.hasPrefix("continue.")
            || focusedNodeID.rawValue.hasPrefix("steam.game.") {
            return ZoneID.continuePlaying
        }
        return ZoneID.session
    }

    private var modeIndicatorLabel: LocalizedStringKey {
        switch coordinator.overlayPresentation {
        case .ultraCompactStrip:
            return "Ultra-Compact"
        case .fullScreenHub:
            return "Expanded Hub"
        case .compactBar, .hidden:
            return "Compact Dashboard"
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
