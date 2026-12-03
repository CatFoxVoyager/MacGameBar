import Foundation
import Testing
import MacGameBarCore

private enum MockLoginItemError: Error, LocalizedError {
    case registrationDenied

    var errorDescription: String? {
        switch self {
        case .registrationDenied:
            return "Operation not permitted"
        }
    }
}

private final class MockLoginItemManager: LoginItemManaging, @unchecked Sendable {
    private let lock = NSLock()
    private var _status: LoginItemStatus
    private var _nextEnableStatus: LoginItemStatus
    private var _shouldThrowOnSetEnabled: Bool = false
    private var _openSettingsCallCount: Int = 0
    private var _currentStatusCallCount: Int = 0

    init(
        initialStatus: LoginItemStatus = .notRegistered,
        nextEnableStatus: LoginItemStatus = .enabled
    ) {
        self._status = initialStatus
        self._nextEnableStatus = nextEnableStatus
    }

    var openSettingsCallCount: Int {
        lock.withLock { _openSettingsCallCount }
    }

    var currentStatusCallCount: Int {
        lock.withLock { _currentStatusCallCount }
    }

    func setSimulatedStatus(_ status: LoginItemStatus) {
        lock.withLock { _status = status }
    }

    func setNextEnableStatus(_ status: LoginItemStatus) {
        lock.withLock { _nextEnableStatus = status }
    }

    func setShouldThrowOnSetEnabled(_ shouldThrow: Bool) {
        lock.withLock { _shouldThrowOnSetEnabled = shouldThrow }
    }

    func currentStatus() -> LoginItemStatus {
        lock.withLock {
            _currentStatusCallCount += 1
            return _status
        }
    }

    func setEnabled(_ enabled: Bool) throws {
        try lock.withLock {
            if _shouldThrowOnSetEnabled {
                throw MockLoginItemError.registrationDenied
            }
            _status = enabled ? _nextEnableStatus : .notRegistered
        }
    }

    func openLoginItemsSettings() {
        lock.withLock {
            _openSettingsCallCount += 1
        }
    }
}

@Suite("Login Item Coordinator Tests")
struct LoginItemCoordinatorTests {
    @Test("LoginItemStateController defaults to opt-in OFF (.notRegistered) and toggles cleanly")
    func optInOffDefaultAndToggleLifecycle() {
        let manager = MockLoginItemManager(initialStatus: .notRegistered, nextEnableStatus: .enabled)
        var controller = LoginItemStateController(manager: manager)

        #expect(controller.status == .notRegistered)
        #expect(controller.isEnabled == false)
        #expect(controller.needsApprovalBanner == false)

        let enabledStatus = controller.setEnabled(true)
        #expect(enabledStatus == .enabled)
        #expect(controller.status == .enabled)
        #expect(controller.isEnabled == true)
        #expect(controller.needsApprovalBanner == false)
        #expect(controller.lastErrorDescription == nil)

        let disabledStatus = controller.setEnabled(false)
        #expect(disabledStatus == .notRegistered)
        #expect(controller.status == .notRegistered)
        #expect(controller.isEnabled == false)
    }

    @Test("LoginItemStateController surfaces requiresApproval banner and opens Login Items settings")
    func requiresApprovalBannerAndSettingsDeepLink() {
        let manager = MockLoginItemManager(
            initialStatus: .notRegistered,
            nextEnableStatus: .requiresApproval
        )
        var controller = LoginItemStateController(manager: manager)

        let resultingStatus = controller.setEnabled(true)
        #expect(resultingStatus == .requiresApproval)
        #expect(controller.status == .requiresApproval)
        #expect(controller.isEnabled == false)
        #expect(controller.needsApprovalBanner == true)

        controller.openLoginItemsSettings()
        #expect(manager.openSettingsCallCount == 1)

        // Simulating external user approval in System Settings -> Login Items without caching
        manager.setSimulatedStatus(.enabled)
        let refreshed = controller.refresh()
        #expect(refreshed == .enabled)
        #expect(controller.needsApprovalBanner == false)
        #expect(controller.isEnabled == true)
    }

    @Test("LoginItemStateController re-reads live status on registration failure without caching")
    func errorReReadsLiveStatusWithoutCaching() {
        let manager = MockLoginItemManager(initialStatus: .notRegistered, nextEnableStatus: .enabled)
        var controller = LoginItemStateController(manager: manager)
        let initialReads = manager.currentStatusCallCount

        manager.setShouldThrowOnSetEnabled(true)
        manager.setSimulatedStatus(.requiresApproval)

        let statusAfterFailure = controller.setEnabled(true)
        #expect(statusAfterFailure == .requiresApproval)
        #expect(controller.status == .requiresApproval)
        #expect(controller.needsApprovalBanner == true)
        #expect(controller.lastErrorDescription != nil)
        #expect(manager.currentStatusCallCount == initialReads + 1)
    }

    @Test("ApplicationInstallLocation distinguishes /Applications and ~/Applications from dist builds")
    func installLocationDetectionForLoginItems() {
        let home = "/Users/jeremiedufault"
        #expect(
            ApplicationInstallLocation.isInstalledInApplications(
                bundlePath: "/Applications/MacGameBar.app",
                homeDirectory: home
            )
        )
        #expect(
            ApplicationInstallLocation.isInstalledInApplications(
                bundlePath: "\(home)/Applications/MacGameBar.app",
                homeDirectory: home
            )
        )
        #expect(
            !ApplicationInstallLocation.isInstalledInApplications(
                bundlePath: "\(home)/Developer/MacGameBar/dist/MacGameBar.app",
                homeDirectory: home
            )
        )
    }
}
