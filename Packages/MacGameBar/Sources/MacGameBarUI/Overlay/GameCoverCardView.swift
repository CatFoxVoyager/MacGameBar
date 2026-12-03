import AppKit
import SwiftUI
import MacGameBarCore
import MacGameBarMacOS

public struct GameCoverCardView: View {
    public static let cardWidth: CGFloat = 112
    public static let cardHeight: CGFloat = 158
    public static let cardCornerRadius: CGFloat = 14
    public static let steamAccentColor = Color(red: 0.30, green: 0.62, blue: 0.98)
    public static let xboxCloudAccentColor = Color(red: 0.16, green: 0.84, blue: 0.48)
    public static let xboxRemotePlayAccentColor = Color(red: 0.22, green: 0.78, blue: 0.62)

    public let game: GameCatalogItem
    public let artworkCache: ArtworkCacheService
    public let isFocused: Bool
    public let cardWidth: CGFloat
    public let cardHeight: CGFloat
    public let subtitleBadge: String?
    public let onActivate: () -> Void

    @State private var loadedImage: NSImage?

    public init(
        game: GameCatalogItem,
        artworkCache: ArtworkCacheService,
        isFocused: Bool,
        cardWidth: CGFloat = GameCoverCardView.cardWidth,
        cardHeight: CGFloat = GameCoverCardView.cardHeight,
        subtitleBadge: String? = nil,
        onActivate: @escaping () -> Void
    ) {
        self.game = game
        self.artworkCache = artworkCache
        self.isFocused = isFocused
        self.cardWidth = cardWidth
        self.cardHeight = cardHeight
        self.subtitleBadge = subtitleBadge
        self.onActivate = onActivate
    }

    public var body: some View {
        let displayedImage = loadedImage ?? artworkCache.cachedImage(for: game.artwork.cacheKey)
        let cornerRadius = resolvedCornerRadius
        let cardShape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        Button(action: onActivate) {
            ZStack(alignment: .bottomLeading) {
                if let image = displayedImage {
                    artworkLayer(image: image)
                } else {
                    typographicFallbackLayer
                }

                VStack {
                    HStack {
                        Spacer(minLength: 0)
                        ecosystemPill
                    }
                    .padding(.top, isLargeCard ? 10 : 8)
                    .padding(.trailing, isLargeCard ? 10 : 8)

                    Spacer(minLength: 0)
                }

                VStack(alignment: .leading, spacing: isLargeCard ? 6 : 5) {
                    if let subtitleBadge, !subtitleBadge.isEmpty {
                        customSubtitleBadge(subtitleBadge)
                    } else if game.lastPlayed != nil && isFocused {
                        recentBadge
                    }

                    Text(game.title)
                        .font(.system(size: titleFontSize(hasArtwork: displayedImage != nil), weight: .bold))
                        .foregroundStyle(Color.white)
                        .lineLimit(displayedImage == nil ? 3 : 2)
                        .multilineTextAlignment(.leading)
                        .shadow(color: Color.black.opacity(0.85), radius: 2, x: 0, y: 1)
                }
                .padding(.horizontal, isLargeCard ? 12 : 10)
                .padding(.bottom, isLargeCard ? 12 : 10)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(width: cardWidth, height: cardHeight)
            .clipShape(cardShape)
        }
        .buttonStyle(.plain)
        .couchFocusRing(
            isFocused: isFocused,
            cornerRadius: cornerRadius,
            accentColor: ecosystemAccentColor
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

    private var isLargeCard: Bool {
        cardWidth >= 150
    }

    private var resolvedCornerRadius: CGFloat {
        isLargeCard ? 16 : Self.cardCornerRadius
    }

    private func titleFontSize(hasArtwork: Bool) -> CGFloat {
        if isLargeCard {
            return 15
        }
        return hasArtwork ? 12 : 13
    }

    private var ecosystemAccentColor: Color {
        switch game.ecosystem {
        case .steam:
            return Self.steamAccentColor
        case .xboxCloud:
            return Self.xboxCloudAccentColor
        case .xboxRemotePlay:
            return Self.xboxRemotePlayAccentColor
        }
    }

    private var ecosystemBadgeLabel: LocalizedStringKey {
        switch game.ecosystem {
        case .steam:
            return "Steam"
        case .xboxCloud:
            return "Xbox Cloud"
        case .xboxRemotePlay:
            return "Remote Play"
        }
    }

    private var ecosystemSymbolName: String {
        switch game.ecosystem {
        case .steam:
            return game.launchTarget == .steamBigPicture ? "tv.fill" : "gamecontroller.fill"
        case .xboxCloud:
            return "cloud.fill"
        case .xboxRemotePlay:
            return "tv.and.mediabox"
        }
    }

    private func artworkLayer(image: NSImage) -> some View {
        ZStack(alignment: .bottom) {
            Image(nsImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: cardWidth, height: cardHeight)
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
        let palette = fallbackGradientColors

        return ZStack {
            LinearGradient(
                colors: [palette.top, palette.bottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Image(systemName: ecosystemSymbolName)
                .font(.system(size: isLargeCard ? 46 : 36, weight: .bold))
                .foregroundStyle(Color.white.opacity(0.18))
                .offset(y: isLargeCard ? -18 : -14)

            LinearGradient(
                colors: [
                    Color.clear,
                    Color.black.opacity(0.46)
                ],
                startPoint: .center,
                endPoint: .bottom
            )
        }
    }

    private var ecosystemPill: some View {
        Text(ecosystemBadgeLabel)
            .font(.system(size: isLargeCard ? 11 : 10, weight: .bold))
            .foregroundStyle(Color.white.opacity(0.92))
            .padding(.horizontal, isLargeCard ? 8 : 7)
            .padding(.vertical, 3)
            .background(
                Capsule(style: .continuous)
                    .fill(Color.black.opacity(0.52))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(ecosystemAccentColor.opacity(0.55), lineWidth: 0.75)
            )
    }

    private func customSubtitleBadge(_ badge: String) -> some View {
        Text(LocalizedStringKey(badge))
            .font(.system(size: isLargeCard ? 11 : 10, weight: .bold))
            .foregroundStyle(ecosystemAccentColor)
            .lineLimit(1)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(
                Capsule(style: .continuous)
                    .fill(Color.black.opacity(0.68))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(ecosystemAccentColor.opacity(0.65), lineWidth: 0.75)
            )
    }

    private var recentBadge: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(ecosystemAccentColor)
                .frame(width: 5, height: 5)

            Text("Recent")
                .font(.system(size: isLargeCard ? 11 : 10, weight: .bold))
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
                .strokeBorder(ecosystemAccentColor.opacity(0.65), lineWidth: 0.75)
        )
    }

    private var fallbackGradientColors: (top: Color, bottom: Color) {
        switch game.ecosystem {
        case .xboxCloud:
            return (
                Color(red: 0.09, green: 0.36, blue: 0.23),
                Color(red: 0.04, green: 0.14, blue: 0.10)
            )
        case .xboxRemotePlay:
            return (
                Color(red: 0.09, green: 0.33, blue: 0.35),
                Color(red: 0.04, green: 0.13, blue: 0.16)
            )
        case .steam:
            return Self.steamFallbackGradientColors(for: game.id)
        }
    }

    private static func steamFallbackGradientColors(for identifier: String) -> (top: Color, bottom: Color) {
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
