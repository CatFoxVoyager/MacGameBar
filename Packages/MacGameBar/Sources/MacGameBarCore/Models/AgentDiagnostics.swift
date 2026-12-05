import Foundation

public enum MenuBarIconState: Equatable, Hashable, Sendable {
    case disconnected
    case connected
    case pulsing

    public var symbolName: String {
        switch self {
        case .disconnected:
            return "gamecontroller"
        case .connected, .pulsing:
            return "gamecontroller.fill"
        }
    }
}

public struct TriggerLogBuffer: Equatable, Sendable {
    public let maxEntries: Int
    public private(set) var entries: [TriggerEvent]

    public init(maxEntries: Int = 50) {
        self.maxEntries = max(1, maxEntries)
        self.entries = []
    }

    public mutating func append(_ event: TriggerEvent) {
        entries.insert(event, at: 0)
        if entries.count > maxEntries {
            entries.removeLast(entries.count - maxEntries)
        }
    }

    public mutating func clear() {
        entries.removeAll(keepingCapacity: false)
    }
}

public struct AgentSettings: Equatable, Sendable {
    public var fallbackChordPreset: FallbackChordPreset
    public var diagnosticSoundEnabled: Bool
    public var diagnosticBannerEnabled: Bool
    public var uiAudioFeedbackEnabled: Bool
    public var hapticFeedbackEnabled: Bool
    public var elevatedOverlayLevel: Bool
    public var xboxBackendKind: XboxStreamingBackendKind
    public var showXboxGuideHint: Bool
    public var hasCompletedOnboarding: Bool
    public var macOSConflictAcknowledged: Bool
    public var steamConflictAcknowledged: Bool
    public var defaultOverlayStyle: DefaultOverlayStyle
    public var tvModeEnabled: Bool
    public var autoDoNotDisturbInGames: Bool

    public static let `default` = AgentSettings()

    public init(
        fallbackChordPreset: FallbackChordPreset = .defaultPreset,
        diagnosticSoundEnabled: Bool = false,
        diagnosticBannerEnabled: Bool = false,
        uiAudioFeedbackEnabled: Bool = true,
        hapticFeedbackEnabled: Bool = true,
        elevatedOverlayLevel: Bool = false,
        xboxBackendKind: XboxStreamingBackendKind = .wkWebView,
        showXboxGuideHint: Bool = true,
        hasCompletedOnboarding: Bool = false,
        macOSConflictAcknowledged: Bool = false,
        steamConflictAcknowledged: Bool = false,
        defaultOverlayStyle: DefaultOverlayStyle = .ultraCompactStrip,
        tvModeEnabled: Bool = false,
        autoDoNotDisturbInGames: Bool = false
    ) {
        self.fallbackChordPreset = fallbackChordPreset
        self.diagnosticSoundEnabled = diagnosticSoundEnabled
        self.diagnosticBannerEnabled = diagnosticBannerEnabled
        self.uiAudioFeedbackEnabled = uiAudioFeedbackEnabled
        self.hapticFeedbackEnabled = hapticFeedbackEnabled
        self.elevatedOverlayLevel = elevatedOverlayLevel
        self.xboxBackendKind = xboxBackendKind
        self.showXboxGuideHint = showXboxGuideHint
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.macOSConflictAcknowledged = macOSConflictAcknowledged
        self.steamConflictAcknowledged = steamConflictAcknowledged
        self.defaultOverlayStyle = defaultOverlayStyle
        self.tvModeEnabled = tvModeEnabled
        self.autoDoNotDisturbInGames = autoDoNotDisturbInGames
    }
}

public enum ApplicationInstallLocation {
    public static func isInstalledInApplications(
        bundlePath: String,
        homeDirectory: String
    ) -> Bool {
        InstallLocationPolicy.evaluate(
            bundlePath: bundlePath,
            homeDirectory: homeDirectory
        ).isInstalledInApplications
    }
}

public struct LoginItemStateController: Sendable {
    private let manager: any LoginItemManaging
    public private(set) var status: LoginItemStatus
    public private(set) var lastErrorDescription: String?

    public var isEnabled: Bool {
        status == .enabled
    }

    public var needsApprovalBanner: Bool {
        status == .requiresApproval
    }

    public init(manager: any LoginItemManaging) {
        self.manager = manager
        self.status = manager.currentStatus()
        self.lastErrorDescription = nil
    }

    @discardableResult
    public mutating func refresh() -> LoginItemStatus {
        status = manager.currentStatus()
        return status
    }

    @discardableResult
    public mutating func setEnabled(_ enabled: Bool) -> LoginItemStatus {
        do {
            try manager.setEnabled(enabled)
            lastErrorDescription = nil
        } catch {
            lastErrorDescription = error.localizedDescription
        }
        status = manager.currentStatus()
        return status
    }

    public func openLoginItemsSettings() {
        manager.openLoginItemsSettings()
    }
}
