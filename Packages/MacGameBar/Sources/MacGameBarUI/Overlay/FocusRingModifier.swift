import SwiftUI

public struct CouchFocusRingModifier: ViewModifier {
    public static let defaultAccentColor = DesignTokens.accent

    public let isFocused: Bool
    public let cornerRadius: CGFloat
    public let accentColor: Color

    public init(
        isFocused: Bool,
        cornerRadius: CGFloat = DesignTokens.radiusL,
        accentColor: Color = CouchFocusRingModifier.defaultAccentColor
    ) {
        self.isFocused = isFocused
        self.cornerRadius = cornerRadius
        self.accentColor = accentColor
    }

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        content
            // Obsidian Specular Bezel: machined top-edge sheen + unified console focus ring
            .overlay {
                if isFocused {
                    shape
                        .inset(by: 1.5)
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    DesignTokens.specularTopEdge,
                                    Color.white.opacity(0.06),
                                    Color.clear
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1.0
                        )
                }
            }
            .overlay {
                shape
                    .strokeBorder(
                        isFocused ? accentColor : DesignTokens.hairline,
                        lineWidth: isFocused ? 2.0 : 1.0
                    )
            }
            .shadow(
                color: isFocused ? Color.black.opacity(0.45) : Color.clear,
                radius: isFocused ? 16 : 0,
                x: 0,
                y: isFocused ? 8 : 0
            )
            .shadow(
                color: isFocused ? accentColor.opacity(0.28) : Color.clear,
                radius: isFocused ? 14 : 0,
                x: 0,
                y: isFocused ? 2 : 0
            )
            .scaleEffect(isFocused ? 1.03 : 1.0)
            .zIndex(isFocused ? 1 : 0)
            .animation(.spring(response: 0.22, dampingFraction: 0.80), value: isFocused)
    }
}

public extension View {
    func couchFocusRing(
        isFocused: Bool,
        cornerRadius: CGFloat = DesignTokens.radiusL,
        accentColor: Color = CouchFocusRingModifier.defaultAccentColor
    ) -> some View {
        modifier(
            CouchFocusRingModifier(
                isFocused: isFocused,
                cornerRadius: cornerRadius,
                accentColor: accentColor
            )
        )
    }
}
