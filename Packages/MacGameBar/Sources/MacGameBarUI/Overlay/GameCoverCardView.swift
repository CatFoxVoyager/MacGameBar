import AppKit
import SwiftUI
import MacGameBarCore
import MacGameBarMacOS

public struct GameCoverCardView: View {
    public static let cardWidth: CGFloat = 132
    public static let cardHeight: CGFloat = 184
    public static let cardCornerRadius: CGFloat = DesignTokens.radiusM
    public static let steamAccentColor = DesignTokens.ecosystemSteam
    public static let xboxCloudAccentColor = DesignTokens.ecosystemXbox
    public static let xboxRemotePlayAccentColor = DesignTokens.ecosystemRemote

    public let game: GameCatalogItem
    public let artworkCache: ArtworkCacheService
    public let isFocused: Bool
    public let cardWidth: CGFloat
    public let cardHeight: CGFloat
    public let subtitleBadge: String?
    public let isTVMode: Bool
    public let livePreviewImage: NSImage?
    public let onActivate: () -> Void

    @State private var loadedImage: NSImage?

    public init(
        game: GameCatalogItem,
        artworkCache: ArtworkCacheService,
        isFocused: Bool,
        cardWidth: CGFloat = GameCoverCardView.cardWidth,
        cardHeight: CGFloat = GameCoverCardView.cardHeight,
        subtitleBadge: String? = nil,
        isTVMode: Bool = false,
        livePreviewImage: NSImage? = nil,
        onActivate: @escaping () -> Void
    ) {
        self.game = game
        self.artworkCache = artworkCache
        self.isFocused = isFocused
        self.cardWidth = cardWidth
        self.cardHeight = cardHeight
        self.subtitleBadge = subtitleBadge
        self.isTVMode = isTVMode
        self.livePreviewImage = livePreviewImage
        self.onActivate = onActivate
    }

    public var body: some View {
        let displayedImage = livePreviewImage ?? loadedImage ?? artworkCache.cachedImage(for: game.artwork.cacheKey)
        let cornerRadius = resolvedCornerRadius
        let cardShape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        Button(action: onActivate) {
            ZStack(alignment: .bottomLeading) {
                if let image = displayedImage {
                    artworkLayer(image: image)
                } else {
                    architecturalFallbackLayer
                }

                VStack {
                    HStack(spacing: DesignTokens.spaceXS) {
                        if livePreviewImage != nil {
                            liveStreamBadge
                        }
                        Spacer(minLength: 0)
                        ecosystemPill
                    }
                    .padding(.top, DesignTokens.spaceS)
                    .padding(.horizontal, DesignTokens.spaceS)

                    Spacer(minLength: 0)
                }

                VStack(alignment: .leading, spacing: DesignTokens.spaceXS) {
                    if let subtitleBadge, !subtitleBadge.isEmpty {
                        customSubtitleBadge(subtitleBadge)
                    } else if game.lastPlayed != nil && isFocused {
                        recentBadge
                    }

                    Text(game.title)
                        .font(.system(size: titleFontSize, weight: .semibold))
                        .foregroundStyle(DesignTokens.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .shadow(color: Color.black.opacity(0.65), radius: 2, x: 0, y: 1)
                }
                .padding(.horizontal, DesignTokens.space12)
                .padding(.bottom, DesignTokens.space12)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(width: cardWidth, height: cardHeight)
            .clipShape(cardShape)
        }
        .buttonStyle(.plain)
        // Unified Obsidian Console focus ring across all ecosystems
        .couchFocusRing(
            isFocused: isFocused,
            cornerRadius: cornerRadius,
            accentColor: DesignTokens.accent,
            isTVMode: isTVMode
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
        isLargeCard ? DesignTokens.radiusL : Self.cardCornerRadius
    }

    private var titleFontSize: CGFloat {
        if isTVMode {
            return isLargeCard ? 19 : 16
        }
        return isLargeCard ? 15 : 13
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

    private var ecosystemDotColor: Color {
        switch game.ecosystem {
        case .steam:
            return DesignTokens.ecosystemSteam
        case .xboxCloud:
            return DesignTokens.ecosystemXbox
        case .xboxRemotePlay:
            return DesignTokens.ecosystemRemote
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
                    Color.clear,
                    DesignTokens.canvasBase.opacity(0.32),
                    DesignTokens.canvasBase.opacity(0.92)
                ],
                startPoint: .center,
                endPoint: .bottom
            )
        }
    }

    private var architecturalFallbackLayer: some View {
        let palette = fallbackSurfaceColors

        return ZStack {
            LinearGradient(
                colors: [palette.top, palette.bottom],
                startPoint: .top,
                endPoint: .bottom
            )

            Image(systemName: ecosystemSymbolName)
                .font(.system(size: isLargeCard ? 42 : 34, weight: .medium))
                .foregroundStyle(DesignTokens.textPrimary.opacity(0.11))
                .offset(y: isLargeCard ? -16 : -12)

            LinearGradient(
                colors: [
                    Color.clear,
                    DesignTokens.canvasBase.opacity(0.55)
                ],
                startPoint: .center,
                endPoint: .bottom
            )
        }
    }

    private var liveStreamBadge: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(DesignTokens.accentBright)
                .frame(width: 6, height: 6)
            Text("LIVE")
                .font(.system(size: 10, weight: .bold))
                .tracking(0.5)
                .foregroundStyle(DesignTokens.textPrimary)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(
            Capsule(style: .continuous)
                .fill(DesignTokens.canvasBase.opacity(0.78))
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(DesignTokens.accentBorder, lineWidth: 1)
        )
    }

    private var ecosystemPill: some View {
        HStack(spacing: DesignTokens.spaceXS) {
            Circle()
                .fill(ecosystemDotColor)
                .frame(width: 5, height: 5)

            Text(ecosystemBadgeLabel)
                .font(DesignTokens.microFont)
                .foregroundStyle(DesignTokens.textPrimary.opacity(0.90))
        }
        .padding(.horizontal, DesignTokens.spaceS)
        .padding(.vertical, DesignTokens.spaceXS)
        .background(
            Capsule(style: .continuous)
                .fill(DesignTokens.canvasBase.opacity(0.74))
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(DesignTokens.hairline, lineWidth: 0.75)
        )
    }

    private func customSubtitleBadge(_ badge: String) -> some View {
        Text(LocalizedStringKey(badge))
            .font(DesignTokens.microFont)
            .foregroundStyle(DesignTokens.accentBright)
            .lineLimit(1)
            .padding(.horizontal, DesignTokens.spaceS)
            .padding(.vertical, 2)
            .background(
                Capsule(style: .continuous)
                    .fill(DesignTokens.canvasBase.opacity(0.78))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(DesignTokens.accentBorder, lineWidth: 0.75)
            )
    }

    private var recentBadge: some View {
        HStack(spacing: DesignTokens.spaceXS) {
            Circle()
                .fill(DesignTokens.accent)
                .frame(width: 5, height: 5)

            Text("Recent")
                .font(DesignTokens.microFont)
                .foregroundStyle(DesignTokens.textPrimary)
        }
        .padding(.horizontal, DesignTokens.spaceS)
        .padding(.vertical, 2)
        .background(
            Capsule(style: .continuous)
                .fill(DesignTokens.canvasBase.opacity(0.76))
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(DesignTokens.accentBorder, lineWidth: 0.75)
        )
    }

    private var fallbackSurfaceColors: (top: Color, bottom: Color) {
        switch game.ecosystem {
        case .xboxCloud:
            return DesignTokens.xboxCloudFallback
        case .xboxRemotePlay:
            return DesignTokens.xboxRemoteFallback
        case .steam:
            return Self.steamFallbackSurfaceColors(for: game.id)
        }
    }

    private static func steamFallbackSurfaceColors(for identifier: String) -> (top: Color, bottom: Color) {
        let palettes = DesignTokens.coverFallbackPalettes
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in identifier.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        let index = Int(hash % UInt64(palettes.count))
        return palettes[index]
    }
}
