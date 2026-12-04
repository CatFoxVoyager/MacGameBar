import SwiftUI

public enum DesignTokens {
    // MARK: - Obsidian Console Palette (Warm Graphite + Single Matte Emerald Accent)

    public static let canvasBase = Color(hex: 0x141416)
    public static let canvasOverlayTint = Color(hex: 0x161618).opacity(0.76)
    public static let surface = Color(hex: 0x1F1F23)
    public static let surfaceElevated = Color(hex: 0x28282E)
    public static let surfaceSubtle = Color(hex: 0x18181B)

    public static let hairline = Color.white.opacity(0.10)
    public static let hairlineStrong = Color.white.opacity(0.18)
    public static let specularTopEdge = Color.white.opacity(0.26)

    // Single refined brand accent (Xbox Heritage Matte Emerald — never neon #00FF88)
    public static let accent = Color(hex: 0x22A85B)
    public static let accentBright = Color(hex: 0x2DC46E)
    public static let accentMuted = Color(hex: 0x22A85B).opacity(0.16)
    public static let accentBorder = Color(hex: 0x22A85B).opacity(0.45)

    // Warm ivory & stone neutrals (WCAG AA/AAA contrast on warm graphite)
    public static let textPrimary = Color(hex: 0xF5F4F0)
    public static let textSecondary = Color(hex: 0xA3A19A)
    public static let textTertiary = Color(hex: 0x72706B)

    // Restrained semantic tokens
    public static let semanticSuccess = Color(hex: 0x22A85B)
    public static let semanticWarning = Color(hex: 0xE59A38)
    public static let semanticDanger = Color(hex: 0xDF4F4F)
    public static let semanticInfo = Color(hex: 0x5B92D6)

    // Subtle ecosystem tints (restrained, never rainbow neon)
    public static let ecosystemSteam = Color(hex: 0x7BA3D0)
    public static let ecosystemXbox = Color(hex: 0x22A85B)
    public static let ecosystemRemote = Color(hex: 0x38A392)
    public static let ecosystemHub = Color(hex: 0x9B9992)

    // Sculpted Xbox hardware button tones (muted physical caps)
    public static let buttonA = Color(hex: 0x22A85B)
    public static let buttonB = Color(hex: 0xD64B4B)
    public static let buttonX = Color(hex: 0x3D7DD6)
    public static let buttonY = Color(hex: 0xD99626)

    // Matte architectural placeholder pairs (zero purple-blue gradients)
    public static let coverFallbackPalettes: [(top: Color, bottom: Color)] = [
        (Color(hex: 0x26262B), Color(hex: 0x17171A)),
        (Color(hex: 0x292521), Color(hex: 0x181614)),
        (Color(hex: 0x1E2723), Color(hex: 0x141917)),
        (Color(hex: 0x21262B), Color(hex: 0x15181C)),
        (Color(hex: 0x292221), Color(hex: 0x181515)),
        (Color(hex: 0x252623), Color(hex: 0x161715))
    ]

    public static let xboxCloudFallback = (top: Color(hex: 0x1B3124), bottom: Color(hex: 0x131B16))
    public static let xboxRemoteFallback = (top: Color(hex: 0x1B2F2D), bottom: Color(hex: 0x131A1A))

    // MARK: - Strict 8pt Spacing Grid

    public static let spaceXS: CGFloat = 4
    public static let spaceS: CGFloat = 8
    public static let space12: CGFloat = 12
    public static let spaceM: CGFloat = 16
    public static let spaceL: CGFloat = 24
    public static let spaceXL: CGFloat = 32
    public static let spaceXXL: CGFloat = 48

    // MARK: - Consistent Corner Radii

    public static let radiusS: CGFloat = 8
    public static let radiusM: CGFloat = 12
    public static let radiusL: CGFloat = 16
    public static let radiusXL: CGFloat = 24

    // MARK: - Typography Scale (SF Pro + Tabular Numerals)

    public static let displayFont = Font.system(size: 24, weight: .bold, design: .default)
    public static let titleFont = Font.system(size: 20, weight: .bold, design: .default)
    public static let headingFont = Font.system(size: 16, weight: .semibold, design: .default)
    public static let subheadingFont = Font.system(size: 14, weight: .semibold, design: .default)
    public static let bodyFont = Font.system(size: 13, weight: .medium, design: .default)
    public static let captionFont = Font.system(size: 12, weight: .medium, design: .default)
    public static let microFont = Font.system(size: 11, weight: .semibold, design: .default)
    public static let clockCompactFont = Font.system(size: 15, weight: .semibold, design: .default).monospacedDigit()
    public static let clockHubFont = Font.system(size: 16, weight: .semibold, design: .default).monospacedDigit()
}

public struct DesignMetrics: Equatable, Sendable {
    public let isTVMode: Bool

    public init(isTVMode: Bool) {
        self.isTVMode = isTVMode
    }

    public var displayFont: Font {
        .system(size: isTVMode ? 30 : 24, weight: .bold, design: .default)
    }

    public var titleFont: Font {
        .system(size: isTVMode ? 25 : 20, weight: .bold, design: .default)
    }

    public var headingFont: Font {
        .system(size: isTVMode ? 20 : 16, weight: .semibold, design: .default)
    }

    public var subheadingFont: Font {
        .system(size: isTVMode ? 17 : 14, weight: .semibold, design: .default)
    }

    public var bodyFont: Font {
        .system(size: isTVMode ? 16 : 13, weight: .medium, design: .default)
    }

    public var captionFont: Font {
        .system(size: isTVMode ? 14 : 12, weight: .medium, design: .default)
    }

    public var microFont: Font {
        .system(size: isTVMode ? 13 : 11, weight: .semibold, design: .default)
    }

    public var clockFont: Font {
        .system(size: isTVMode ? 19 : 15, weight: .semibold, design: .default).monospacedDigit()
    }

    public var logoSizeCompact: CGFloat { isTVMode ? 42 : 32 }
    public var logoSizeHub: CGFloat { isTVMode ? 46 : 36 }
    public var logoSizeStrip: CGFloat { isTVMode ? 44 : 36 }

    public var hubColumns: Int { isTVMode ? 4 : 5 }
    public var hubCardWidth: CGFloat { isTVMode ? 216 : 168 }
    public var hubCardHeight: CGFloat { isTVMode ? 300 : 234 }
    public var compactCardWidth: CGFloat { isTVMode ? 156 : 132 }
    public var compactCardHeight: CGFloat { isTVMode ? 216 : 184 }
    public var hubGridSpacing: CGFloat { isTVMode ? 28 : 24 }

    public var stripTileMinHeight: CGFloat { isTVMode ? 56 : 44 }
    public var stripIconBoxSize: CGFloat { isTVMode ? 34 : 28 }
    public var stripIconFontSize: CGFloat { isTVMode ? 16 : 13 }
    public var stripPromptBarHeight: CGFloat { isTVMode ? 42 : 32 }

    public var focusLineWidth: CGFloat { isTVMode ? 3.0 : 2.0 }
}

public extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let red = Double((hex >> 16) & 0xFF) / 255.0
        let green = Double((hex >> 8) & 0xFF) / 255.0
        let blue = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }
}
