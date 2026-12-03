import AppKit
import SwiftUI
import MacGameBarCore
import MacGameBarMacOS

public struct GameCoverCardView: View {
    public static let cardWidth: CGFloat = 112
    public static let cardHeight: CGFloat = 158
    public static let cardCornerRadius: CGFloat = 14
    public static let steamAccentColor = Color(red: 0.30, green: 0.62, blue: 0.98)

    public let game: GameCatalogItem
    public let artworkCache: ArtworkCacheService
    public let isFocused: Bool
    public let onActivate: () -> Void

    @State private var loadedImage: NSImage?

    public init(
        game: GameCatalogItem,
        artworkCache: ArtworkCacheService,
        isFocused: Bool,
        onActivate: @escaping () -> Void
    ) {
        self.game = game
        self.artworkCache = artworkCache
        self.isFocused = isFocused
        self.onActivate = onActivate
    }

    public var body: some View {
        let displayedImage = loadedImage ?? artworkCache.cachedImage(for: game.artwork.cacheKey)
        let cardShape = RoundedRectangle(cornerRadius: Self.cardCornerRadius, style: .continuous)

        Button(action: onActivate) {
            ZStack(alignment: .bottomLeading) {
                if let image = displayedImage {
                    artworkLayer(image: image)
                } else {
                    typographicFallbackLayer
                }

                VStack(alignment: .leading, spacing: 5) {
                    if game.lastPlayed != nil && isFocused {
                        recentBadge
                    }

                    Text(game.title)
                        .font(.system(size: displayedImage == nil ? 13 : 12, weight: .bold))
                        .foregroundStyle(Color.white)
                        .lineLimit(displayedImage == nil ? 3 : 2)
                        .multilineTextAlignment(.leading)
                        .shadow(color: Color.black.opacity(0.85), radius: 2, x: 0, y: 1)
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(width: Self.cardWidth, height: Self.cardHeight)
            .clipShape(cardShape)
        }
        .buttonStyle(.plain)
        .couchFocusRing(
            isFocused: isFocused,
            cornerRadius: Self.cardCornerRadius,
            accentColor: Self.steamAccentColor
        )
        .accessibilityLabel(Text(game.title))
        .task(id: game.artwork) {
            if let cached = artworkCache.cachedImage(for: game.artwork.cacheKey) {
                loadedImage = cached
                return
            }

            loadedImage = nil
            let image = await artworkCache.loadImage(for: game.artwork)
            guard !Task.isCancelled else { return }
            loadedImage = image
        }
    }

    private func artworkLayer(image: NSImage) -> some View {
        ZStack(alignment: .bottom) {
            Image(nsImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: Self.cardWidth, height: Self.cardHeight)
                .clipped()

            LinearGradient(
                colors: [
                    Color.black.opacity(0.0),
                    Color.black.opacity(0.28),
                    Color.black.opacity(0.88)
                ],
                startPoint: .center,
                endPoint: .bottom
            )
        }
    }

    private var typographicFallbackLayer: some View {
        let palette = Self.fallbackGradientColors(for: game.id)

        return ZStack {
            LinearGradient(
                colors: [palette.top, palette.bottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Image(systemName: "gamecontroller.fill")
                .font(.system(size: 36, weight: .bold))
                .foregroundStyle(Color.white.opacity(0.16))
                .offset(y: -14)

            VStack {
                HStack {
                    Spacer(minLength: 0)
                    Text("Steam")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Color.white.opacity(0.86))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color.black.opacity(0.32))
                        )
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.75)
                        )
                }
                .padding(.top, 8)
                .padding(.trailing, 8)

                Spacer(minLength: 0)
            }

            LinearGradient(
                colors: [
                    Color.clear,
                    Color.black.opacity(0.42)
                ],
                startPoint: .center,
                endPoint: .bottom
            )
        }
    }

    private var recentBadge: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(CouchFocusRingModifier.defaultAccentColor)
                .frame(width: 5, height: 5)

            Text("Recent")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Color.white.opacity(0.95))
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(
            Capsule(style: .continuous)
                .fill(Color.black.opacity(0.62))
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(CouchFocusRingModifier.defaultAccentColor.opacity(0.65), lineWidth: 0.75)
        )
    }

    private static func fallbackGradientColors(for identifier: String) -> (top: Color, bottom: Color) {
        let palettes: [(Color, Color)] = [
            (
                Color(red: 0.14, green: 0.24, blue: 0.42),
                Color(red: 0.07, green: 0.11, blue: 0.20)
            ),
            (
                Color(red: 0.20, green: 0.18, blue: 0.42),
                Color(red: 0.09, green: 0.08, blue: 0.20)
            ),
            (
                Color(red: 0.10, green: 0.30, blue: 0.36),
                Color(red: 0.05, green: 0.13, blue: 0.18)
            ),
            (
                Color(red: 0.12, green: 0.31, blue: 0.25),
                Color(red: 0.06, green: 0.14, blue: 0.12)
            ),
            (
                Color(red: 0.27, green: 0.21, blue: 0.38),
                Color(red: 0.12, green: 0.09, blue: 0.18)
            ),
            (
                Color(red: 0.17, green: 0.25, blue: 0.34),
                Color(red: 0.08, green: 0.11, blue: 0.16)
            )
        ]

        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in identifier.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        let index = Int(hash % UInt64(palettes.count))
        return palettes[index]
    }
}
