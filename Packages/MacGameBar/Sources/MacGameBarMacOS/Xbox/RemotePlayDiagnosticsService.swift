import AppKit
import Foundation
import Network
import OSLog
import MacGameBarCore

public protocol RemotePlayDiagnosing: Sendable {
    func probeLocalNetwork(forLaunch: Bool) async -> RemotePlayDiagnosticState
    func openLocalNetworkSettings()
}

public final class RemotePlayDiagnosticsService: RemotePlayDiagnosing, Sendable {
    private final class ProbeCompletionBox: @unchecked Sendable {
        private let lock = NSLock()
        private var continuation: CheckedContinuation<RemotePlayDiagnosticState, Never>?
        private var resolvedState: RemotePlayDiagnosticState?
        private var browser: NWBrowser?
        private var timeoutWorkItem: DispatchWorkItem?

        func attach(browser: NWBrowser, timeoutWorkItem: DispatchWorkItem) {
            lock.withLock {
                if resolvedState != nil {
                    timeoutWorkItem.cancel()
                    browser.stateUpdateHandler = nil
                    browser.cancel()
                } else {
                    self.browser = browser
                    self.timeoutWorkItem = timeoutWorkItem
                }
            }
        }

        func installContinuation(_ continuation: CheckedContinuation<RemotePlayDiagnosticState, Never>) {
            let immediateState: RemotePlayDiagnosticState? = lock.withLock {
                if let resolvedState {
                    return resolvedState
                }
                self.continuation = continuation
                return nil
            }
            if let immediateState {
                continuation.resume(returning: immediateState)
            }
        }

        func complete(with state: RemotePlayDiagnosticState) {
            let teardown: (
                continuation: CheckedContinuation<RemotePlayDiagnosticState, Never>?,
                browser: NWBrowser?,
                timeoutWorkItem: DispatchWorkItem?
            )? = lock.withLock {
                guard resolvedState == nil else {
                    return nil
                }
                resolvedState = state
                let capturedContinuation = continuation
                let capturedBrowser = browser
                let capturedTimeout = timeoutWorkItem
                continuation = nil
                browser = nil
                timeoutWorkItem = nil
                return (capturedContinuation, capturedBrowser, capturedTimeout)
            }

            guard let teardown else { return }
            teardown.timeoutWorkItem?.cancel()
            teardown.browser?.stateUpdateHandler = nil
            teardown.browser?.cancel()
            teardown.continuation?.resume(returning: state)
        }
    }

    private let logger = Logger(
        subsystem: "com.macgamebar.MacGameBar",
        category: "RemotePlayDiagnosticsService"
    )
    private let timeoutSeconds: TimeInterval

    public init(timeoutSeconds: TimeInterval = 1.2) {
        self.timeoutSeconds = max(0.5, timeoutSeconds)
    }

    public func probeLocalNetwork(forLaunch: Bool) async -> RemotePlayDiagnosticState {
        let queue = DispatchQueue(label: "com.macgamebar.remoteplay.lanprobe")
        let browser = NWBrowser(
            for: .bonjour(type: "_services._dns-sd._udp", domain: "local."),
            using: .udp
        )
        let box = ProbeCompletionBox()
        let logger = self.logger
        let timeoutSeconds = self.timeoutSeconds

        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                box.installContinuation(continuation)

                let timeoutWorkItem = DispatchWorkItem {
                    // Reaching timeout without a macOS policy-denied (-65570 / EPERM) error
                    // does NOT mean the Xbox is unreachable: xbox.com/remoteplay wakes and
                    // connects to consoles via Xbox Live cloud signaling + WebRTC ICE even
                    // when Bonjour browsing does not emit .ready within the preflight window.
                    logger.info("Local Network probe completed \(timeoutSeconds, privacy: .public)s preflight without policy denial")
                    if forLaunch {
                        box.complete(
                            with: .wakingConsole(
                                detail: "Connecting to Xbox Remote Play via xbox.com/remoteplay…"
                            )
                        )
                    } else {
                        box.complete(
                            with: .ready(
                                detail: "No macOS Local Network block detected. Ready for Xbox Remote Play."
                            )
                        )
                    }
                }

                box.attach(browser: browser, timeoutWorkItem: timeoutWorkItem)

                browser.stateUpdateHandler = { state in
                    switch state {
                    case .ready:
                        if forLaunch {
                            box.complete(
                                with: .wakingConsole(
                                    detail: "Waking Xbox console (15–30s)… Ensure your Xbox is in Sleep power mode."
                                )
                            )
                        } else {
                            box.complete(
                                with: .ready(
                                    detail: "Local Network ready for Xbox Remote Play."
                                )
                            )
                        }

                    case .waiting(let error):
                        if Self.isLocalNetworkPolicyDenied(error) {
                            logger.warning("Local Network permission denied while waiting: \(String(describing: error), privacy: .public)")
                            box.complete(with: .defaultLocalNetworkDenied())
                        }

                    case .failed(let error):
                        if Self.isLocalNetworkPolicyDenied(error) {
                            logger.warning("Local Network permission denied: \(String(describing: error), privacy: .public)")
                            box.complete(with: .defaultLocalNetworkDenied())
                        } else {
                            logger.warning("Local Network probe failed: \(String(describing: error), privacy: .public)")
                            box.complete(with: .defaultConsoleUnreachable())
                        }

                    case .setup, .cancelled:
                        break

                    @unknown default:
                        break
                    }
                }

                queue.asyncAfter(deadline: .now() + timeoutSeconds, execute: timeoutWorkItem)
                browser.start(queue: queue)
            }
        } onCancel: {
            box.complete(with: .idle)
        }
    }

    public func openLocalNetworkSettings() {
        let logger = self.logger
        Task { @MainActor in
            let primary = URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_LocalNetwork")
            let fallback = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocalNetwork")

            if let primary, NSWorkspace.shared.open(primary) {
                logger.info("Opened System Settings Local Network privacy pane")
                return
            }

            if let fallback, NSWorkspace.shared.open(fallback) {
                logger.info("Opened System Settings Local Network privacy pane via fallback URL")
                return
            }

            logger.error("Failed to open System Settings Local Network privacy pane")
        }
    }

    private static func isLocalNetworkPolicyDenied(_ error: NWError) -> Bool {
        switch error {
        case .dns(let code):
            return code == -65570
        case .posix(let code):
            return code == .EPERM || code == .EACCES
        default:
            return false
        }
    }
}
