import AppKit
import Foundation
import OSLog
import MacGameBarCore

@MainActor
private final class GreenlightSessionStore {
    struct Entry {
        let pid: pid_t
        let observer: NSObjectProtocol
        let onExit: @Sendable (UUID) -> Void
    }

    private var entries: [UUID: Entry] = [:]

    func register(
        sessionID: UUID,
        pid: pid_t,
        observer: NSObjectProtocol,
        onExit: @escaping @Sendable (UUID) -> Void
    ) {
        entries[sessionID] = Entry(pid: pid, observer: observer, onExit: onExit)
    }

    func pid(for sessionID: UUID) -> pid_t? {
        entries[sessionID]?.pid
    }

    func finish(sessionID: UUID) {
        guard let entry = entries.removeValue(forKey: sessionID) else {
            return
        }
        NSWorkspace.shared.notificationCenter.removeObserver(entry.observer)
        entry.onExit(sessionID)
    }
}

private final class GreenlightStoreBox: @unchecked Sendable {
    @MainActor
    private var store: GreenlightSessionStore?

    @MainActor
    func ensureStore() -> GreenlightSessionStore {
        if let store {
            return store
        }
        let created = GreenlightSessionStore()
        store = created
        return created
    }
}

public final class GreenlightSidecarRunner: XboxSessionRunning, @unchecked Sendable {
    private let logger = Logger(
        subsystem: "com.macgamebar.MacGameBar",
        category: "GreenlightSidecarRunner"
    )
    private let homeDirectory: String
    private let storeBox = GreenlightStoreBox()

    public let backendKind: XboxStreamingBackendKind = .greenlightSidecar

    public var isAvailable: Bool {
        ChromiumBrowserDetector.detectGreenlightAppURL(homeDirectory: homeDirectory) != nil
    }

    public init(homeDirectory: String = NSHomeDirectory()) {
        self.homeDirectory = homeDirectory
    }

    public func launch(
        mode: XboxStreamMode,
        onExit: @escaping @Sendable (UUID) -> Void
    ) async throws -> XboxActiveStreamSession {
        guard let appURL = ChromiumBrowserDetector.detectGreenlightAppURL(homeDirectory: homeDirectory) else {
            throw XboxSessionRunnerError.backendUnavailable(
                "Greenlight.app was not found in /Applications or ~/Applications."
            )
        }

        let sessionID = UUID()
        let pid: pid_t
        do {
            pid = try await openAndObserveGreenlight(
                at: appURL,
                sessionID: sessionID,
                onExit: onExit
            )
        } catch {
            logger.error("Failed to launch Greenlight.app: \(error.localizedDescription, privacy: .public)")
            throw XboxSessionRunnerError.launchFailed(error.localizedDescription)
        }

        logger.info("Launched Greenlight sidecar for \(mode.displayName, privacy: .public) (pid=\(pid, privacy: .public))")

        return XboxActiveStreamSession(
            id: sessionID,
            mode: mode,
            backendKind: .greenlightSidecar,
            backendDisplayName: "Greenlight",
            processIdentifier: pid,
            startedAt: Date()
        )
    }

    @MainActor
    private func openAndObserveGreenlight(
        at appURL: URL,
        sessionID: UUID,
        onExit: @escaping @Sendable (UUID) -> Void
    ) async throws -> pid_t {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        let runningApp = try await NSWorkspace.shared.openApplication(
            at: appURL,
            configuration: configuration
        )

        let pid = runningApp.processIdentifier
        let box = storeBox
        let store = box.ensureStore()
        let observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification,
            object: nil,
            queue: .main
        ) { notification in
            guard let terminatedApp = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  terminatedApp.processIdentifier == pid else {
                return
            }
            MainActor.assumeIsolated {
                box.ensureStore().finish(sessionID: sessionID)
            }
        }
        store.register(sessionID: sessionID, pid: pid, observer: observer, onExit: onExit)

        if runningApp.isTerminated {
            store.finish(sessionID: sessionID)
        }

        return pid
    }

    public func focusSession(_ session: XboxActiveStreamSession) async -> Bool {
        let box = storeBox
        return await MainActor.run {
            let pid = box.ensureStore().pid(for: session.id) ?? session.processIdentifier
            guard let pid else { return false }
            return NSRunningApplication(processIdentifier: pid)?.activate(options: []) ?? false
        }
    }

    public func terminateSession(_ session: XboxActiveStreamSession) async {
        let box = storeBox
        await MainActor.run {
            let pid = box.ensureStore().pid(for: session.id) ?? session.processIdentifier
            guard let pid else { return }
            _ = NSRunningApplication(processIdentifier: pid)?.terminate()
        }
    }
}
