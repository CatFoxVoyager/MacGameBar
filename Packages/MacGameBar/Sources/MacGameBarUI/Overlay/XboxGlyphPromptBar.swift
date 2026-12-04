import SwiftUI
import MacGameBarCore

public struct XboxGlyphBadge: View {
    public let button: XboxGlyphButton
    public let isCompact: Bool

    public init(button: XboxGlyphButton, isCompact: Bool = false) {
        self.button = button
        self.isCompact = isCompact
    }

    public var body: some View {
        if isFaceButton {
            Text(button.badgeLabel)
                .font(.system(size: isCompact ? 11 : 12, weight: .bold, design: .rounded))
                .foregroundStyle(faceButtonForeground)
                .frame(width: isCompact ? 20 : 24, height: isCompact ? 20 : 24)
                .background(
                    Circle()
                        .fill(faceButtonFill)
                )
                .overlay(
                    Circle()
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.32), Color.clear],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1
                        )
                )
        } else {
            Text(button.badgeLabel)
                .font(.system(size: isCompact ? 10 : 11, weight: .bold, design: .rounded))
                .foregroundStyle(DesignTokens.textPrimary.opacity(0.92))
                .padding(.horizontal, isCompact ? 8 : 10)
                .frame(height: isCompact ? 20 : 24)
                .background(
                    Capsule(style: .continuous)
                        .fill(DesignTokens.surfaceElevated)
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(DesignTokens.hairlineStrong, lineWidth: 1)
                )
        }
    }

    private var isFaceButton: Bool {
        switch button {
        case .a, .b, .x, .y:
            return true
        case .lb, .rb, .dpad, .leftStick:
            return false
        }
    }

    private var faceButtonFill: Color {
        switch button {
        case .a:
            return DesignTokens.buttonA
        case .b:
            return DesignTokens.buttonB
        case .x:
            return DesignTokens.buttonX
        case .y:
            return DesignTokens.buttonY
        case .lb, .rb, .dpad, .leftStick:
            return DesignTokens.surfaceElevated
        }
    }

    private var faceButtonForeground: Color {
        switch button {
        case .y:
            return DesignTokens.canvasBase
        case .a, .b, .x, .lb, .rb, .dpad, .leftStick:
            return DesignTokens.textPrimary
        }
    }
}

public struct XboxGlyphPromptBar: View {
    public let prompts: [XboxGlyphPrompt]
    public let isTVMode: Bool

    public init(prompts: [XboxGlyphPrompt], isTVMode: Bool = false) {
        self.prompts = prompts
        self.isTVMode = isTVMode
    }

    public var body: some View {
        let metrics = DesignMetrics(isTVMode: isTVMode)

        HStack(spacing: isTVMode ? DesignTokens.spaceL : DesignTokens.spaceM) {
            HStack(spacing: DesignTokens.spaceS) {
                XboxGlyphBadge(button: .dpad, isCompact: !isTVMode)
                Text("Navigate")
                    .font(metrics.bodyFont)
                    .foregroundStyle(DesignTokens.textSecondary)
            }

            Rectangle()
                .fill(DesignTokens.hairline)
                .frame(width: 1, height: isTVMode ? 20 : 16)

            HStack(spacing: isTVMode ? DesignTokens.spaceL : DesignTokens.spaceM) {
                ForEach(prompts) { prompt in
                    HStack(spacing: DesignTokens.spaceS) {
                        XboxGlyphBadge(button: prompt.button, isCompact: !isTVMode)
                        Text(LocalizedStringKey(prompt.label))
                            .font(prompt.isEmphasized ? metrics.subheadingFont : metrics.bodyFont)
                            .foregroundStyle(prompt.isEmphasized ? DesignTokens.textPrimary : DesignTokens.textSecondary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, prompt.isEmphasized ? DesignTokens.space12 : DesignTokens.spaceXS)
                    .padding(.vertical, DesignTokens.spaceXS)
                    .background {
                        if prompt.isEmphasized {
                            Capsule(style: .continuous)
                                .fill(DesignTokens.surfaceElevated)
                                .overlay(
                                    Capsule(style: .continuous)
                                        .strokeBorder(DesignTokens.hairline, lineWidth: 1)
                                )
                        }
                    }
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, DesignTokens.spaceL)
        .padding(.vertical, isTVMode ? DesignTokens.spaceM : DesignTokens.space12)
        .frame(maxWidth: .infinity)
        .background(DesignTokens.surfaceSubtle.opacity(0.92))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(DesignTokens.hairline)
                .frame(height: 1)
        }
    }
}
