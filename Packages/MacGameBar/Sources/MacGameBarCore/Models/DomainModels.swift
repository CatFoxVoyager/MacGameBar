import Foundation

public struct ControllerID: Hashable, Sendable, CustomStringConvertible {
    public let rawValue: String

    public var description: String {
        rawValue
    }

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public init(hidVendorID: Int, locationID: UInt32, fallbackName: String) {
        let vendorHex = String(format: "%04x", hidVendorID)
        if locationID != 0 {
            let locationHex = String(format: "%08x", locationID)
            self.rawValue = "hid:\(vendorHex):\(locationHex)"
        } else {
            let trimmedName = fallbackName.trimmingCharacters(in: .whitespacesAndNewlines)
            let suffix = trimmedName.isEmpty ? "unknown" : trimmedName.lowercased()
            self.rawValue = "hid:\(vendorHex):\(suffix)"
        }
    }
}

public enum ControllerTransport: String, Equatable, Hashable, Sendable, Codable {
    case bluetoothLE
    case bluetooth
    case usb
    case unknown

    public var displayLabel: String {
        switch self {
        case .bluetoothLE:
            return "BLE"
        case .bluetooth:
            return "BT"
        case .usb:
            return "USB"
        case .unknown:
            return "Unknown"
        }
    }

    public init(hidTransportString: String) {
        let normalized = hidTransportString
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        if normalized.contains("bluetoothlowenergy")
            || normalized.contains("bluetooth low energy")
            || normalized == "ble"
            || normalized.contains("bluetoothle") {
            self = .bluetoothLE
        } else if normalized.contains("bluetooth") {
            self = .bluetooth
        } else if normalized.contains("usb") {
            self = .usb
        } else {
            self = .unknown
        }
    }
}

public enum ControllerBatteryState: String, Equatable, Hashable, Sendable, Codable {
    case unknown
    case discharging
    case charging
    case full
}

public enum ControllerBatteryPolicy: Sendable {
    /// Filters out Apple GameController's uninitialized/unsupported sentinel (`batteryLevel == 0.0`
    /// with `batteryState == .unknown` / `-1`), which otherwise displays a misleading `0%` badge.
    public static func resolvedLevel(
        rawLevel: Float,
        state: ControllerBatteryState
    ) -> Float? {
        if rawLevel < 0 {
            return nil
        }
        if state == .unknown && rawLevel <= 0.001 {
            return nil
        }
        return min(max(rawLevel, 0.0), 1.0)
    }
}

public struct ControllerSnapshot: Identifiable, Equatable, Sendable {
    public let id: ControllerID
    public let name: String
    public let transport: ControllerTransport
    public let batteryLevel: Float?
    public let batteryState: ControllerBatteryState
    public let isActive: Bool

    public init(
        id: ControllerID,
        name: String,
        transport: ControllerTransport,
        batteryLevel: Float? = nil,
        batteryState: ControllerBatteryState = .unknown,
        isActive: Bool = false
    ) {
        self.id = id
        self.name = name
        self.transport = transport
        self.batteryLevel = batteryLevel
        self.batteryState = batteryState
        self.isActive = isActive
    }

    public var batteryPercentage: Int? {
        guard let batteryLevel else { return nil }
        let clamped = min(max(batteryLevel, 0.0), 1.0)
        return Int((clamped * 100.0).rounded())
    }
}

public enum ChordButton: String, Hashable, CaseIterable, Sendable, Codable {
    case view
    case menu
    case leftShoulder
    case rightShoulder
    case leftThumbstickButton
}

public enum FallbackChordPreset: String, CaseIterable, Identifiable, Sendable, Codable {
    case lbRbViewMenu
    case viewMenu
    case lbRbView
    case lbRbMenu
    case menuL3
    case disabled

    public static let defaultPreset: FallbackChordPreset = .lbRbViewMenu

    public var id: String {
        rawValue
    }

    public var requiredButtons: Set<ChordButton> {
        switch self {
        case .lbRbViewMenu:
            return [.leftShoulder, .rightShoulder, .view, .menu]
        case .viewMenu:
            return [.view, .menu]
        case .lbRbView:
            return [.leftShoulder, .rightShoulder, .view]
        case .lbRbMenu:
            return [.leftShoulder, .rightShoulder, .menu]
        case .menuL3:
            return [.menu, .leftThumbstickButton]
        case .disabled:
            return []
        }
    }

    public var displayName: String {
        switch self {
        case .lbRbViewMenu:
            return "LB + RB + View + Menu (Moonlight)"
        case .viewMenu:
            return "View + Menu"
        case .lbRbView:
            return "LB + RB + View"
        case .lbRbMenu:
            return "LB + RB + Menu"
        case .menuL3:
            return "Menu + L3"
        case .disabled:
            return "Disabled"
        }
    }

    public init(persistedRawValue: String?) {
        if let rawValue = persistedRawValue,
           let parsed = FallbackChordPreset(rawValue: rawValue) {
            self = parsed
        } else {
            self = .defaultPreset
        }
    }
}

public enum InputSource: String, Equatable, Hashable, Sendable, Codable {
    case gcController
    case ioHID

    public var displayName: String {
        switch self {
        case .gcController:
            return "GCController"
        case .ioHID:
            return "IOHIDManager"
        }
    }
}

public enum TriggerKind: Equatable, Hashable, Sendable {
    case guideShortPress
    case guideLongPress
    case fallbackChord(FallbackChordPreset)

    public var displayName: String {
        switch self {
        case .guideShortPress:
            return "Guide (Short Press)"
        case .guideLongPress:
            return "Guide (Long Press)"
        case .fallbackChord(let preset):
            return "Fallback Chord (\(preset.displayName))"
        }
    }
}

public struct TriggerEvent: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let kind: TriggerKind
    public let source: InputSource
    public let controllerID: ControllerID
    public let controllerName: String
    public let timestamp: Date
    public let holdDurationMs: Int

    public init(
        id: UUID = UUID(),
        kind: TriggerKind,
        source: InputSource,
        controllerID: ControllerID,
        controllerName: String,
        timestamp: Date = Date(),
        holdDurationMs: Int
    ) {
        self.id = id
        self.kind = kind
        self.source = source
        self.controllerID = controllerID
        self.controllerName = controllerName
        self.timestamp = timestamp
        self.holdDurationMs = holdDurationMs
    }
}

public enum RawInputSignal: Equatable, Sendable {
    case guideButtonChanged(
        controllerID: ControllerID,
        isPressed: Bool,
        source: InputSource,
        transportHint: ControllerTransport?
    )
    case chordButtonChanged(
        controllerID: ControllerID,
        button: ChordButton,
        isPressed: Bool
    )
    case controllerDisconnected(controllerID: ControllerID)
    case systemDidWake
}
