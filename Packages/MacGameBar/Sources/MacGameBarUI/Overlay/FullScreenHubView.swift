import SwiftUI
import MacGameBarCore
import MacGameBarMacOS

public struct FullScreenHubView: View {
    public static let libraryGridColumns = 5
    public static let activeSessionGridColumns = 2
    public static let hubEmptyRescanNodeID: FocusNodeID = "steam.empty-rescan"
    public static let hubEmptyCloseNodeID: FocusNodeID = "action.close"

    public static func hubItemNodeID(for item: GameCatalogItem) -> FocusNodeID {
        FocusNodeID(rawValue: "hub.\(item.id)")
    }

    public let coordinator: AgentCoordinator

    public init(coordinator: AgentCoordinator) {
        self.coordinator = coordinator
    }

    public static func focusGraph(
        for tab: HubFilterTab,
        items: [GameCatalogItem],
        activeSessions: [ActiveGameSession],
        isTVMode: Bool = false,
        systemAudio: SystemAudioState = .unavailable
    ) -> FocusGraph {
        switch tab {
        case .settings:
            return OverlaySettingsView.focusGraph(systemAudio: systemAudio)

        case .activeSessions:
            let sessionNodes: [FocusNode] = activeSessions.map { session in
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

            let resolvedNodes: [FocusNode] = sessionNodes.isEmpty
                ? [
                    FocusNode(
                        id: hubEmptyCloseNodeID,
                        title: "Close Overlay",
                        isEnabled: true,
                        contextualPrompts: [
                            XboxGlyphPrompt(button: .a, label: "Close Overlay", isEmphasized: true)
                        ]
                    )
                ]
                : sessionNodes

            let zone = FocusZone(
                id: "zone.hub.active-sessions",
                title: HubFilterTab.activeSessions.displayName,
                layout: .grid(columns: activeSessionGridColumns),
                nodes: resolvedNodes
            )

            return FocusGraph(
                zones: [zone],
                initialFocusID: resolvedNodes.first?.id,
                defaultPrompts: [
                    XboxGlyphPrompt(button: .a, label: "Select", isEmphasized: true)
                ]
            )

        case .continuePlaying, .steam, .xboxPlay:
            let itemNodes: [FocusNode] = items.map { item in
                FocusNode(
                    id: hubItemNodeID(for: item),
                    title: item.title,
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Launch", isEmphasized: true),
                        XboxGlyphPrompt(button: .x, label: secondaryPromptLabel(for: item.ecosystem))
                    ]
                )
            }

            let resolvedNodes: [FocusNode] = itemNodes.isEmpty
                ? [
                    FocusNode(
                        id: hubEmptyRescanNodeID,
                        title: "Rescan Steam Library",
                        isEnabled: true,
                        contextualPrompts: [
                            XboxGlyphPrompt(button: .a, label: "Rescan Library", isEmphasized: true),
                            XboxGlyphPrompt(button: .x, label: "Rescan")
                        ]
                    )
                ]
                : itemNodes

            let columns = DesignMetrics(isTVMode: isTVMode).hubColumns
            let zone = FocusZone(
                id: "zone.hub.\(tab.rawValue)",
                title: tab.displayName,
                layout: .grid(columns: columns),
                nodes: resolvedNodes
            )

            return FocusGraph(
                zones: [zone],
                initialFocusID: resolvedNodes.first?.id,
                defaultPrompts: [
                    XboxGlyphPrompt(button: .a, label: "Select", isEmphasized: true)
                ]
            )
        }
    }

    public var body: some View {
        let isTV = coordinator.settings.tvModeEnabled
        let safeInset: CGFloat = isTV ? 36 : 20

        ZStack {
            TranslucentSurfaceView(cornerRadius: 0)
            Rectangle()
                .fill(DesignTokens.canvasBase.opacity(0.92))
            Rectangle()
                .fill(
                    RadialGradient(
                        colors: [
                            DesignTokens.accent.opacity(0.06),
                            Color.clear
                        ],
                        center: .topLeading,
                        startRadius: 30,
                        endRadius: 680
                    )
                )

            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: DesignTokens.spaceM) {
                    headerBar
                    categoryTabsStrip
                }
                .padding(.horizontal, DesignTokens.spaceXL + safeInset)
                .padding(.top, DesignTokens.spaceL + safeInset)
                .padding(.bottom, DesignTokens.spaceM)

                contentArea
                    .padding(.horizontal, DesignTokens.spaceL + safeInset)

                Spacer(minLength: 0)

                if let statusMessage = coordinator.overlayStatusMessage, !statusMessage.isEmpty {
                    statusToastStrip(message: statusMessage)
                        .padding(.horizontal, DesignTokens.spaceXL + safeInset)
                        .padding(.bottom, DesignTokens.spaceS)
                }

                XboxGlyphPromptBar(
                    prompts: coordinator.activeGlyphPrompts,
                    isTVMode: coordinator.settings.tvModeEnabled
                )
                .padding(.bottom, isTV ? 12 : 0)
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
        .preferredColorScheme(.dark)
        .onAppear {
            syncFocusGraph(preservingFocus: false)
        }
        .onChange(of: coordinator.overlayPresentation) { _, _ in
            syncFocusGraph(preservingFocus: false)
        }
        .onChange(of: coordinator.selectedHubTab) { _, _ in
            syncFocusGraph(preservingFocus: false)
        }
        .onChange(of: coordinator.steamGames) { _, _ in
            syncFocusGraph(preservingFocus: true)
        }
        .onChange(of: coordinator.activeSessions) { _, _ in
            syncFocusGraph(preservingFocus: true)
        }
        .onChange(of: coordinator.lastXboxLaunchTimestamps) { _, _ in
            syncFocusGraph(preservingFocus: true)
        }
        .onChange(of: coordinator.remotePlayDiagnosticState) { _, _ in
            syncFocusGraph(preservingFocus: false)
        }
        .onChange(of: coordinator.launchProgress.isLaunching) { _, _ in
            syncFocusGraph(preservingFocus: true)
        }
        .onChange(of: coordinator.settings.tvModeEnabled) { _, _ in
            syncFocusGraph(preservingFocus: true)
        }
        .onChange(of: coordinator.systemAudioState) { _, _ in
            if coordinator.selectedHubTab == .settings {
                syncFocusGraph(preservingFocus: true)
            }
        }
    }

    private var metrics: DesignMetrics {
        DesignMetrics(isTVMode: coordinator.settings.tvModeEnabled)
    }

    private var headerBar: some View {
        let activeCount = coordinator.activeSessions.count

        return HStack(spacing: DesignTokens.spaceM) {
            HStack(spacing: DesignTokens.space12) {
                MacGameBarLogoView(size: metrics.logoSizeHub)

                Text("MacGameBar")
                    .font(metrics.displayFont)
                    .foregroundStyle(DesignTokens.textPrimary)

                Text("·")
                    .font(metrics.titleFont)
                    .foregroundStyle(DesignTokens.textTertiary)

                Text(coordinator.settings.tvModeEnabled ? "TV Library Hub" : "Library Hub")
                    .font(metrics.headingFont)
                    .foregroundStyle(DesignTokens.textSecondary)

                if activeCount > 0 {
                    Button {
                        coordinator.selectHubTab(.activeSessions)
                    } label: {
                        HStack(spacing: DesignTokens.spaceXS) {
                            Circle()
                                .fill(DesignTokens.accent)
                                .frame(width: 6, height: 6)
                            Text(activeCount == 1 ? "1 Active Session" : "\(activeCount) Active Sessions")
                                .font(DesignTokens.microFont)
                                .foregroundStyle(DesignTokens.accentBright)
                        }
                        .padding(.horizontal, DesignTokens.space12)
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

            Button {
                coordinator.setOverlayPresentation(.compactBar)
            } label: {
                HStack(spacing: DesignTokens.spaceS) {
                    XboxGlyphBadge(button: .y, isCompact: true)
                    Text("Compact Bar")
                        .font(DesignTokens.captionFont.weight(.semibold))
                        .foregroundStyle(DesignTokens.textPrimary)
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
            .buttonStyle(.plain)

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
                        .font(DesignTokens.clockHubFont)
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

    private var categoryTabsStrip: some View {
        HStack(spacing: DesignTokens.space12) {
            XboxGlyphBadge(button: .lb, isCompact: true)

            ForEach(HubFilterTab.allCases) { tab in
                let isSelected = coordinator.selectedHubTab == tab
                let count = itemCount(for: tab)

                Button {
                    coordinator.selectHubTab(tab)
                } label: {
                    HStack(spacing: DesignTokens.spaceS) {
                        Image(systemName: tab.symbolName)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(
                                isSelected ? DesignTokens.accentBright : DesignTokens.textTertiary
                            )

                        Text(LocalizedStringKey(tab.displayName))
                            .font(metrics.subheadingFont)
                            .foregroundStyle(isSelected ? DesignTokens.textPrimary : DesignTokens.textSecondary)

                        if count > 0 {
                            Text("\(count)")
                                .font(metrics.microFont.monospacedDigit())
                                .foregroundStyle(isSelected ? DesignTokens.textPrimary : DesignTokens.textSecondary)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(isSelected ? DesignTokens.accent.opacity(0.32) : DesignTokens.surfaceElevated)
                                )
                        }
                    }
                    .padding(.horizontal, DesignTokens.spaceM)
                    .padding(.vertical, DesignTokens.spaceS)
                    .background(
                        Capsule(style: .continuous)
                            .fill(isSelected ? DesignTokens.surfaceElevated : DesignTokens.surface.opacity(0.70))
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(
                                isSelected ? DesignTokens.accentBorder : DesignTokens.hairline,
                                lineWidth: 1
                            )
                    )
                }
                .buttonStyle(.plain)
            }

            XboxGlyphBadge(button: .rb, isCompact: true)

            Spacer(minLength: DesignTokens.spaceS)

            if coordinator.isScanningSteamLibrary {
                HStack(spacing: DesignTokens.spaceS) {
                    ProgressView()
                        .controlSize(.small)
                        .scaleEffect(0.8)
                    Text("Scanning Steam...")
                        .font(DesignTokens.captionFont)
                        .foregroundStyle(DesignTokens.textSecondary)
                }
            }
        }
    }

    @ViewBuilder
    private var contentArea: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                switch coordinator.selectedHubTab {
                case .settings:
                    OverlaySettingsView(
                        coordinator: coordinator,
                        focusedNodeID: effectiveFocusedNodeID
                    )
                case .activeSessions:
                    activeSessionsHubContent
                case .continuePlaying, .steam, .xboxPlay:
                    catalogGridHubContent
                }
            }
            .onChange(of: coordinator.focusedNodeID) { _, newFocusedID in
                guard let focusedID = newFocusedID else { return }
                withAnimation(.easeOut(duration: 0.18)) {
                    proxy.scrollTo(focusedID, anchor: .center)
                }
            }
        }
    }

    @ViewBuilder
    private var activeSessionsHubContent: some View {
        if coordinator.activeSessions.isEmpty {
            VStack(alignment: .leading, spacing: 18) {
                ActiveSessionStripView(
                    sessions: [],
                    focusedNodeID: nil,
                    isCompact: false,
                    onResume: { _ in },
                    onQuit: { _ in }
                )

                let isCloseFocused = isNodeFocused(Self.hubEmptyCloseNodeID)
                Button {
                    coordinator.activateNodeFromPointer(Self.hubEmptyCloseNodeID)
                } label: {
                    HStack(spacing: 10) {
                        XboxGlyphBadge(button: .a, isCompact: true)
                        Text("Close Overlay")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Color.white)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(isCloseFocused ? Color.white.opacity(0.16) : Color.white.opacity(0.08))
                    )
                }
                .buttonStyle(.plain)
                .couchFocusRing(isFocused: isCloseFocused, cornerRadius: 14)
                .id(Self.hubEmptyCloseNodeID)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 12)
        } else {
            ActiveSessionStripView(
                sessions: coordinator.activeSessions,
                focusedNodeID: effectiveFocusedNodeID,
                isCompact: false,
                livePreviewProvider: { ecosystem in
                    coordinator.livePreviewImage(for: ecosystem)
                },
                onResume: { session in
                    coordinator.focusActiveSession(session)
                },
                onQuit: { session in
                    coordinator.requestQuitActiveSession(session)
                }
            )
            .padding(.vertical, 8)
        }
    }

    @ViewBuilder
    private var catalogGridHubContent: some View {
        let items = coordinator.hubCatalogItems(for: coordinator.selectedHubTab)

        if items.isEmpty {
            emptyLibraryCard
                .padding(.horizontal, 6)
                .padding(.vertical, 12)
        } else {
            LazyVGrid(
                columns: Array(
                    repeating: GridItem(.flexible(), spacing: metrics.hubGridSpacing),
                    count: metrics.hubColumns
                ),
                spacing: metrics.hubGridSpacing
            ) {
                ForEach(items) { item in
                    let nodeID = Self.hubItemNodeID(for: item)
                    GameCoverCardView(
                        game: item,
                        artworkCache: coordinator.artworkCache,
                        isFocused: isNodeFocused(nodeID),
                        cardWidth: metrics.hubCardWidth,
                        cardHeight: metrics.hubCardHeight,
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
            .padding(.horizontal, 12)
            .padding(.vertical, 16)
        }
    }

    private var emptyLibraryCard: some View {
        let isFocused = isNodeFocused(Self.hubEmptyRescanNodeID)
        return Button {
            coordinator.activateNodeFromPointer(Self.hubEmptyRescanNodeID)
        } label: {
            HStack(spacing: 16) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(GameCoverCardView.steamAccentColor.opacity(0.20))
                        .frame(width: 56, height: 56)
                    Image(systemName: "externaldrive.badge.questionmark")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(GameCoverCardView.steamAccentColor)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("No Games Found in This Section")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Color.white)
                    Text("Press A or X to rescan installed Steam libraries across local and external drives.")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.76))
                }

                Spacer(minLength: 12)

                HStack(spacing: 8) {
                    XboxGlyphBadge(button: .a, isCompact: true)
                    Text("Rescan Library")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Color.white)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(
                    Capsule(style: .continuous)
                        .fill(GameCoverCardView.steamAccentColor.opacity(isFocused ? 0.36 : 0.22))
                )
            }
            .padding(22)
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(isFocused ? Color.white.opacity(0.14) : Color.white.opacity(0.08))
            )
        }
        .buttonStyle(.plain)
        .couchFocusRing(
            isFocused: isFocused,
            cornerRadius: 18,
            accentColor: GameCoverCardView.steamAccentColor
        )
        .id(Self.hubEmptyRescanNodeID)
    }

    private func statusToastStrip(message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(CouchFocusRingModifier.defaultAccentColor)

            Text(LocalizedStringKey(message))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.92))
                .lineLimit(1)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.10))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
        )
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
            Color.black.opacity(0.60)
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
            .frame(maxWidth: 480)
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

    private var isShowingRemotePlayDiagnosticBanner: Bool {
        coordinator.remotePlayDiagnosticState.isActiveBanner && !coordinator.launchProgress.isLaunching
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

    private func syncFocusGraph(preservingFocus: Bool) {
        guard coordinator.overlayPresentation == .fullScreenHub else { return }

        if isShowingRemotePlayDiagnosticBanner {
            coordinator.registerFocusGraph(
                RemotePlayDiagnosticBannerView.focusGraph(for: coordinator.remotePlayDiagnosticState),
                preservingFocus: false
            )
        } else {
            let items = coordinator.hubCatalogItems(for: coordinator.selectedHubTab)
            coordinator.registerFocusGraph(
                Self.focusGraph(
                    for: coordinator.selectedHubTab,
                    items: items,
                    activeSessions: coordinator.activeSessions,
                    isTVMode: coordinator.settings.tvModeEnabled,
                    systemAudio: coordinator.systemAudioState
                ),
                preservingFocus: preservingFocus
            )
        }
    }

    private func itemCount(for tab: HubFilterTab) -> Int {
        switch tab {
        case .activeSessions:
            return coordinator.activeSessions.count
        case .settings:
            return 0
        case .continuePlaying, .steam, .xboxPlay:
            return coordinator.hubCatalogItems(for: tab).count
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
