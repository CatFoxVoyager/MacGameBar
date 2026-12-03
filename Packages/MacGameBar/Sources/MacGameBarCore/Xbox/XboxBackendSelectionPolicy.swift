import Foundation

public enum XboxBackendSelectionPolicy: Sendable {
    public static let chromiumPriorityOrder: [ChromiumBrowserBrand] = [
        .microsoftEdge,
        .googleChrome,
        .braveBrowser,
        .chromium
    ]

    public static func preferredChromiumBrowser(
        in environment: XboxRuntimeEnvironment
    ) -> InstalledChromiumBrowser? {
        for brand in chromiumPriorityOrder {
            if let match = environment.installedChromiumBrowsers.first(where: { $0.brand == brand }) {
                return match
            }
        }
        return nil
    }

    public static func resolve(
        preference: XboxStreamingBackendKind,
        environment: XboxRuntimeEnvironment
    ) -> XboxBackendSelectionResult {
        switch preference {
        case .auto:
            if let browser = preferredChromiumBrowser(in: environment) {
                return XboxBackendSelectionResult(
                    requested: .auto,
                    resolved: .chromiumAppMode(browser: browser),
                    didFallback: false,
                    fallbackReason: nil
                )
            }
            return XboxBackendSelectionResult(
                requested: .auto,
                resolved: .wkWebView,
                didFallback: false,
                fallbackReason: "No Chromium browser installed — using Built-in WebKit"
            )

        case .chromiumAppMode:
            if let browser = preferredChromiumBrowser(in: environment) {
                return XboxBackendSelectionResult(
                    requested: .chromiumAppMode,
                    resolved: .chromiumAppMode(browser: browser),
                    didFallback: false,
                    fallbackReason: nil
                )
            }
            return XboxBackendSelectionResult(
                requested: .chromiumAppMode,
                resolved: .wkWebView,
                didFallback: true,
                fallbackReason: "No Chromium browser (Edge, Chrome, Brave, or Chromium) found — using Built-in WebKit"
            )

        case .wkWebView:
            return XboxBackendSelectionResult(
                requested: .wkWebView,
                resolved: .wkWebView,
                didFallback: false,
                fallbackReason: nil
            )

        case .greenlightSidecar:
            if let url = environment.greenlightAppURL {
                return XboxBackendSelectionResult(
                    requested: .greenlightSidecar,
                    resolved: .greenlightSidecar(appURL: url),
                    didFallback: false,
                    fallbackReason: nil
                )
            }
            return XboxBackendSelectionResult(
                requested: .greenlightSidecar,
                resolved: .wkWebView,
                didFallback: true,
                fallbackReason: "Greenlight.app not found in /Applications — using Built-in WebKit"
            )
        }
    }
}
