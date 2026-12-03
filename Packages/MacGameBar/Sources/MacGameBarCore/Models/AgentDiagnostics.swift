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

    public static let `default` = AgentSettings()

    public init(
        fallbackChordPreset: FallbackChordPreset = .viewMenu,
        diagnosticSoundEnabled: Bool = false,
        diagnosticBannerEnabled: Bool = false
    ) {
        self.fallbackChordPreset = fallbackChordPreset
        self.diagnosticSoundEnabled = diagnosticSoundEnabled
        self.diagnosticBannerEnabled = diagnosticBannerEnabled
    }
}

public enum ApplicationInstallLocation {
    public static func isInstalledInApplications(
        bundlePath: String,
        homeDirectory: String
    ) -> Bool {
        let normalizedBundlePath = URL(fileURLWithPath: bundlePath).standardizedFileURL.path
        let systemApplicationsPrefix = "/Applications/"
        let userApplicationsPrefix = URL(fileURLWithPath: homeDirectory)
            .standardizedFileURL
            .appendingPathComponent("Applications", isDirectory: true)
            .path + "/"

        return normalizedBundlePath.hasPrefix(systemApplicationsPrefix)
            || normalizedBundlePath.hasPrefix(userApplicationsPrefix)
    }
}
