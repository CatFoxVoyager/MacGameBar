import AppKit
import Foundation
import OSLog
import WebKit
import MacGameBarCore

private final class XboxStreamWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    /// Prevent AppKit from constraining borderless full-screen stream windows below the menu bar or above the Dock.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}

/// Persists Xbox/Microsoft WebKit cookies (including OAuth session cookies that WebKit otherwise
/// drops on process termination) to an owner-only (`0600`) plist in Application Support so users
/// stay signed into xbox.com across MacGameBar restarts.
@MainActor
private final class WKWebViewCookieVault: NSObject, WKHTTPCookieStoreObserver {
    private static let sessionCookieTTL: TimeInterval = 30 * 24 * 60 * 60

    private let logger = Logger(
        subsystem: "com.macgamebar.MacGameBar",
        category: "WKWebViewCookieVault"
    )
    private let fileURL: URL
    private var saveTask: Task<Void, Never>?

    override init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support", isDirectory: true)
        self.fileURL = appSupport
            .appendingPathComponent("MacGameBar", isDirectory: true)
            .appendingPathComponent("xbox-webkit-cookies.plist", isDirectory: false)
        super.init()
    }

    func restoreCookies(into cookieStore: WKHTTPCookieStore) async {
        let persisted = loadPersistedCookiesFromDisk()
        guard !persisted.isEmpty else {
            return
        }

        let now = Date()
        var restoredCount = 0
        for cookie in persisted {
            if let expires = cookie.expiresDate, expires <= now {
                continue
            }
            await cookieStore.setCookie(cookie)
            restoredCount += 1
        }

        logger.info("Restored \(restoredCount, privacy: .public) persisted Xbox/Microsoft cookies into WKWebView")
    }

    func persistCookiesNow(from cookieStore: WKHTTPCookieStore) async {
        saveTask?.cancel()
        saveTask = nil

        let allCookies = await cookieStore.allCookies()
        writeCookiesToDisk(allCookies)
    }

    func schedulePersist(from cookieStore: WKHTTPCookieStore) {
        saveTask?.cancel()
        saveTask = Task { @MainActor [weak self, weak cookieStore] in
            try? await Task.sleep(for: .milliseconds(350))
            guard let self, let cookieStore, !Task.isCancelled else { return }
            let allCookies = await cookieStore.allCookies()
            self.writeCookiesToDisk(allCookies)
        }
    }

    nonisolated func cookiesDidChange(in cookieStore: WKHTTPCookieStore) {
        Task { @MainActor [weak self, weak cookieStore] in
            guard let self, let cookieStore else { return }
            self.schedulePersist(from: cookieStore)
        }
    }

    private func loadPersistedCookiesFromDisk() -> [HTTPCookie] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return []
        }

        do {
            let data = try Data(contentsOf: fileURL)
            guard let rawList = try PropertyListSerialization.propertyList(
                from: data,
                options: [],
                format: nil
            ) as? [[String: Any]] else {
                return []
            }

            var cookies: [HTTPCookie] = []
            cookies.reserveCapacity(rawList.count)
            for rawDict in rawList {
                var props: [HTTPCookiePropertyKey: Any] = [:]
                for (key, value) in rawDict {
                    props[HTTPCookiePropertyKey(key)] = value
                }
                if let cookie = HTTPCookie(properties: props) {
                    cookies.append(cookie)
                }
            }
            return cookies
        } catch {
            logger.error("Failed to read persisted WebKit cookies: \(error.localizedDescription, privacy: .public)")
            return []
        }
    }

    private func writeCookiesToDisk(_ allCookies: [HTTPCookie]) {
        let now = Date()
        let fallbackExpiry = now.addingTimeInterval(Self.sessionCookieTTL)

        let relevant = allCookies.filter { cookie in
            Self.isXboxOrMicrosoftDomain(cookie.domain)
        }

        guard !relevant.isEmpty else {
            return
        }

        var serialized: [[String: Any]] = []
        serialized.reserveCapacity(relevant.count)

        for cookie in relevant {
            guard var properties = cookie.properties else { continue }

            // Promote OAuth session-only cookies so closing/reopening MacGameBar does not sign the user out.
            if cookie.isSessionOnly || properties[.expires] == nil {
                properties.removeValue(forKey: .discard)
                properties[.expires] = fallbackExpiry
            } else if let expires = cookie.expiresDate, expires <= now {
                continue
            }

            var rawDict: [String: Any] = [:]
            for (key, value) in properties {
                if Self.isPropertyListValue(value) {
                    rawDict[key.rawValue] = value
                }
            }
            if !rawDict.isEmpty {
                serialized.append(rawDict)
            }
        }

        guard !serialized.isEmpty else {
            return
        }

        do {
            let directory = fileURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let data = try PropertyListSerialization.data(
                fromPropertyList: serialized,
                format: .binary,
                options: 0
            )
            try data.write(to: fileURL, options: .atomic)
            try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fileURL.path)
            logger.debug("Persisted \(serialized.count, privacy: .public) Xbox/Microsoft cookies to disk")
        } catch {
            logger.error("Failed to persist WebKit cookies: \(error.localizedDescription, privacy: .public)")
        }
    }

    private static func isXboxOrMicrosoftDomain(_ rawDomain: String) -> Bool {
        let normalized = rawDomain
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "."))
            .lowercased()
        guard !normalized.isEmpty else { return false }

        return XboxAllowedDomainPolicy.allowedRootDomains.contains { root in
            normalized == root || normalized.hasSuffix("." + root)
        }
    }

    private static func isPropertyListValue(_ value: Any) -> Bool {
        switch value {
        case is String, is NSNumber, is Date, is Data, is Bool, is Int, is Double:
            return true
        case let array as [Any]:
            return array.allSatisfy(isPropertyListValue)
        case let dict as [String: Any]:
            return dict.values.allSatisfy(isPropertyListValue)
        default:
            return false
        }
    }
}

@MainActor
private final class WKWebViewSessionHost: NSObject, WKNavigationDelegate, WKUIDelegate, NSWindowDelegate {
    private static let desktopSafariUserAgent =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.4 Safari/605.1.15"

    /// Strictly above Dock (.dock = 20), macOS menu bar (.mainMenu = 24), and menu bar status items
    /// (.statusBar = 25), while remaining strictly beneath `GameOverlayPanel` (`statusBar + 5` = 30 / `.screenSaver`).
    private static let activeFullScreenLevel = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
    private static let popupWindowLevel = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 2)

    private let logger = Logger(
        subsystem: "com.macgamebar.MacGameBar",
        category: "WKWebViewSessionHost"
    )
    private let sessionID: UUID
    private let mode: XboxStreamMode
    private let streamWindow: XboxStreamWindow
    private let primaryWebView: WKWebView
    private let dataStore: WKWebsiteDataStore
    private let cookieVault: WKWebViewCookieVault
    private let hapticsBridge: XboxControllerHapticsBridge
    private var popupWindows: [ObjectIdentifier: NSWindow] = [:]
    private var onExit: (@Sendable (UUID) -> Void)?
    private var didNotifyExit = false
    private var isClosed = false
    private nonisolated(unsafe) var screenObserverToken: NSObjectProtocol?
    private nonisolated(unsafe) var resignActiveObserverToken: NSObjectProtocol?
    private nonisolated(unsafe) var becomeActiveObserverToken: NSObjectProtocol?
    private nonisolated(unsafe) var terminateObserverToken: NSObjectProtocol?

    init(
        sessionID: UUID,
        mode: XboxStreamMode,
        cookieVault: WKWebViewCookieVault,
        onExit: @escaping @Sendable (UUID) -> Void
    ) {
        self.sessionID = sessionID
        self.mode = mode
        self.cookieVault = cookieVault
        self.onExit = onExit

        let dataStore = WKWebsiteDataStore.default()
        self.dataStore = dataStore

        let hapticsBridge = XboxControllerHapticsBridge()
        self.hapticsBridge = hapticsBridge

        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = dataStore
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.preferences.isElementFullscreenEnabled = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true

        // Bypass WebCore's GameControllerHapticEffect::registerNotification (known macOS WebKit SIGSEGV
        // when CHHapticEngine.notifyWhenPlayersFinished fires twice) and route rumble to native CoreHaptics.
        let hapticsGuardScript = WKUserScript(
            source: XboxHapticBridgeScript.userScriptSource,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: false
        )
        configuration.userContentController.addUserScript(hapticsGuardScript)
        configuration.userContentController.add(
            WeakScriptMessageHandler(target: hapticsBridge),
            name: XboxHapticBridgeScript.messageHandlerName
        )

        let targetScreen = Self.resolveActiveScreen()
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
        window.level = Self.activeFullScreenLevel
        window.backgroundColor = .black
        window.isOpaque = true
        window.hasShadow = false
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.managed, .fullScreenNone, .moveToActiveSpace]
        window.contentView = webView
        window.setFrame(screenFrame, display: false)

        self.streamWindow = window
        self.primaryWebView = webView

        super.init()

        webView.navigationDelegate = self
        webView.uiDelegate = self
        window.delegate = self

        dataStore.httpCookieStore.add(cookieVault)
        installLifecycleObservers()
    }

    deinit {
        if let token = screenObserverToken {
            NotificationCenter.default.removeObserver(token)
        }
        if let token = resignActiveObserverToken {
            NotificationCenter.default.removeObserver(token)
        }
        if let token = becomeActiveObserverToken {
            NotificationCenter.default.removeObserver(token)
        }
        if let token = terminateObserverToken {
            NotificationCenter.default.removeObserver(token)
        }
    }

    func start() async {
        // Restore persisted Xbox/Microsoft cookies BEFORE loading the initial page so sign-in survives restarts.
        await cookieVault.restoreCookies(into: dataStore.httpCookieStore)
        guard !isClosed else { return }

        applyTrueFullScreenFrame()
        streamWindow.level = Self.activeFullScreenLevel
        NSApp.presentationOptions = [.hideMenuBar, .hideDock]
        NSApp.activate()
        streamWindow.makeKeyAndOrderFront(nil)
        streamWindow.makeFirstResponder(primaryWebView)
        primaryWebView.load(URLRequest(url: mode.launchURL))
        logger.info(
            "Started Built-in WebKit full-screen session for \(self.mode.displayName, privacy: .public) (session=\(self.sessionID.uuidString, privacy: .public))"
        )
    }

    func focus() -> Bool {
        guard !isClosed else { return false }
        applyTrueFullScreenFrame()
        streamWindow.level = Self.activeFullScreenLevel
        NSApp.presentationOptions = [.hideMenuBar, .hideDock]
        NSApp.activate()
        streamWindow.makeKeyAndOrderFront(nil)
        streamWindow.makeFirstResponder(primaryWebView)
        return true
    }

    func captureLivePreviewImage() async -> NSImage? {
        guard !isClosed else { return nil }

        // 1. Prefer direct WebRTC <video> frame capture via offscreen <canvas> so live gameplay
        //    streams appear crisp and full-bleed even when GPU video layers bypass layer snapshots.
        if let videoFrameImage = await captureActiveVideoElementFrame() {
            return videoFrameImage
        }

        // 2. Fallback to WKWebView.takeSnapshot for Xbox menus, game picker, and Remote Play lobby.
        let config = WKSnapshotConfiguration()
        config.afterScreenUpdates = false
        config.snapshotWidth = NSNumber(value: 640)

        do {
            let snapshot = try await primaryWebView.takeSnapshot(configuration: config)
            return snapshot
        } catch {
            logger.debug("WKWebView takeSnapshot unavailable: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    private func captureActiveVideoElementFrame() async -> NSImage? {
        let script = """
        (() => {
          const videos = Array.from(document.querySelectorAll('video'))
            .filter(v => v.readyState >= 2 && v.videoWidth > 0 && v.videoHeight > 0);
          if (videos.length === 0) return null;
          videos.sort((a, b) => (b.videoWidth * b.videoHeight) - (a.videoWidth * a.videoHeight));
          const video = videos[0];
          const maxWidth = 640;
          const scale = Math.min(1, maxWidth / video.videoWidth);
          const w = Math.max(1, Math.round(video.videoWidth * scale));
          const h = Math.max(1, Math.round(video.videoHeight * scale));
          const canvas = document.createElement('canvas');
          canvas.width = w;
          canvas.height = h;
          const ctx = canvas.getContext('2d');
          if (!ctx) return null;
          ctx.drawImage(video, 0, 0, w, h);
          return canvas.toDataURL('image/jpeg', 0.82);
        })();
        """

        do {
            guard let dataURL = try await primaryWebView.evaluateJavaScript(script) as? String,
                  let commaIndex = dataURL.firstIndex(of: ",") else {
                return nil
            }
            let base64Part = String(dataURL[dataURL.index(after: commaIndex)...])
            guard let data = Data(base64Encoded: base64Part),
                  let image = NSImage(data: data),
                  image.size.width > 0,
                  image.size.height > 0 else {
                return nil
            }
            return image
        } catch {
            return nil
        }
    }

    func close() async {
        guard !isClosed else { return }
        isClosed = true

        await cookieVault.persistCookiesNow(from: dataStore.httpCookieStore)
        dataStore.httpCookieStore.remove(cookieVault)
        removeLifecycleObservers()

        closeAllPopupWindows()
        hapticsBridge.stopAll()
        primaryWebView.configuration.userContentController.removeScriptMessageHandler(
            forName: XboxHapticBridgeScript.messageHandlerName
        )
        primaryWebView.stopLoading()
        primaryWebView.navigationDelegate = nil
        primaryWebView.uiDelegate = nil
        streamWindow.delegate = nil
        streamWindow.level = .normal
        NSApp.presentationOptions = []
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

        // Allow HTTPS subframes (required for Microsoft silent MSAL SSO & WebRTC helper iframes).
        if let targetFrame = navigationAction.targetFrame, !targetFrame.isMainFrame {
            if url.scheme?.lowercased() == "https" || url.absoluteString.lowercased() == "about:blank" {
                decisionHandler(.allow)
                return
            }
        }

        if XboxAllowedDomainPolicy.isAllowedURL(url, allowAboutBlank: true) {
            decisionHandler(.allow)
        } else {
            logger.warning("Blocked disallowed WKWebView navigation to \(url.absoluteString, privacy: .public)")
            decisionHandler(.cancel)
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        cookieVault.schedulePersist(from: dataStore.httpCookieStore)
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
        popupWindow.level = Self.popupWindowLevel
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
            cookieVault.schedulePersist(from: dataStore.httpCookieStore)
            popupWindow.delegate = nil
            popupWindow.close()
            restorePrimaryFocus()
            return
        }

        if webView === primaryWebView {
            Task { @MainActor [weak self] in
                await self?.close()
            }
        }
    }

    // MARK: - NSWindowDelegate

    func windowWillClose(_ notification: Notification) {
        guard let closingWindow = notification.object as? NSWindow else { return }

        if closingWindow === streamWindow {
            guard !isClosed else { return }
            isClosed = true
            let store = dataStore.httpCookieStore
            let vault = cookieVault
            Task { @MainActor in
                await vault.persistCookiesNow(from: store)
                store.remove(vault)
            }
            removeLifecycleObservers()
            closeAllPopupWindows()
            hapticsBridge.stopAll()
            primaryWebView.configuration.userContentController.removeScriptMessageHandler(
                forName: XboxHapticBridgeScript.messageHandlerName
            )
            primaryWebView.stopLoading()
            streamWindow.level = .normal
            NSApp.presentationOptions = []
            notifyExitIfNeeded()
            return
        }

        if let matchingEntry = popupWindows.first(where: { $0.value === closingWindow }) {
            popupWindows.removeValue(forKey: matchingEntry.key)
            cookieVault.schedulePersist(from: dataStore.httpCookieStore)
            restorePrimaryFocus()
        }
    }

    // MARK: - Private Helpers

    private func installLifecycleObservers() {
        screenObserverToken = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.applyTrueFullScreenFrame()
            }
        }

        resignActiveObserverToken = NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, !self.isClosed else { return }
                // Yield window level when the user switches to another macOS app so the stream never blocks it.
                self.streamWindow.level = .normal
                NSApp.presentationOptions = []
            }
        }

        becomeActiveObserverToken = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, !self.isClosed, self.streamWindow.isVisible else { return }
                self.applyTrueFullScreenFrame()
                self.streamWindow.level = Self.activeFullScreenLevel
                NSApp.presentationOptions = [.hideMenuBar, .hideDock]
            }
        }

        terminateObserverToken = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let store = self.dataStore.httpCookieStore
                let vault = self.cookieVault
                Task { @MainActor in
                    await vault.persistCookiesNow(from: store)
                }
            }
        }
    }

    private func removeLifecycleObservers() {
        if let token = screenObserverToken {
            NotificationCenter.default.removeObserver(token)
            screenObserverToken = nil
        }
        if let token = resignActiveObserverToken {
            NotificationCenter.default.removeObserver(token)
            resignActiveObserverToken = nil
        }
        if let token = becomeActiveObserverToken {
            NotificationCenter.default.removeObserver(token)
            becomeActiveObserverToken = nil
        }
        if let token = terminateObserverToken {
            NotificationCenter.default.removeObserver(token)
            terminateObserverToken = nil
        }
    }

    private func applyTrueFullScreenFrame() {
        guard let screen = Self.resolveActiveScreen() else { return }
        let fullFrame = screen.frame
        if streamWindow.frame != fullFrame {
            streamWindow.setFrame(fullFrame, display: true)
        }
        primaryWebView.frame = NSRect(origin: .zero, size: fullFrame.size)
    }

    private static func resolveActiveScreen() -> NSScreen? {
        let cursorLocation = NSEvent.mouseLocation
        if let cursorScreen = NSScreen.screens.first(where: { NSMouseInRect(cursorLocation, $0.frame, false) }) {
            return cursorScreen
        }
        return NSScreen.main ?? NSScreen.screens.first
    }

    private func restorePrimaryFocus() {
        guard !isClosed else { return }
        applyTrueFullScreenFrame()
        streamWindow.level = Self.activeFullScreenLevel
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
    let cookieVault = WKWebViewCookieVault()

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

public protocol XboxLivePreviewProviding: Sendable {
    @MainActor
    func captureLivePreviewImage(for sessionID: UUID) async -> NSImage?
}

public final class WKWebViewSessionRunner: XboxSessionRunning, XboxLivePreviewProviding, @unchecked Sendable {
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

        let host: WKWebViewSessionHost = await MainActor.run {
            let registry = box.ensureRegistry()
            let created = WKWebViewSessionHost(
                sessionID: sessionID,
                mode: mode,
                cookieVault: registry.cookieVault
            ) { exitedID in
                Task { @MainActor in
                    box.ensureRegistry().remove(exitedID)
                }
                onExit(exitedID)
            }
            registry.register(created, for: sessionID)
            return created
        }

        await host.start()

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
        let host = await MainActor.run {
            box.ensureRegistry().remove(session.id)
        }
        await host?.close()
    }

    @MainActor
    public func captureLivePreviewImage(for sessionID: UUID) async -> NSImage? {
        guard let host = registryBox.ensureRegistry().host(for: sessionID) else {
            return nil
        }
        return await host.captureLivePreviewImage()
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
