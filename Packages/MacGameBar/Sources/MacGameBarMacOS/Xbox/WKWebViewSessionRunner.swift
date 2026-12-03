import AppKit
import Foundation
import OSLog
import WebKit
import MacGameBarCore

private final class XboxStreamWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

@MainActor
private final class WKWebViewSessionHost: NSObject, WKNavigationDelegate, WKUIDelegate, NSWindowDelegate {
    private static let desktopSafariUserAgent =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.4 Safari/605.1.15"

    private let logger = Logger(
        subsystem: "com.macgamebar.MacGameBar",
        category: "WKWebViewSessionHost"
    )
    private let sessionID: UUID
    private let mode: XboxStreamMode
    private let streamWindow: XboxStreamWindow
    private let primaryWebView: WKWebView
    private var popupWindows: [ObjectIdentifier: NSWindow] = [:]
    private var onExit: (@Sendable (UUID) -> Void)?
    private var didNotifyExit = false

    init(
        sessionID: UUID,
        mode: XboxStreamMode,
        onExit: @escaping @Sendable (UUID) -> Void
    ) {
        self.sessionID = sessionID
        self.mode = mode
        self.onExit = onExit

        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.preferences.isElementFullscreenEnabled = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true

        let targetScreen = NSScreen.main ?? NSScreen.screens.first
        let screenFrame = targetScreen?.frame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        let webView = WKWebView(
            frame: NSRect(origin: .zero, size: screenFrame.size),
            configuration: configuration
        )
        webView.customUserAgent = Self.desktopSafariUserAgent
        webView.autoresizingMask = [.width, .height]

        let window = XboxStreamWindow(
            contentRect: screenFrame,
            styleMask: [.borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = mode.displayName
        window.level = .normal
        window.backgroundColor = .black
        window.isOpaque = true
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.managed, .fullScreenNone]
        window.contentView = webView

        self.streamWindow = window
        self.primaryWebView = webView

        super.init()

        webView.navigationDelegate = self
        webView.uiDelegate = self
        window.delegate = self
    }

    func start() {
        NSApp.activate()
        streamWindow.makeKeyAndOrderFront(nil)
        streamWindow.makeFirstResponder(primaryWebView)
        primaryWebView.load(URLRequest(url: mode.launchURL))
        logger.info(
            "Started Built-in WebKit session for \(self.mode.displayName, privacy: .public) (session=\(self.sessionID.uuidString, privacy: .public))"
        )
    }

    func focus() -> Bool {
        NSApp.activate()
        streamWindow.makeKeyAndOrderFront(nil)
        streamWindow.makeFirstResponder(primaryWebView)
        return true
    }

    func close() {
        closeAllPopupWindows()
        primaryWebView.stopLoading()
        primaryWebView.navigationDelegate = nil
        primaryWebView.uiDelegate = nil
        streamWindow.delegate = nil
        streamWindow.close()
        notifyExitIfNeeded()
    }

    // MARK: - WKNavigationDelegate

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url else {
            logger.warning("Blocked WKWebView navigation with missing URL")
            decisionHandler(.cancel)
            return
        }

        if XboxAllowedDomainPolicy.isAllowedURL(url, allowAboutBlank: true) {
            decisionHandler(.allow)
        } else {
            logger.warning("Blocked disallowed WKWebView navigation to \(url.absoluteString, privacy: .public)")
            decisionHandler(.cancel)
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if webView === primaryWebView {
            streamWindow.makeFirstResponder(primaryWebView)
        }
    }

    // MARK: - WKUIDelegate

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if let requestedURL = navigationAction.request.url,
           !XboxAllowedDomainPolicy.isAllowedURL(requestedURL, allowAboutBlank: true) {
            logger.warning("Blocked disallowed WKWebView popup to \(requestedURL.absoluteString, privacy: .public)")
            return nil
        }

        let popupSize = NSSize(width: 720, height: 760)
        let popupWebView = WKWebView(
            frame: NSRect(origin: .zero, size: popupSize),
            configuration: configuration
        )
        popupWebView.customUserAgent = Self.desktopSafariUserAgent
        popupWebView.navigationDelegate = self
        popupWebView.uiDelegate = self
        popupWebView.autoresizingMask = [.width, .height]

        let popupWindow = NSWindow(
            contentRect: NSRect(origin: .zero, size: popupSize),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        popupWindow.title = "Microsoft Sign-In"
        popupWindow.isReleasedWhenClosed = false
        popupWindow.contentView = popupWebView
        popupWindow.delegate = self
        popupWindow.center()

        popupWindows[ObjectIdentifier(popupWebView)] = popupWindow
        NSApp.activate()
        popupWindow.makeKeyAndOrderFront(nil)
        popupWindow.makeFirstResponder(popupWebView)

        logger.info("Opened OAuth/MFA popup window reusing WebKit configuration")
        return popupWebView
    }

    func webViewDidClose(_ webView: WKWebView) {
        if let popupWindow = popupWindows.removeValue(forKey: ObjectIdentifier(webView)) {
            popupWindow.delegate = nil
            popupWindow.close()
            restorePrimaryFocus()
            return
        }

        if webView === primaryWebView {
            close()
        }
    }

    // MARK: - NSWindowDelegate

    func windowWillClose(_ notification: Notification) {
        guard let closingWindow = notification.object as? NSWindow else { return }

        if closingWindow === streamWindow {
            closeAllPopupWindows()
            primaryWebView.stopLoading()
            notifyExitIfNeeded()
            return
        }

        if let matchingEntry = popupWindows.first(where: { $0.value === closingWindow }) {
            popupWindows.removeValue(forKey: matchingEntry.key)
            restorePrimaryFocus()
        }
    }

    // MARK: - Private Helpers

    private func restorePrimaryFocus() {
        streamWindow.makeKeyAndOrderFront(nil)
        streamWindow.makeFirstResponder(primaryWebView)
    }

    private func closeAllPopupWindows() {
        for popupWindow in popupWindows.values {
            popupWindow.delegate = nil
            popupWindow.close()
        }
        popupWindows.removeAll()
    }

    private func notifyExitIfNeeded() {
        guard !didNotifyExit else { return }
        didNotifyExit = true
        let callback = onExit
        onExit = nil
        callback?(sessionID)
    }
}

@MainActor
private final class WKWebViewSessionRegistry {
    private var hosts: [UUID: WKWebViewSessionHost] = [:]

    func register(_ host: WKWebViewSessionHost, for id: UUID) {
        hosts[id] = host
    }

    func host(for id: UUID) -> WKWebViewSessionHost? {
        hosts[id]
    }

    @discardableResult
    func remove(_ id: UUID) -> WKWebViewSessionHost? {
        hosts.removeValue(forKey: id)
    }
}

public final class WKWebViewSessionRunner: XboxSessionRunning, @unchecked Sendable {
    public let backendKind: XboxStreamingBackendKind = .wkWebView
    public var isAvailable: Bool { true }

    private let registryBox = RegistryBox()

    public init() {}

    public func launch(
        mode: XboxStreamMode,
        onExit: @escaping @Sendable (UUID) -> Void
    ) async throws -> XboxActiveStreamSession {
        guard XboxAllowedDomainPolicy.isAllowedURL(mode.launchURL) else {
            throw XboxSessionRunnerError.disallowedURL(mode.launchURL.absoluteString)
        }

        let sessionID = UUID()
        let startedAt = Date()
        let box = registryBox

        await MainActor.run {
            let registry = box.ensureRegistry()
            let host = WKWebViewSessionHost(sessionID: sessionID, mode: mode) { exitedID in
                Task { @MainActor in
                    box.ensureRegistry().remove(exitedID)
                }
                onExit(exitedID)
            }
            registry.register(host, for: sessionID)
            host.start()
        }

        return XboxActiveStreamSession(
            id: sessionID,
            mode: mode,
            backendKind: .wkWebView,
            backendDisplayName: "Built-in WebKit",
            processIdentifier: ProcessInfo.processInfo.processIdentifier,
            startedAt: startedAt
        )
    }

    public func focusSession(_ session: XboxActiveStreamSession) async -> Bool {
        let box = registryBox
        return await MainActor.run {
            box.ensureRegistry().host(for: session.id)?.focus() ?? false
        }
    }

    public func terminateSession(_ session: XboxActiveStreamSession) async {
        let box = registryBox
        await MainActor.run {
            box.ensureRegistry().remove(session.id)?.close()
        }
    }
}

private final class RegistryBox: @unchecked Sendable {
    @MainActor
    private var registry: WKWebViewSessionRegistry?

    @MainActor
    func ensureRegistry() -> WKWebViewSessionRegistry {
        if let registry {
            return registry
        }
        let created = WKWebViewSessionRegistry()
        registry = created
        return created
    }
}
