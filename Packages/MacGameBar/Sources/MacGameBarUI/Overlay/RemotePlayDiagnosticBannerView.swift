import SwiftUI
import MacGameBarCore

public struct RemotePlayDiagnosticBannerView: View {
    public static let retryNodeID: FocusNodeID = "xbox.diag.retry"
    public static let launchAnywayNodeID: FocusNodeID = "xbox.diag.launch-anyway"
    public static let openSettingsNodeID: FocusNodeID = "xbox.diag.settings"
    public static let dismissNodeID: FocusNodeID = "xbox.diag.dismiss"

    private static let diagnosticZoneID = "zone.xbox-diagnostic"

    public let state: RemotePlayDiagnosticState
    public let focusedNodeID: FocusNodeID?
    public let onRetry: () -> Void
    public let onLaunchAnyway: () -> Void
    public let onOpenLocalNetworkSettings: () -> Void
    public let onDismiss: () -> Void

    public init(
        state: RemotePlayDiagnosticState,
        focusedNodeID: FocusNodeID?,
        onRetry: @escaping () -> Void,
        onLaunchAnyway: @escaping () -> Void,
        onOpenLocalNetworkSettings: @escaping () -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.state = state
        self.focusedNodeID = focusedNodeID
        self.onRetry = onRetry
        self.onLaunchAnyway = onLaunchAnyway
        self.onOpenLocalNetworkSettings = onOpenLocalNetworkSettings
        self.onDismiss = onDismiss
    }

    public static func focusGraph(for state: RemotePlayDiagnosticState) -> FocusGraph {
        let nodes: [FocusNode]
        let initialFocusID: FocusNodeID

        switch state {
        case .localNetworkDenied:
            nodes = [
                FocusNode(
                    id: openSettingsNodeID,
                    title: "Open Local Network Settings",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Open Settings", isEmphasized: true)
                    ]
                ),
                FocusNode(
                    id: retryNodeID,
                    title: "Retry",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Retry", isEmphasized: true)
                    ]
                ),
                FocusNode(
                    id: dismissNodeID,
                    title: "Dismiss",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Dismiss", isEmphasized: true)
                    ]
                )
            ]
            initialFocusID = openSettingsNodeID

        case .consoleUnreachable:
            nodes = [
                FocusNode(
                    id: retryNodeID,
                    title: "Retry",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Retry", isEmphasized: true)
                    ]
                ),
                FocusNode(
                    id: launchAnywayNodeID,
                    title: "Launch Anyway",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Launch Anyway", isEmphasized: true)
                    ]
                ),
                FocusNode(
                    id: dismissNodeID,
                    title: "Dismiss",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Dismiss", isEmphasized: true)
                    ]
                )
            ]
            initialFocusID = retryNodeID

        case .probing, .wakingConsole, .idle, .ready:
            nodes = [
                FocusNode(
                    id: dismissNodeID,
                    title: "Dismiss",
                    isEnabled: true,
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Dismiss", isEmphasized: true)
                    ]
                )
            ]
            initialFocusID = dismissNodeID
        }

        let zone = FocusZone(
            id: diagnosticZoneID,
            title: "Xbox Remote Play Diagnostics",
            layout: .horizontalStrip,
            nodes: nodes
        )

        return FocusGraph(
            zones: [zone],
            initialFocusID: initialFocusID,
            defaultPrompts: [
                XboxGlyphPrompt(button: .a, label: "Select", isEmphasized: true)
            ]
        )
    }

    public var body: some View {
        ZStack {
            Color.black.opacity(0.62)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .center, spacing: 14) {
                    statusIconBadge

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text(LocalizedStringKey(state.headline))
                                .font(.system(size: 21, weight: .bold))
                                .foregroundStyle(Color.white)
                                .lineLimit(2)

                            Spacer(minLength: 4)

                            Text("Xbox Remote Play")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(statusAccentColor)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3)
                                .background(
                                    Capsule(style: .continuous)
                                        .fill(statusAccentColor.opacity(0.18))
                                )
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(LocalizedStringKey(state.detailMessage))
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.88))
                        .fixedSize(horizontal: false, vertical: true)

                    if let guidanceNote {
                        Text(guidanceNote)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.68))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                actionButtonsRow
                    .padding(.top, 4)
            }
            .padding(28)
            .frame(maxWidth: 620)
            .background {
                ZStack {
                    TranslucentSurfaceView(cornerRadius: 20)
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Color.black.opacity(0.58))
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(statusAccentColor.opacity(0.42), lineWidth: 1.2)
            }
            .shadow(color: Color.black.opacity(0.55), radius: 28, x: 0, y: 12)
        }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var statusIconBadge: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(statusAccentColor.opacity(0.20))
                .frame(width: 44, height: 44)

            switch state {
            case .probing, .wakingConsole:
                ProgressView()
                    .controlSize(.regular)
                    .tint(statusAccentColor)
            case .localNetworkDenied:
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(statusAccentColor)
            case .consoleUnreachable:
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(statusAccentColor)
            case .ready, .idle:
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(statusAccentColor)
            }
        }
    }

    @ViewBuilder
    private var actionButtonsRow: some View {
        HStack(spacing: 12) {
            if state.shouldOfferLocalNetworkSettings {
                diagnosticActionButton(
                    label: "Open Local Network Settings",
                    symbolName: "gearshape.fill",
                    isFocused: focusedNodeID == Self.openSettingsNodeID,
                    accentColor: .orange,
                    fillColor: Color.orange.opacity(0.26),
                    action: onOpenLocalNetworkSettings
                )

                diagnosticActionButton(
                    label: "Retry",
                    symbolName: "arrow.clockwise",
                    isFocused: focusedNodeID == Self.retryNodeID,
                    accentColor: CouchFocusRingModifier.defaultAccentColor,
                    fillColor: CouchFocusRingModifier.defaultAccentColor.opacity(0.24),
                    action: onRetry
                )

                diagnosticActionButton(
                    label: "Dismiss",
                    symbolName: "xmark",
                    isFocused: focusedNodeID == Self.dismissNodeID,
                    accentColor: Color.white.opacity(0.92),
                    fillColor: Color.white.opacity(0.14),
                    action: onDismiss
                )
            } else if case .consoleUnreachable = state {
                diagnosticActionButton(
                    label: "Retry",
                    symbolName: "arrow.clockwise",
                    isFocused: focusedNodeID == Self.retryNodeID,
                    accentColor: CouchFocusRingModifier.defaultAccentColor,
                    fillColor: CouchFocusRingModifier.defaultAccentColor.opacity(0.24),
                    action: onRetry
                )

                diagnosticActionButton(
                    label: "Launch Anyway",
                    symbolName: "play.fill",
                    isFocused: focusedNodeID == Self.launchAnywayNodeID,
                    accentColor: Self.amberAccentColor,
                    fillColor: Self.amberAccentColor.opacity(0.24),
                    action: onLaunchAnyway
                )

                diagnosticActionButton(
                    label: "Dismiss",
                    symbolName: "xmark",
                    isFocused: focusedNodeID == Self.dismissNodeID,
                    accentColor: Color.white.opacity(0.92),
                    fillColor: Color.white.opacity(0.14),
                    action: onDismiss
                )
            } else {
                Spacer(minLength: 0)

                diagnosticActionButton(
                    label: "Dismiss",
                    symbolName: "xmark",
                    isFocused: focusedNodeID == Self.dismissNodeID,
                    accentColor: Color.white.opacity(0.92),
                    fillColor: Color.white.opacity(0.14),
                    action: onDismiss
                )
                .frame(maxWidth: 220)
            }
        }
    }

    private func diagnosticActionButton(
        label: LocalizedStringKey,
        symbolName: String,
        isFocused: Bool,
        accentColor: Color,
        fillColor: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if isFocused {
                    XboxGlyphBadge(button: .a, isCompact: true)
                } else {
                    Image(systemName: symbolName)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(accentColor)
                }

                Text(label)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Color.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isFocused ? fillColor : Color.white.opacity(0.08))
            )
        }
        .buttonStyle(.plain)
        .couchFocusRing(
            isFocused: isFocused,
            cornerRadius: 14,
            accentColor: accentColor
        )
    }

    private var guidanceNote: LocalizedStringKey? {
        switch state {
        case .localNetworkDenied:
            return "Enable MacGameBar under Local Network privacy settings, then select Retry."
        case .consoleUnreachable:
            return "Verify your Xbox uses Sleep power mode with Remote features enabled, or choose Launch Anyway for routed VLANs."
        case .probing, .wakingConsole:
            return "Use D-Pad or Left Stick and press A to dismiss if you want to cancel."
        case .idle, .ready:
            return nil
        }
    }

    private var statusAccentColor: Color {
        switch state {
        case .localNetworkDenied:
            return .orange
        case .consoleUnreachable:
            return Self.amberAccentColor
        case .probing, .wakingConsole, .ready, .idle:
            return CouchFocusRingModifier.defaultAccentColor
        }
    }

    private static let amberAccentColor = Color(red: 0.98, green: 0.72, blue: 0.20)
}
