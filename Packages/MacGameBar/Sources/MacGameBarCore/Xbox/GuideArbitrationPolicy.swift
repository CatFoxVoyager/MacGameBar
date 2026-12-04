import Foundation

public enum GuideArbitrationDecision: Equatable, Hashable, Sendable {
    case summonOverlay
    case dismissOverlay
    case passThroughToXboxStream
}

public enum GuideArbitrationPolicy: Sendable {
    public static func decide(
        triggerKind: TriggerKind,
        overlayPresentation: OverlayPresentation,
        activeXboxStream: XboxActiveStreamSession?,
        hasActiveGameSession: Bool = false,
        fallbackChordEnabled: Bool = true
    ) -> GuideArbitrationDecision {
        if overlayPresentation.isVisible {
            return .dismissOverlay
        }

        let isInActiveGame = activeXboxStream != nil || hasActiveGameSession
        if isInActiveGame {
            switch triggerKind {
            case .fallbackChord:
                return .summonOverlay
            case .guideLongPress:
                return fallbackChordEnabled ? .passThroughToXboxStream : .summonOverlay
            case .guideShortPress:
                return .passThroughToXboxStream
            }
        }

        switch triggerKind {
        case .guideShortPress, .guideLongPress, .fallbackChord:
            return .summonOverlay
        }
    }
}
