import Foundation

public enum GuideDeduplicationDecision: Equatable, Sendable {
    case pressed(source: InputSource, controllerID: ControllerID)
    case controllerIDHint(ControllerID)
    case released
    case ignored
}

public struct GuideDeduplicator: Sendable {
    private static let timingEpsilon: TimeInterval = 1e-6

    public let deduplicationWindow: TimeInterval
    public private(set) var isLogicallyPressed: Bool = false
    public private(set) var lastDownTimestamp: TimeInterval?
    public private(set) var lastDownSource: InputSource?
    public private(set) var lastUpTimestamp: TimeInterval?
    public private(set) var activeSources: Set<InputSource> = []

    public init(deduplicationWindow: TimeInterval = 0.050) {
        self.deduplicationWindow = max(0.0, deduplicationWindow)
    }

    public mutating func ingest(
        controllerID: ControllerID,
        isPressed: Bool,
        source: InputSource,
        at now: TimeInterval
    ) -> GuideDeduplicationDecision {
        if isPressed {
            if isLogicallyPressed {
                guard let lastDownSource else {
                    activeSources.insert(source)
                    return .ignored
                }

                // Coalesce sibling source delivery while logically pressed (within 50ms window or late duplicate).
                if source != lastDownSource {
                    activeSources.insert(source)
                    if source == .gcController && lastDownSource == .ioHID {
                        return .controllerIDHint(controllerID)
                    }
                }
                return .ignored
            }

            // Not logically pressed: check if a sibling source arrived within 50ms of the previous down
            // (e.g., fast press+release on ioHID followed immediately by delayed gcController down).
            if let lastDownTimestamp,
               let lastDownSource,
               source != lastDownSource,
               now - lastDownTimestamp <= deduplicationWindow + Self.timingEpsilon {
                return .ignored
            }

            isLogicallyPressed = true
            lastDownTimestamp = now
            lastDownSource = source
            activeSources = [source]
            return .pressed(source: source, controllerID: controllerID)
        } else {
            activeSources.remove(source)

            if isLogicallyPressed {
                isLogicallyPressed = false
                lastUpTimestamp = now
                activeSources.removeAll()
                return .released
            }

            return .ignored
        }
    }

    public mutating func reset() {
        isLogicallyPressed = false
        lastDownTimestamp = nil
        lastDownSource = nil
        lastUpTimestamp = nil
        activeSources.removeAll()
    }
}
