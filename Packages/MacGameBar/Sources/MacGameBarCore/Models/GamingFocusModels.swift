import Foundation

public enum GamingFocusShortcutStatus: Equatable, Sendable {
    case unknown
    case ready
    case missing([String])

    public var isReady: Bool {
        self == .ready
    }

    public static let onShortcutName = "MacGameBar Focus ON"
    public static let offShortcutName = "MacGameBar Focus OFF"

    public static func evaluate(installedShortcutNames: [String]) -> GamingFocusShortcutStatus {
        let normalized = Set(
            installedShortcutNames.map {
                $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            }
        )
        var missingNames: [String] = []
        if !normalized.contains(onShortcutName.lowercased()) {
            missingNames.append(onShortcutName)
        }
        if !normalized.contains(offShortcutName.lowercased()) {
            missingNames.append(offShortcutName)
        }
        return missingNames.isEmpty ? .ready : .missing(missingNames)
    }
}

public enum GamingFocusState: Equatable, Sendable {
    case inactive
    case active
    case shortcutsMissing
    case failed(String)

    public var isActive: Bool {
        self == .active
    }
}

public protocol GamingFocusManaging: Sendable {
    func detectShortcutStatus() async -> GamingFocusShortcutStatus
    func setGamingFocusActive(_ active: Bool) async -> GamingFocusState
    @MainActor func openFocusSystemSettings()
    @MainActor func openShortcutsApp()
}
