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
        activeSessions: [ActiveGameSession]
    ) -> FocusGraph {
        switch tab {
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

            let zone = FocusZone(
                id: "zone.hub.\(tab.rawValue)",
                title: tab.displayName,
                layout: .grid(columns: libraryGridColumns),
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
        ZStack {
            TranslucentSurfaceView(cornerRadius: 28)
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color.black.opacity(0.42))

            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 18) {
                    headerBar
                    categoryTabsStrip
                }
                .padding(.horizontal, 36)
                .padding(.top, 26)
                .padding(.bottom, 16)

                contentArea
                    .padding(.horizontal, 30)

                Spacer(minLength: 0)

                if let statusMessage = coordinator.overlayStatusMessage, !statusMessage.isEmpty {
                    statusToastStrip(message: statusMessage)
                        .padding(.horizontal, 36)
                        .padding(.bottom, 10)
                }

                XboxGlyphPromptBar(prompts: coordinator.activeGlyphPrompts)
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
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
        }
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
    }

    private var headerBar: some View {
        let activeCount = coordinator.activeSessions.count

        return HStack(spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "gamecontroller.fill")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(CouchFocusRingModifier.defaultAccentColor)

                Text("MacGameBar")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.white)
            }

            Text("Library Hub")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Color.white.opacity(0.94))
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.14))
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(Color.white.opacity(0.20), lineWidth: 1)
                )

            if activeCount > 0 {
                Button {
                    coordinator.selectHubTab(.activeSessions)
                } label: {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(CouchFocusRingModifier.defaultAccentColor)
                            .frame(width: 7, height: 7)
                        Text(activeCount == 1 ? "1 Active Session" : "\(activeCount) Active Sessions")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(CouchFocusRingModifier.defaultAccentColor)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(
                        Capsule(style: .continuous)
                            .fill(CouchFocusRingModifier.defaultAccentColor.opacity(0.16))
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(CouchFocusRingModifier.defaultAccentColor.opacity(0.45), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 12)

            Button {
                coordinator.setOverlayPresentation(.compactBar)
            } label: {
                HStack(spacing: 6) {
                    XboxGlyphBadge(button: .y, isCompact: true)
                    Text("Compact Bar")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color.white.opacity(0.90))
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
            .buttonStyle(.plain)

            controllerSummaryPill

            if coordinator.isOverlayVisible {
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    Text(context.date, format: .dateTime.hour().minute())
                        .font(.system(size: 18, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(Color.white.opacity(0.94))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color.white.opacity(0.10))
                        )
                }
            }
        }
    }

    private var categoryTabsStrip: some View {
        HStack(spacing: 12) {
            XboxGlyphBadge(button: .lb, isCompact: false)

            ForEach(HubFilterTab.allCases) { tab in
                let isSelected = coordinator.selectedHubTab == tab
                let count = itemCount(for: tab)

                Button {
                    coordinator.selectHubTab(tab)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: tab.symbolName)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(
                                isSelected ? tabAccentColor(for: tab) : Color.white.opacity(0.68)
                            )

                        Text(LocalizedStringKey(tab.displayName))
                            .font(.system(size: 15, weight: isSelected ? .bold : .semibold))
                            .foregroundStyle(isSelected ? Color.white : Color.white.opacity(0.72))

                        if count > 0 {
                            Text("\(count)")
                                .font(.system(size: 12, weight: .bold).monospacedDigit())
                                .foregroundStyle(isSelected ? Color.white : Color.white.opacity(0.78))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(
                                            isSelected
                                                ? tabAccentColor(for: tab).opacity(0.45)
                                                : Color.white.opacity(0.14)
                                        )
                                )
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(
                        Capsule(style: .continuous)
                            .fill(isSelected ? Color.white.opacity(0.20) : Color.white.opacity(0.07))
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(
                                isSelected ? tabAccentColor(for: tab).opacity(0.80) : Color.white.opacity(0.12),
                                lineWidth: isSelected ? 1.5 : 1
                            )
                    )
                }
                .buttonStyle(.plain)
            }

            XboxGlyphBadge(button: .rb, isCompact: false)

            Spacer(minLength: 8)

            if coordinator.isScanningSteamLibrary {
                HStack(spacing: 6) {
                    ProgressView()
                        .controlSize(.small)
                        .scaleEffect(0.8)
                    Text("Scanning Steam...")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.78))
                }
            }
        }
    }

    @ViewBuilder
    private var contentArea: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                if coordinator.selectedHubTab == .activeSessions {
                    activeSessionsHubContent
                } else {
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
                    repeating: GridItem(.flexible(), spacing: 20),
                    count: Self.libraryGridColumns
                ),
                spacing: 24
            ) {
                ForEach(items) { item in
                    let nodeID = Self.hubItemNodeID(for: item)
                    GameCoverCardView(
                        game: item,
                        artworkCache: coordinator.artworkCache,
                        isFocused: isNodeFocused(nodeID),
                        cardWidth: 168,
                        cardHeight: 234,
                        subtitleBadge: subtitleBadge(for: item),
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
                    activeSessions: coordinator.activeSessions
                ),
                preservingFocus: preservingFocus
            )
        }
    }

    private func itemCount(for tab: HubFilterTab) -> Int {
        switch tab {
        case .activeSessions:
            return coordinator.activeSessions.count
        case .continuePlaying, .steam, .xboxPlay:
            return coordinator.hubCatalogItems(for: tab).count
        }
    }

    private func tabAccentColor(for tab: HubFilterTab) -> Color {
        switch tab {
        case .continuePlaying:
            return CouchFocusRingModifier.defaultAccentColor
        case .steam:
            return GameCoverCardView.steamAccentColor
        case .xboxPlay:
            return GameCoverCardView.xboxCloudAccentColor
        case .activeSessions:
            return CouchFocusRingModifier.defaultAccentColor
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
