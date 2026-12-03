import SwiftUI

public struct CouchFocusRingModifier: ViewModifier {
    public static let defaultAccentColor = Color(red: 0.16, green: 0.84, blue: 0.48)

    public let isFocused: Bool
    public let cornerRadius: CGFloat
    public let accentColor: Color

    public init(
        isFocused: Bool,
        cornerRadius: CGFloat = 16,
        accentColor: Color = CouchFocusRingModifier.defaultAccentColor
    ) {
        self.isFocused = isFocused
        self.cornerRadius = cornerRadius
        self.accentColor = accentColor
    }

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        content
            .overlay {
                shape
                    .strokeBorder(
                        isFocused ? accentColor : Color.white.opacity(0.14),
                        lineWidth: isFocused ? 2.5 : 1.0
                    )
            }
            .overlay {
                if isFocused {
                    shape
                        .inset(by: 2.5)
                        .strokeBorder(Color.white.opacity(0.28), lineWidth: 1.0)
                }
            }
            .shadow(
                color: isFocused ? accentColor.opacity(0.48) : Color.clear,
                radius: isFocused ? 14 : 0,
                x: 0,
                y: isFocused ? 4 : 0
            )
            .scaleEffect(isFocused ? 1.06 : 1.0)
            .zIndex(isFocused ? 1 : 0)
            .animation(.spring(response: 0.22, dampingFraction: 0.78), value: isFocused)
    }
}

public extension View {
    func couchFocusRing(
        isFocused: Bool,
        cornerRadius: CGFloat = 16,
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
