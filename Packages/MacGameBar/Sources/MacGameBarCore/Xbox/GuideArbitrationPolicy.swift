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
        activeXboxStream: XboxActiveStreamSession?
    ) -> GuideArbitrationDecision {
        if overlayPresentation.isVisible {
            return .dismissOverlay
        }

        if activeXboxStream != nil {
            switch triggerKind {
            case .guideShortPress:
                return .passThroughToXboxStream
            case .guideLongPress, .fallbackChord:
                return .summonOverlay
            }
        }

        switch triggerKind {
        case .guideShortPress, .guideLongPress, .fallbackChord:
            return .summonOverlay
        }
    }
}
