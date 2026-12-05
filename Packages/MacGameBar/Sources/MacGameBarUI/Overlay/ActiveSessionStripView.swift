import AppKit
import SwiftUI
import MacGameBarCore

public struct ActiveSessionStripView: View {
    public static func sessionNodeID(for sessionID: String) -> FocusNodeID {
        FocusNodeID(rawValue: "session.active.\(sessionID)")
    }

    public static let idleNodeID: FocusNodeID = "action.test-modal"

    public let sessions: [ActiveGameSession]
    public let focusedNodeID: FocusNodeID?
    public let isCompact: Bool
    public let livePreviewProvider: ((GameEcosystem) -> NSImage?)?
    public let onResume: (ActiveGameSession) -> Void
    public let onQuit: (ActiveGameSession) -> Void
    public let onSelectIdle: (() -> Void)?

    public init(
        sessions: [ActiveGameSession],
        focusedNodeID: FocusNodeID?,
        isCompact: Bool = true,
        livePreviewProvider: ((GameEcosystem) -> NSImage?)? = nil,
        onResume: @escaping (ActiveGameSession) -> Void,
        onQuit: @escaping (ActiveGameSession) -> Void,
        onSelectIdle: (() -> Void)? = nil
    ) {
        self.sessions = sessions
        self.focusedNodeID = focusedNodeID
        self.isCompact = isCompact
        self.livePreviewProvider = livePreviewProvider
        self.onResume = onResume
        self.onQuit = onQuit
        self.onSelectIdle = onSelectIdle
    }

    public var body: some View {
        if sessions.isEmpty {
            emptyStateCard
        } else if isCompact {
            compactSessionsStrip
        } else {
            hubSessionsGrid
        }
    }

    private var compactSessionsStrip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: DesignTokens.space12) {
                    ForEach(sessions) { session in
                        let nodeID = Self.sessionNodeID(for: session.id)
                        compactSessionCard(session, isFocused: focusedNodeID == nodeID)
                            .id(nodeID)
                    }
                }
                .padding(.vertical, DesignTokens.spaceXS)
                .padding(.horizontal, DesignTokens.spaceXS)
            }
            .onChange(of: focusedNodeID) { _, newFocusedID in
                guard let focusedID = newFocusedID,
                      focusedID.rawValue.hasPrefix("session.active.")
                else {
                    return
                }
                withAnimation(.easeOut(duration: 0.18)) {
                    proxy.scrollTo(focusedID, anchor: .center)
                }
            }
        }
    }

    private var hubSessionsGrid: some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: DesignTokens.spaceM),
                GridItem(.flexible(), spacing: DesignTokens.spaceM)
            ],
            spacing: DesignTokens.spaceM
        ) {
            ForEach(sessions) { session in
                let nodeID = Self.sessionNodeID(for: session.id)
                hubSessionCard(session, isFocused: focusedNodeID == nodeID)
                    .id(nodeID)
            }
        }
        .padding(.vertical, DesignTokens.spaceS)
        .padding(.horizontal, DesignTokens.spaceXS)
    }

    private func compactSessionCard(_ session: ActiveGameSession, isFocused: Bool) -> some View {
        let iconTint = accentColor(for: session.ecosystem)
        let previewImage = livePreviewProvider?(session.ecosystem)

        return HStack(spacing: DesignTokens.space12) {
            Button {
                onResume(session)
            } label: {
                HStack(spacing: DesignTokens.space12) {
                    if let previewImage {
                        Image(nsImage: previewImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 78, height: 44)
                            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.radiusS, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: DesignTokens.radiusS, style: .continuous)
                                    .strokeBorder(DesignTokens.accentBorder, lineWidth: 1)
                            )
                    } else {
                        ZStack {
                            RoundedRectangle(cornerRadius: DesignTokens.radiusM, style: .continuous)
                                .fill(iconTint.opacity(0.16))
                                .frame(width: 44, height: 44)
                            Image(systemName: symbolName(for: session.ecosystem))
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(iconTint)
                        }
                    }

                    VStack(alignment: .leading, spacing: DesignTokens.spaceXS) {
                        HStack(spacing: DesignTokens.spaceS) {
                            Text(session.title)
                                .font(DesignTokens.headingFont)
                                .foregroundStyle(DesignTokens.textPrimary)
                                .lineLimit(1)

                            liveIndicatorBadge(for: session.ecosystem)
                        }

                        Text(metadataSubtitle(for: session))
                            .font(DesignTokens.captionFont)
                            .foregroundStyle(DesignTokens.textSecondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: DesignTokens.spaceS)

                    HStack(spacing: DesignTokens.spaceS) {
                        XboxGlyphBadge(button: .a, isCompact: true)
                        Text("Switch")
                            .font(DesignTokens.captionFont.weight(.semibold))
                            .foregroundStyle(DesignTokens.textPrimary)
                    }
                    .padding(.horizontal, DesignTokens.space12)
                    .padding(.vertical, DesignTokens.spaceXS + 2)
                    .background(
                        Capsule(style: .continuous)
                            .fill(isFocused ? DesignTokens.accent.opacity(0.28) : DesignTokens.surfaceElevated)
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(isFocused ? DesignTokens.accentBorder : DesignTokens.hairline, lineWidth: 1)
                    )
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                onQuit(session)
            } label: {
                HStack(spacing: DesignTokens.spaceS) {
                    XboxGlyphBadge(button: .x, isCompact: true)
                    Text("Quit")
                        .font(DesignTokens.captionFont.weight(.semibold))
                        .foregroundStyle(DesignTokens.textPrimary)
                }
                .padding(.horizontal, DesignTokens.space12)
                .padding(.vertical, DesignTokens.spaceXS + 2)
                .background(
                    Capsule(style: .continuous)
                        .fill(DesignTokens.semanticDanger.opacity(0.16))
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(DesignTokens.semanticDanger.opacity(0.38), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, DesignTokens.spaceM)
        .padding(.vertical, DesignTokens.space12)
        .frame(
            minWidth: sessions.count == 1 ? 620 : 420,
            maxWidth: sessions.count == 1 ? .infinity : 560,
            minHeight: 72,
            alignment: .leading
        )
        .background(
            RoundedRectangle(cornerRadius: DesignTokens.radiusL, style: .continuous)
                .fill(isFocused ? DesignTokens.surfaceElevated : DesignTokens.surface)
        )
        .couchFocusRing(
            isFocused: isFocused,
            cornerRadius: DesignTokens.radiusL,
            accentColor: DesignTokens.accent
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(session.title))
    }

    private func hubSessionCard(_ session: ActiveGameSession, isFocused: Bool) -> some View {
        let iconTint = accentColor(for: session.ecosystem)
        let previewImage = livePreviewProvider?(session.ecosystem)

        return VStack(alignment: .leading, spacing: DesignTokens.spaceM) {
            if let previewImage {
                Button {
                    onResume(session)
                } label: {
                    ZStack(alignment: .bottomLeading) {
                        Image(nsImage: previewImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(maxWidth: .infinity)
                            .frame(height: 156)
                            .clipped()

                        LinearGradient(
                            colors: [Color.clear, DesignTokens.canvasBase.opacity(0.78)],
                            startPoint: .center,
                            endPoint: .bottom
                        )

                        HStack(spacing: DesignTokens.spaceS) {
                            liveIndicatorBadge(for: session.ecosystem)
                            Spacer(minLength: DesignTokens.spaceXS)
                            Text(session.startedAt, format: .dateTime.hour().minute())
                                .font(DesignTokens.microFont.monospacedDigit())
                                .foregroundStyle(DesignTokens.textPrimary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(DesignTokens.canvasBase.opacity(0.72))
                                )
                        }
                        .padding(DesignTokens.space12)
                    }
                    .frame(height: 156)
                    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.radiusM, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: DesignTokens.radiusM, style: .continuous)
                            .strokeBorder(DesignTokens.hairline, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }

            Button {
                onResume(session)
            } label: {
                HStack(alignment: .top, spacing: DesignTokens.spaceM) {
                    ZStack {
                        RoundedRectangle(cornerRadius: DesignTokens.radiusM, style: .continuous)
                            .fill(iconTint.opacity(0.16))
                            .frame(width: 48, height: 48)
                        Image(systemName: symbolName(for: session.ecosystem))
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(iconTint)
                    }

                    VStack(alignment: .leading, spacing: DesignTokens.spaceXS) {
                        HStack(spacing: DesignTokens.spaceS) {
                            liveIndicatorBadge(for: session.ecosystem)

                            Spacer(minLength: DesignTokens.spaceXS)

                            HStack(spacing: DesignTokens.spaceXS) {
                                Text("Started")
                                    .font(DesignTokens.microFont)
                                    .foregroundStyle(DesignTokens.textTertiary)
                                Text(session.startedAt, format: .dateTime.hour().minute())
                                    .font(DesignTokens.microFont.monospacedDigit())
                                    .foregroundStyle(DesignTokens.textSecondary)
                            }
                        }

                        Text(session.title)
                            .font(DesignTokens.titleFont)
                            .foregroundStyle(DesignTokens.textPrimary)
                            .lineLimit(1)

                        Text(metadataSubtitle(for: session))
                            .font(DesignTokens.bodyFont)
                            .foregroundStyle(DesignTokens.textSecondary)
                            .lineLimit(1)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            HStack(spacing: DesignTokens.space12) {
                Button {
                    onResume(session)
                } label: {
                    HStack(spacing: DesignTokens.spaceS) {
                        XboxGlyphBadge(button: .a, isCompact: true)
                        Text("Switch / Resume")
                            .font(DesignTokens.bodyFont.weight(.semibold))
                            .foregroundStyle(DesignTokens.textPrimary)
                    }
                    .padding(.horizontal, DesignTokens.space12)
                    .padding(.vertical, DesignTokens.spaceS)
                    .background(
                        Capsule(style: .continuous)
                            .fill(isFocused ? DesignTokens.accent.opacity(0.28) : DesignTokens.surfaceElevated)
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(isFocused ? DesignTokens.accentBorder : DesignTokens.hairline, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)

                Button {
                    onQuit(session)
                } label: {
                    HStack(spacing: DesignTokens.spaceS) {
                        XboxGlyphBadge(button: .x, isCompact: true)
                        Text("Quit")
                            .font(DesignTokens.bodyFont.weight(.semibold))
                            .foregroundStyle(DesignTokens.textPrimary)
                    }
                    .padding(.horizontal, DesignTokens.space12)
                    .padding(.vertical, DesignTokens.spaceS)
                    .background(
                        Capsule(style: .continuous)
                            .fill(DesignTokens.semanticDanger.opacity(0.18))
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(DesignTokens.semanticDanger.opacity(0.40), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)

                Spacer(minLength: DesignTokens.spaceXS)

                if session.ecosystem == .steam {
                    HStack(spacing: DesignTokens.spaceXS) {
                        Image(systemName: "checkmark.shield.fill")
                            .font(DesignTokens.microFont)
                            .foregroundStyle(DesignTokens.ecosystemSteam)
                        Text("Safe Quit")
                            .font(DesignTokens.microFont)
                            .foregroundStyle(DesignTokens.textSecondary)
                    }
                }
            }
        }
        .padding(DesignTokens.spaceL)
        .frame(maxWidth: .infinity, minHeight: 144, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: DesignTokens.radiusL, style: .continuous)
                .fill(isFocused ? DesignTokens.surfaceElevated : DesignTokens.surface)
        )
        .couchFocusRing(
            isFocused: isFocused,
            cornerRadius: DesignTokens.radiusL,
            accentColor: DesignTokens.accent
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(session.title))
    }

    private var emptyStateCard: some View {
        let isFocused = isCompact && focusedNodeID == Self.idleNodeID

        return Group {
            if let onSelectIdle {
                Button(action: onSelectIdle) {
                    emptyStateContent(isFocused: isFocused)
                }
                .buttonStyle(.plain)
                .couchFocusRing(isFocused: isFocused, cornerRadius: DesignTokens.radiusL)
            } else {
                emptyStateContent(isFocused: false)
                    .overlay(
                        RoundedRectangle(cornerRadius: DesignTokens.radiusL, style: .continuous)
                            .strokeBorder(DesignTokens.hairline, lineWidth: 1)
                    )
            }
        }
    }

    private func emptyStateContent(isFocused: Bool) -> some View {
        HStack(spacing: DesignTokens.spaceM) {
            ZStack {
                RoundedRectangle(cornerRadius: DesignTokens.radiusM, style: .continuous)
                    .fill(DesignTokens.accentMuted)
                    .frame(width: isCompact ? 44 : 48, height: isCompact ? 44 : 48)
                Image(systemName: "play.circle.fill")
                    .font(.system(size: isCompact ? 20 : 24, weight: .semibold))
                    .foregroundStyle(DesignTokens.accent)
            }

            VStack(alignment: .leading, spacing: DesignTokens.spaceXS) {
                HStack(spacing: DesignTokens.spaceS) {
                    Text("No Active Gaming Sessions")
                        .font(isCompact ? DesignTokens.headingFont : DesignTokens.titleFont)
                        .foregroundStyle(DesignTokens.textPrimary)

                    Text("Ready")
                        .font(DesignTokens.microFont)
                        .foregroundStyle(DesignTokens.accentBright)
                        .padding(.horizontal, DesignTokens.spaceS)
                        .padding(.vertical, 2)
                        .background(
                            Capsule(style: .continuous)
                                .fill(DesignTokens.accentMuted)
                        )
                }

                Text("Launch a Steam game or Xbox Play stream to switch or quit with your controller.")
                    .font(DesignTokens.captionFont)
                    .foregroundStyle(DesignTokens.textSecondary)
                    .lineLimit(2)
            }

            Spacer(minLength: DesignTokens.spaceS)
        }
        .padding(.horizontal, DesignTokens.spaceM)
        .padding(.vertical, DesignTokens.space12)
        .frame(maxWidth: .infinity, minHeight: isCompact ? 72 : 104, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: DesignTokens.radiusL, style: .continuous)
                .fill(isFocused ? DesignTokens.surfaceElevated : DesignTokens.surface)
        )
    }

    private func liveIndicatorBadge(for ecosystem: GameEcosystem) -> some View {
        HStack(spacing: DesignTokens.spaceXS) {
            Circle()
                .fill(DesignTokens.accent)
                .frame(width: 6, height: 6)
            Text("Live")
                .font(DesignTokens.microFont)
                .foregroundStyle(DesignTokens.accentBright)
            Text("·")
                .font(DesignTokens.microFont)
                .foregroundStyle(DesignTokens.textTertiary)
            Text(ecosystemBadgeLabel(for: ecosystem))
                .font(DesignTokens.microFont)
                .foregroundStyle(DesignTokens.textSecondary)
        }
        .padding(.horizontal, DesignTokens.spaceS)
        .padding(.vertical, 2)
        .background(
            Capsule(style: .continuous)
                .fill(DesignTokens.canvasBase.opacity(0.60))
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(DesignTokens.hairline, lineWidth: 0.75)
        )
    }

    private func accentColor(for ecosystem: GameEcosystem) -> Color {
        switch ecosystem {
        case .steam:
            return DesignTokens.ecosystemSteam
        case .xboxCloud:
            return DesignTokens.ecosystemXbox
        case .xboxRemotePlay:
            return DesignTokens.ecosystemRemote
        }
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

    private func ecosystemBadgeLabel(for ecosystem: GameEcosystem) -> LocalizedStringKey {
        switch ecosystem {
        case .steam:
            return "Steam"
        case .xboxCloud:
            return "Xbox Cloud"
        case .xboxRemotePlay:
            return "Remote Play"
        }
    }

    private func metadataSubtitle(for session: ActiveGameSession) -> LocalizedStringKey {
        if session.ecosystem != .steam, let backend = session.backendDisplayName, !backend.isEmpty {
            return "\(backend) • Short Guide: Xbox Dashboard • Hold Guide: MacGameBar"
        }

        switch session.attributionTier {
        case .tier1InstallDirOrReaper:
            return "Steam • Native"
        case .tier2ActivationDelta:
            return "Steam • Active Window"
        case .tier3WindowWrapper:
            return "Steam • Wine / Wrapper"
        case .directRunner:
            return "Direct Runner"
        }
    }
}
