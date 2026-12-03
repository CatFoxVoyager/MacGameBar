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
                .font(.system(size: isCompact ? 12 : 13, weight: .heavy, design: .rounded))
                .foregroundStyle(faceButtonForeground)
                .frame(width: isCompact ? 22 : 26, height: isCompact ? 22 : 26)
                .background(
                    Circle()
                        .fill(faceButtonFill)
                )
                .overlay(
                    Circle()
                        .strokeBorder(Color.white.opacity(0.32), lineWidth: 1)
                )
                .shadow(color: faceButtonFill.opacity(0.35), radius: 4, x: 0, y: 1)
        } else {
            Text(button.badgeLabel)
                .font(.system(size: isCompact ? 11 : 12, weight: .bold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.95))
                .padding(.horizontal, isCompact ? 7 : 9)
                .frame(height: isCompact ? 21 : 24)
                .background(
                    Capsule(style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.24),
                                    Color.white.opacity(0.12)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(Color.white.opacity(0.34), lineWidth: 1)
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
            return Color(red: 0x22 / 255.0, green: 0xC5 / 255.0, blue: 0x5E / 255.0)
        case .b:
            return Color(red: 0xEF / 255.0, green: 0x44 / 255.0, blue: 0x44 / 255.0)
        case .x:
            return Color(red: 0x3B / 255.0, green: 0x82 / 255.0, blue: 0xF6 / 255.0)
        case .y:
            return Color(red: 0xF5 / 255.0, green: 0x9E / 255.0, blue: 0x0B / 255.0)
        case .lb, .rb, .dpad, .leftStick:
            return Color.white.opacity(0.2)
        }
    }

    private var faceButtonForeground: Color {
        switch button {
        case .y:
            return Color.black.opacity(0.92)
        case .a, .b, .x, .lb, .rb, .dpad, .leftStick:
            return Color.white
        }
    }
}

public struct XboxGlyphPromptBar: View {
    public let prompts: [XboxGlyphPrompt]

    public init(prompts: [XboxGlyphPrompt]) {
        self.prompts = prompts
    }

    public var body: some View {
        HStack(spacing: 18) {
            HStack(spacing: 8) {
                XboxGlyphBadge(button: .dpad, isCompact: true)
                Text("Navigate")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.76))
            }

            Divider()
                .frame(height: 18)
                .overlay(Color.white.opacity(0.18))

            HStack(spacing: 18) {
                ForEach(prompts) { prompt in
                    HStack(spacing: 8) {
                        XboxGlyphBadge(button: prompt.button)
                        Text(LocalizedStringKey(prompt.label))
                            .font(.system(size: 14, weight: prompt.isEmphasized ? .bold : .semibold))
                            .foregroundStyle(prompt.isEmphasized ? Color.white : Color.white.opacity(0.88))
                            .lineLimit(1)
                    }
                    .padding(.horizontal, prompt.isEmphasized ? 10 : 4)
                    .padding(.vertical, 4)
                    .background {
                        if prompt.isEmphasized {
                            Capsule(style: .continuous)
                                .fill(Color.white.opacity(0.10))
                        }
                    }
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background(Color.black.opacity(0.42))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Color.white.opacity(0.14))
                .frame(height: 1)
        }
    }
}
