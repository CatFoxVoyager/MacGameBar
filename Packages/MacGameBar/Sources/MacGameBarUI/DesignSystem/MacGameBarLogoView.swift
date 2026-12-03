import AppKit
import SwiftUI

public struct MacGameBarLogoView: View {
    private static let cachedImage: NSImage? = {
        if let url = Bundle.main.url(forResource: "MacGameBarLogo", withExtension: "png"),
           let image = NSImage(contentsOf: url) {
            return image
        }
        if let url = Bundle.module.url(forResource: "MacGameBarLogo", withExtension: "png"),
           let image = NSImage(contentsOf: url) {
            return image
        }
        return nil
    }()

    public let size: CGFloat
    public let showBorder: Bool

    public init(size: CGFloat = 32, showBorder: Bool = true) {
        self.size = size
        self.showBorder = showBorder
    }

    public var body: some View {
        let cornerRadius = size * 0.24
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        Group {
            if let image = Self.cachedImage {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fill)
                    .frame(width: size, height: size)
                    .clipShape(shape)
            } else {
                ZStack {
                    shape.fill(DesignTokens.surfaceElevated)
                    Image(systemName: "gamecontroller.fill")
                        .font(.system(size: size * 0.52, weight: .semibold))
                        .foregroundStyle(DesignTokens.accent)
                }
                .frame(width: size, height: size)
            }
        }
        .overlay {
            if showBorder {
                shape
                    .strokeBorder(DesignTokens.hairlineStrong, lineWidth: 1)
            }
        }
        .shadow(color: Color.black.opacity(0.35), radius: 4, x: 0, y: 2)
        .accessibilityHidden(true)
    }
}
