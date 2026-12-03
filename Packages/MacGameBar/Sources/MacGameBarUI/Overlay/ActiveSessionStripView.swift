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
    public let onResume: (ActiveGameSession) -> Void
    public let onQuit: (ActiveGameSession) -> Void
    public let onSelectIdle: (() -> Void)?

    public init(
        sessions: [ActiveGameSession],
        focusedNodeID: FocusNodeID?,
        isCompact: Bool = true,
        onResume: @escaping (ActiveGameSession) -> Void,
        onQuit: @escaping (ActiveGameSession) -> Void,
        onSelectIdle: (() -> Void)? = nil
    ) {
        self.sessions = sessions
        self.focusedNodeID = focusedNodeID
        self.isCompact = isCompact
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
                HStack(spacing: 12) {
                    ForEach(sessions) { session in
                        let nodeID = Self.sessionNodeID(for: session.id)
                        compactSessionCard(session, isFocused: focusedNodeID == nodeID)
                            .id(nodeID)
                    }
                }
                .padding(.vertical, 4)
                .padding(.horizontal, 4)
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
                GridItem(.flexible(), spacing: 18),
                GridItem(.flexible(), spacing: 18)
            ],
            spacing: 18
        ) {
            ForEach(sessions) { session in
                let nodeID = Self.sessionNodeID(for: session.id)
                hubSessionCard(session, isFocused: focusedNodeID == nodeID)
                    .id(nodeID)
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
    }

    private func compactSessionCard(_ session: ActiveGameSession, isFocused: Bool) -> some View {
        let accent = accentColor(for: session.ecosystem)

        return HStack(spacing: 12) {
            Button {
                onResume(session)
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(accent.opacity(0.20))
                            .frame(width: 42, height: 42)
                        Image(systemName: symbolName(for: session.ecosystem))
                            .font(.system(size: 19, weight: .bold))
                            .foregroundStyle(accent)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(session.title)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(Color.white)
                                .lineLimit(1)

                            liveIndicatorPill

                            ecosystemPill(for: session.ecosystem)
                        }

                        Text(metadataSubtitle(for: session))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.76))
                            .lineLimit(1)
                    }

                    Spacer(minLength: 8)

                    HStack(spacing: 5) {
                        XboxGlyphBadge(button: .a, isCompact: true)
                        Text("Switch")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Color.white)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(
                        Capsule(style: .continuous)
                            .fill(accent.opacity(isFocused ? 0.30 : 0.16))
                    )
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                onQuit(session)
            } label: {
                HStack(spacing: 5) {
                    XboxGlyphBadge(button: .x, isCompact: true)
                    Text("Quit")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color.white.opacity(0.92))
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(
                    Capsule(style: .continuous)
                        .fill(Color(red: 0xEF / 255.0, green: 0x44 / 255.0, blue: 0x44 / 255.0).opacity(0.22))
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(
                            Color(red: 0xEF / 255.0, green: 0x44 / 255.0, blue: 0x44 / 255.0).opacity(0.42),
                            lineWidth: 0.75
                        )
                )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(minWidth: sessions.count == 1 ? 520 : 390, maxWidth: sessions.count == 1 ? .infinity : 540, minHeight: 72, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(isFocused ? Color.white.opacity(0.15) : Color.white.opacity(0.08))
        )
        .couchFocusRing(
            isFocused: isFocused,
            cornerRadius: 16,
            accentColor: accent
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(session.title))
    }

    private func hubSessionCard(_ session: ActiveGameSession, isFocused: Bool) -> some View {
        let accent = accentColor(for: session.ecosystem)

        return VStack(alignment: .leading, spacing: 14) {
            Button {
                onResume(session)
            } label: {
                HStack(alignment: .top, spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(accent.opacity(0.22))
                            .frame(width: 52, height: 52)
                        Image(systemName: symbolName(for: session.ecosystem))
                            .font(.system(size: 24, weight: .bold))
                            .foregroundStyle(accent)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            liveIndicatorPill
                            ecosystemPill(for: session.ecosystem)

                            Spacer(minLength: 4)

                            HStack(spacing: 4) {
                                Text("Started")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(Color.white.opacity(0.64))
                                Text(session.startedAt, format: .dateTime.hour().minute())
                                    .font(.system(size: 11, weight: .bold).monospacedDigit())
                                    .foregroundStyle(Color.white.opacity(0.82))
                            }
                        }

                        Text(session.title)
                            .font(.system(size: 19, weight: .bold))
                            .foregroundStyle(Color.white)
                            .lineLimit(1)

                        Text(metadataSubtitle(for: session))
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.76))
                            .lineLimit(1)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            HStack(spacing: 10) {
                Button {
                    onResume(session)
                } label: {
                    HStack(spacing: 7) {
                        XboxGlyphBadge(button: .a, isCompact: true)
                        Text("Switch / Resume")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Color.white)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        Capsule(style: .continuous)
                            .fill(accent.opacity(isFocused ? 0.34 : 0.20))
                    )
                }
                .buttonStyle(.plain)

                Button {
                    onQuit(session)
                } label: {
                    HStack(spacing: 7) {
                        XboxGlyphBadge(button: .x, isCompact: true)
                        Text("Quit")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Color.white)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Color(red: 0xEF / 255.0, green: 0x44 / 255.0, blue: 0x44 / 255.0).opacity(0.24))
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(
                                Color(red: 0xEF / 255.0, green: 0x44 / 255.0, blue: 0x44 / 255.0).opacity(0.45),
                                lineWidth: 0.75
                            )
                    )
                }
                .buttonStyle(.plain)

                Spacer(minLength: 4)

                if session.ecosystem == .steam {
                    HStack(spacing: 5) {
                        Image(systemName: "checkmark.shield.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(GameCoverCardView.steamAccentColor)
                        Text("Safe Quit")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Color.white.opacity(0.72))
                    }
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 142, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(isFocused ? Color.white.opacity(0.16) : Color.white.opacity(0.08))
        )
        .couchFocusRing(
            isFocused: isFocused,
            cornerRadius: 18,
            accentColor: accent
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
                .couchFocusRing(isFocused: isFocused, cornerRadius: 16)
            } else {
                emptyStateContent(isFocused: false)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                    )
            }
        }
    }

    private func emptyStateContent(isFocused: Bool) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(CouchFocusRingModifier.defaultAccentColor.opacity(0.18))
                    .frame(width: isCompact ? 42 : 52, height: isCompact ? 42 : 52)
                Image(systemName: "play.circle.fill")
                    .font(.system(size: isCompact ? 22 : 26, weight: .bold))
                    .foregroundStyle(CouchFocusRingModifier.defaultAccentColor)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text("No Active Gaming Sessions")
                        .font(.system(size: isCompact ? 16 : 18, weight: .bold))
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

                Text("Launch a Steam game or Xbox Play stream to switch or quit with your controller.")
                    .font(.system(size: isCompact ? 12 : 14, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.76))
                    .lineLimit(2)
            }

            Spacer(minLength: 8)
        }
        .padding(.horizontal, isCompact ? 16 : 22)
        .padding(.vertical, isCompact ? 10 : 18)
        .frame(maxWidth: .infinity, minHeight: isCompact ? 72 : 108, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: isCompact ? 16 : 18, style: .continuous)
                .fill(isFocused ? Color.white.opacity(0.14) : Color.white.opacity(0.08))
        )
    }

    private var liveIndicatorPill: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(CouchFocusRingModifier.defaultAccentColor)
                .frame(width: 6, height: 6)
            Text("Live")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(CouchFocusRingModifier.defaultAccentColor)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 2)
        .background(
            Capsule(style: .continuous)
                .fill(CouchFocusRingModifier.defaultAccentColor.opacity(0.18))
        )
    }

    private func ecosystemPill(for ecosystem: GameEcosystem) -> some View {
        let accent = accentColor(for: ecosystem)
        return Text(ecosystemBadgeLabel(for: ecosystem))
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(accent)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(
                Capsule(style: .continuous)
                    .fill(accent.opacity(0.16))
            )
    }

    private func accentColor(for ecosystem: GameEcosystem) -> Color {
        switch ecosystem {
        case .steam:
            return GameCoverCardView.steamAccentColor
        case .xboxCloud:
            return GameCoverCardView.xboxCloudAccentColor
        case .xboxRemotePlay:
            return GameCoverCardView.xboxRemotePlayAccentColor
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
