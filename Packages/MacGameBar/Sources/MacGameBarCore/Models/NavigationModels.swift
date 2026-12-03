import Foundation

public enum NavigationDirection: String, Equatable, Hashable, CaseIterable, Sendable {
    case up
    case down
    case left
    case right
}

public enum NavigationButton: String, Equatable, Hashable, CaseIterable, Sendable {
    case a
    case b
    case x
    case y
    case lb
    case rb
}

public enum NavigationInputSignal: Equatable, Sendable {
    case dpadChanged(controllerID: ControllerID, direction: NavigationDirection?)
    /// Normalized left stick axes in `-1.0...1.0`, with positive `y` pointing up.
    case leftStickChanged(controllerID: ControllerID, x: Double, y: Double)
    case buttonChanged(controllerID: ControllerID, button: NavigationButton, isPressed: Bool)
    case resetAllInputs
}

public enum NavigationCommand: Equatable, Sendable {
    case move(NavigationDirection)
    case confirm
    case back
    case secondaryAction
    case expandToggle
    case previousSection
    case nextSection
}

public struct FocusNodeID: Hashable, Sendable, ExpressibleByStringLiteral, CustomStringConvertible {
    public let rawValue: String

    public var description: String {
        rawValue
    }

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public init(stringLiteral value: String) {
        self.rawValue = value
    }
}

public enum FocusZoneLayout: Equatable, Hashable, Sendable {
    case horizontalStrip
    case verticalList
    case grid(columns: Int)
}

public enum XboxGlyphButton: String, Equatable, Hashable, CaseIterable, Sendable {
    case a
    case b
    case x
    case y
    case lb
    case rb
    case dpad
    case leftStick

    public var badgeLabel: String {
        switch self {
        case .a:
            return "A"
        case .b:
            return "B"
        case .x:
            return "X"
        case .y:
            return "Y"
        case .lb:
            return "LB"
        case .rb:
            return "RB"
        case .dpad:
            return "D-Pad"
        case .leftStick:
            return "LS"
        }
    }
}

public struct XboxGlyphPrompt: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let button: XboxGlyphButton
    public let label: String
    public let isEmphasized: Bool

    public init(
        id: String,
        button: XboxGlyphButton,
        label: String,
        isEmphasized: Bool = false
    ) {
        self.id = id
        self.button = button
        self.label = label
        self.isEmphasized = isEmphasized
    }

    public init(
        button: XboxGlyphButton,
        label: String,
        isEmphasized: Bool = false
    ) {
        self.init(
            id: "\(button.rawValue):\(label)",
            button: button,
            label: label,
            isEmphasized: isEmphasized
        )
    }
}

public struct FocusNode: Identifiable, Equatable, Hashable, Sendable {
    public let id: FocusNodeID
    public let title: String
    public let isEnabled: Bool
    public let contextualPrompts: [XboxGlyphPrompt]

    public init(
        id: FocusNodeID,
        title: String,
        isEnabled: Bool = true,
        contextualPrompts: [XboxGlyphPrompt] = []
    ) {
        self.id = id
        self.title = title
        self.isEnabled = isEnabled
        self.contextualPrompts = contextualPrompts
    }
}

public struct FocusZone: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let layout: FocusZoneLayout
    public let nodes: [FocusNode]

    public init(
        id: String,
        title: String,
        layout: FocusZoneLayout,
        nodes: [FocusNode]
    ) {
        self.id = id
        self.title = title
        self.layout = layout
        self.nodes = nodes
    }

    public var firstEnabledNodeID: FocusNodeID? {
        nodes.first(where: \.isEnabled)?.id
    }
}

public struct FocusGraph: Equatable, Sendable {
    public let zones: [FocusZone]
    public let initialFocusID: FocusNodeID?
    public let defaultPrompts: [XboxGlyphPrompt]

    public static let empty = FocusGraph()

    public init(
        zones: [FocusZone] = [],
        initialFocusID: FocusNodeID? = nil,
        defaultPrompts: [XboxGlyphPrompt] = []
    ) {
        self.zones = zones
        self.initialFocusID = initialFocusID
        self.defaultPrompts = defaultPrompts
    }

    public func zoneIndex(for nodeID: FocusNodeID) -> Int? {
        zones.firstIndex { zone in
            zone.nodes.contains { $0.id == nodeID }
        }
    }

    public func node(for nodeID: FocusNodeID) -> FocusNode? {
        for zone in zones {
            if let match = zone.nodes.first(where: { $0.id == nodeID }) {
                return match
            }
        }
        return nil
    }

    public func isNodeEnabled(_ nodeID: FocusNodeID) -> Bool {
        node(for: nodeID)?.isEnabled == true
    }

    public func firstEnabledNodeID(inZoneIndex zoneIndex: Int) -> FocusNodeID? {
        guard zones.indices.contains(zoneIndex) else { return nil }
        return zones[zoneIndex].firstEnabledNodeID
    }

    public func firstEnabledNodeID() -> FocusNodeID? {
        for zone in zones {
            if let enabledID = zone.firstEnabledNodeID {
                return enabledID
            }
        }
        return nil
    }
}

public enum OverlayPresentation: String, Equatable, Hashable, Sendable {
    case hidden
    case ultraCompactStrip
    case compactBar
    case fullScreenHub

    public var isVisible: Bool {
        self != .hidden
    }
}

public enum DefaultOverlayStyle: String, CaseIterable, Identifiable, Equatable, Hashable, Sendable, Codable {
    case ultraCompactStrip
    case compactBar

    public static let defaultStyle: DefaultOverlayStyle = .ultraCompactStrip

    public var id: String {
        rawValue
    }

    public var displayName: String {
        switch self {
        case .ultraCompactStrip:
            return "Ultra-Compact Bar"
        case .compactBar:
            return "Compact Dashboard"
        }
    }

    public var subtitle: String {
        switch self {
        case .ultraCompactStrip:
            return "Floating top strip (Windows Game Bar style) — press Y to expand"
        case .compactBar:
            return "Full dashboard with Active Sessions, Quick Launch, and Continue Playing"
        }
    }

    public var presentation: OverlayPresentation {
        switch self {
        case .ultraCompactStrip:
            return .ultraCompactStrip
        case .compactBar:
            return .compactBar
        }
    }

    public init(persistedRawValue: String?) {
        if let rawValue = persistedRawValue,
           let parsed = DefaultOverlayStyle(rawValue: rawValue) {
            self = parsed
        } else {
            self = .defaultStyle
        }
    }
}

public struct ConfirmationModalState: Equatable, Sendable {
    public let id: String
    public let title: String
    public let message: String
    public let confirmLabel: String
    public let cancelLabel: String
    public let confirmNodeID: FocusNodeID
    public let cancelNodeID: FocusNodeID
    public let isDestructive: Bool
    public let sourceNodeID: FocusNodeID?

    public init(
        id: String,
        title: String,
        message: String,
        confirmLabel: String = "Confirm",
        cancelLabel: String = "Cancel",
        confirmNodeID: FocusNodeID = FocusNodeID(rawValue: "modal.confirm"),
        cancelNodeID: FocusNodeID = FocusNodeID(rawValue: "modal.cancel"),
        isDestructive: Bool = false,
        sourceNodeID: FocusNodeID? = nil
    ) {
        self.id = id
        self.title = title
        self.message = message
        self.confirmLabel = confirmLabel
        self.cancelLabel = cancelLabel
        self.confirmNodeID = confirmNodeID
        self.cancelNodeID = cancelNodeID
        self.isDestructive = isDestructive
        self.sourceNodeID = sourceNodeID
    }
}

public enum OverlayModal: Equatable, Sendable {
    case none
    case confirmation(ConfirmationModalState)

    public var isPresented: Bool {
        if case .none = self {
            return false
        }
        return true
    }
}

public enum FeedbackCue: String, Equatable, Hashable, Sendable {
    case focusMove
    case confirm
    case back
    case modalOpen
    case modalClose
    case boundaryBump
}

public enum AppEffect: Equatable, Sendable {
    case presentOverlay(OverlayPresentation)
    case dismissOverlay
    case setNavigationForwarding(Bool)
    case playFeedback(FeedbackCue)
    case scheduleTimer(deadline: TimeInterval)
    case cancelTimers
    case activateNode(nodeID: FocusNodeID, button: NavigationButton)
    case confirmModal(modalID: String, sourceNodeID: FocusNodeID?)
    case cancelModal(modalID: String)
}
