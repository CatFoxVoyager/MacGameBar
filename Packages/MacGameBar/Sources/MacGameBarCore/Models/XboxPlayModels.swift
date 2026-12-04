import Foundation

public enum XboxStreamMode: String, Equatable, Hashable, CaseIterable, Identifiable, Sendable, Codable {
    case cloudGaming
    case remotePlay

    public static let cloudGamingURL: URL = {
        guard let url = URL(string: "https://www.xbox.com/play") else {
            preconditionFailure("Static cloudGamingURL must be valid")
        }
        return url
    }()

    public static let remotePlayURL: URL = {
        guard let url = URL(string: "https://www.xbox.com/remoteplay") else {
            preconditionFailure("Static remotePlayURL must be valid")
        }
        return url
    }()

    public var id: String {
        rawValue
    }

    public var displayName: String {
        switch self {
        case .cloudGaming:
            return "Xbox Cloud Gaming"
        case .remotePlay:
            return "Xbox Remote Play"
        }
    }

    public var ecosystem: GameEcosystem {
        switch self {
        case .cloudGaming:
            return .xboxCloud
        case .remotePlay:
            return .xboxRemotePlay
        }
    }

    public var launchURL: URL {
        switch self {
        case .cloudGaming:
            return Self.cloudGamingURL
        case .remotePlay:
            return Self.remotePlayURL
        }
    }
}

public enum XboxStreamingBackendKind: String, Equatable, Hashable, CaseIterable, Identifiable, Sendable, Codable {
    case wkWebView
    case auto
    case chromiumAppMode
    case greenlightSidecar

    public var id: String {
        rawValue
    }

    public var displayName: String {
        switch self {
        case .wkWebView:
            return "Built-in WebKit (Default)"
        case .auto:
            return "Auto (Edge/Chrome → WebKit)"
        case .chromiumAppMode:
            return "Chromium App Mode"
        case .greenlightSidecar:
            return "Greenlight"
        }
    }

    public var shortBadgeLabel: String {
        switch self {
        case .wkWebView:
            return "WebKit"
        case .auto:
            return "Auto"
        case .chromiumAppMode:
            return "Chromium"
        case .greenlightSidecar:
            return "Greenlight"
        }
    }

    public init(persistedRawValue: String?) {
        if let rawValue = persistedRawValue,
           let parsed = XboxStreamingBackendKind(rawValue: rawValue) {
            self = parsed
        } else {
            self = .wkWebView
        }
    }
}

public enum ChromiumBrowserBrand: String, Equatable, Hashable, CaseIterable, Sendable, Codable {
    case microsoftEdge
    case googleChrome
    case braveBrowser
    case chromium

    public var displayName: String {
        switch self {
        case .microsoftEdge:
            return "Microsoft Edge"
        case .googleChrome:
            return "Google Chrome"
        case .braveBrowser:
            return "Brave Browser"
        case .chromium:
            return "Chromium"
        }
    }

    public var appBundleName: String {
        switch self {
        case .microsoftEdge:
            return "Microsoft Edge.app"
        case .googleChrome:
            return "Google Chrome.app"
        case .braveBrowser:
            return "Brave Browser.app"
        case .chromium:
            return "Chromium.app"
        }
    }

    public var defaultExecutableName: String {
        switch self {
        case .microsoftEdge:
            return "Microsoft Edge"
        case .googleChrome:
            return "Google Chrome"
        case .braveBrowser:
            return "Brave Browser"
        case .chromium:
            return "Chromium"
        }
    }
}

public struct InstalledChromiumBrowser: Equatable, Hashable, Sendable, Codable {
    public let brand: ChromiumBrowserBrand
    public let displayName: String
    public let appBundleURL: URL
    public let executableURL: URL

    public init(
        brand: ChromiumBrowserBrand,
        displayName: String,
        appBundleURL: URL,
        executableURL: URL
    ) {
        self.brand = brand
        self.displayName = displayName
        self.appBundleURL = appBundleURL
        self.executableURL = executableURL
    }
}

public struct XboxRuntimeEnvironment: Equatable, Sendable {
    public let installedChromiumBrowsers: [InstalledChromiumBrowser]
    public let greenlightAppURL: URL?

    public static let empty = XboxRuntimeEnvironment()

    public init(
        installedChromiumBrowsers: [InstalledChromiumBrowser] = [],
        greenlightAppURL: URL? = nil
    ) {
        self.installedChromiumBrowsers = installedChromiumBrowsers
        self.greenlightAppURL = greenlightAppURL
    }

    public var isGreenlightInstalled: Bool {
        greenlightAppURL != nil
    }
}

public enum ResolvedXboxBackend: Equatable, Sendable {
    case chromiumAppMode(browser: InstalledChromiumBrowser)
    case wkWebView
    case greenlightSidecar(appURL: URL)

    public var backendKind: XboxStreamingBackendKind {
        switch self {
        case .chromiumAppMode:
            return .chromiumAppMode
        case .wkWebView:
            return .wkWebView
        case .greenlightSidecar:
            return .greenlightSidecar
        }
    }

    public var displayName: String {
        switch self {
        case .chromiumAppMode(let browser):
            return "\(browser.displayName) (App Mode)"
        case .wkWebView:
            return "Built-in WebKit"
        case .greenlightSidecar:
            return "Greenlight"
        }
    }

    public var shortLabel: String {
        switch self {
        case .chromiumAppMode(let browser):
            return browser.displayName
        case .wkWebView:
            return "WebKit"
        case .greenlightSidecar:
            return "Greenlight"
        }
    }
}

public struct XboxBackendSelectionResult: Equatable, Sendable {
    public let requested: XboxStreamingBackendKind
    public let resolved: ResolvedXboxBackend
    public let didFallback: Bool
    public let fallbackReason: String?

    public init(
        requested: XboxStreamingBackendKind,
        resolved: ResolvedXboxBackend,
        didFallback: Bool,
        fallbackReason: String?
    ) {
        self.requested = requested
        self.resolved = resolved
        self.didFallback = didFallback
        self.fallbackReason = fallbackReason
    }
}

public struct XboxActiveStreamSession: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let mode: XboxStreamMode
    public let backendKind: XboxStreamingBackendKind
    public let backendDisplayName: String
    public let processIdentifier: Int32?
    public let startedAt: Date

    public init(
        id: UUID = UUID(),
        mode: XboxStreamMode,
        backendKind: XboxStreamingBackendKind,
        backendDisplayName: String,
        processIdentifier: Int32? = nil,
        startedAt: Date = Date()
    ) {
        self.id = id
        self.mode = mode
        self.backendKind = backendKind
        self.backendDisplayName = backendDisplayName
        self.processIdentifier = processIdentifier
        self.startedAt = startedAt
    }
}

public enum RemotePlayDiagnosticState: Equatable, Sendable {
    case idle
    case probing
    case ready(detail: String)
    case wakingConsole(detail: String)
    case localNetworkDenied(detail: String)
    case consoleUnreachable(detail: String)

    public static let readyDefaultMessage = "Ready"
    public static let wakingConsoleDefaultMessage = "Waking Xbox console (15–30s)…"
    public static let localNetworkDeniedDefaultMessage = "Local Network permission denied — open System Settings → Privacy & Security → Local Network"
    public static let consoleUnreachableDefaultMessage = "Console unreachable — check Xbox Sleep power mode & UDP 9002"

    public static func defaultReady() -> RemotePlayDiagnosticState {
        .ready(detail: readyDefaultMessage)
    }

    public static func defaultWakingConsole() -> RemotePlayDiagnosticState {
        .wakingConsole(detail: wakingConsoleDefaultMessage)
    }

    public static func defaultLocalNetworkDenied() -> RemotePlayDiagnosticState {
        .localNetworkDenied(detail: localNetworkDeniedDefaultMessage)
    }

    public static func defaultConsoleUnreachable() -> RemotePlayDiagnosticState {
        .consoleUnreachable(detail: consoleUnreachableDefaultMessage)
    }

    public var headline: String {
        switch self {
        case .idle:
            return "Idle"
        case .probing:
            return "Checking Local Network…"
        case .ready:
            return "Ready"
        case .wakingConsole:
            return Self.wakingConsoleDefaultMessage
        case .localNetworkDenied:
            return "Local Network Permission Denied"
        case .consoleUnreachable:
            return "Xbox Console Unreachable"
        }
    }

    public var detailMessage: String {
        switch self {
        case .idle:
            return ""
        case .probing:
            return "Checking Local Network access and Xbox console availability…"
        case .ready(let detail):
            return detail
        case .wakingConsole(let detail):
            return detail
        case .localNetworkDenied(let detail):
            return detail
        case .consoleUnreachable(let detail):
            return detail
        }
    }

    public var isBlockingError: Bool {
        switch self {
        case .localNetworkDenied, .consoleUnreachable:
            return true
        case .idle, .probing, .ready, .wakingConsole:
            return false
        }
    }

    public var shouldOfferLocalNetworkSettings: Bool {
        if case .localNetworkDenied = self {
            return true
        }
        return false
    }

    public var isActiveBanner: Bool {
        switch self {
        case .probing, .wakingConsole, .localNetworkDenied, .consoleUnreachable:
            return true
        case .idle, .ready:
            return false
        }
    }
}

public enum XboxSessionRunnerError: Error, Equatable, LocalizedError, Sendable {
    case backendUnavailable(String)
    case disallowedURL(String)
    case launchFailed(String)

    public var errorDescription: String? {
        switch self {
        case .backendUnavailable(let detail):
            return "Xbox streaming backend unavailable: \(detail)"
        case .disallowedURL(let detail):
            return "Blocked disallowed Xbox URL: \(detail)"
        case .launchFailed(let detail):
            return "Failed to launch Xbox session: \(detail)"
        }
    }
}

public protocol XboxSessionRunning: Sendable {
    var backendKind: XboxStreamingBackendKind { get }
    var isAvailable: Bool { get }

    func launch(
        mode: XboxStreamMode,
        onExit: @escaping @Sendable (UUID) -> Void
    ) async throws -> XboxActiveStreamSession

    func focusSession(_ session: XboxActiveStreamSession) async -> Bool
    func terminateSession(_ session: XboxActiveStreamSession) async
}

public enum XboxAllowedDomainPolicy: Sendable {
    public static let allowedRootDomains: [String] = [
        "xbox.com",
        "xboxlive.com",
        "microsoft.com",
        "live.com",
        "live.net",
        "microsoftonline.com",
        "microsoftonline-p.com",
        "msauth.net",
        "msftauth.net",
        "msftidentity.com",
        "msidentity.com"
    ]

    public static func isAllowedURL(_ url: URL, allowAboutBlank: Bool = false) -> Bool {
        if allowAboutBlank && url.absoluteString.lowercased() == "about:blank" {
            return true
        }

        guard url.scheme?.lowercased() == "https" else {
            return false
        }

        if url.user != nil || url.password != nil {
            return false
        }

        if let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
           components.user != nil || components.password != nil {
            return false
        }

        guard var host = url.host?.lowercased(), !host.isEmpty else {
            return false
        }

        if host.hasSuffix(".") {
            host.removeLast()
        }

        guard !host.isEmpty else {
            return false
        }

        let forbiddenScalars = CharacterSet.whitespacesAndNewlines.union(.controlCharacters)
        if host.unicodeScalars.contains(where: { forbiddenScalars.contains($0) }) {
            return false
        }

        return allowedRootDomains.contains { domain in
            host == domain || host.hasSuffix("." + domain)
        }
    }
}
