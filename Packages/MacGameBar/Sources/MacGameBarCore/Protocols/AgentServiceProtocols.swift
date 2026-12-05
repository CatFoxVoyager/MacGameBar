import Foundation

public protocol ControllerInputServing: Sendable {
    var signalStream: AsyncStream<RawInputSignal> { get }
    var controllersStream: AsyncStream<[ControllerSnapshot]> { get }
    var navigationStream: AsyncStream<NavigationInputSignal> { get }
    func start()
    func stop()
    func refreshHIDMonitoring()
    func refreshControllerInventory()
    func setNavigationForwardingEnabled(_ enabled: Bool)
}

public extension ControllerInputServing {
    var navigationStream: AsyncStream<NavigationInputSignal> {
        AsyncStream { continuation in
            continuation.finish()
        }
    }

    func refreshControllerInventory() {}

    func setNavigationForwardingEnabled(_ enabled: Bool) {}
}

public enum InputMonitoringStatus: String, Equatable, Sendable {
    case granted
    case denied
    case unknown
}

public protocol PermissionsChecking: Sendable {
    func inputMonitoringStatus() -> InputMonitoringStatus
    func requestInputMonitoringAccess() -> Bool
    func openInputMonitoringSettings()
    func openGameControllerSettings()
    func accessibilityStatus() -> AccessibilityStatus
    func requestAccessibilityAccess() -> Bool
    func openAccessibilitySettings()
    func openApplicationsFolder()
}

public extension PermissionsChecking {
    func accessibilityStatus() -> AccessibilityStatus {
        .notGranted
    }

    func requestAccessibilityAccess() -> Bool {
        false
    }

    func openAccessibilitySettings() {}

    func openApplicationsFolder() {}
}

public protocol UpdateChecking: Sendable {
    var capability: UpdateCheckCapability { get }
    func checkForUpdates()
}

public enum LoginItemStatus: String, Equatable, Sendable {
    case notRegistered
    case enabled
    case requiresApproval
    case notFound
}

public protocol LoginItemManaging: Sendable {
    func currentStatus() -> LoginItemStatus
    func setEnabled(_ enabled: Bool) throws
    func openLoginItemsSettings()
}
