import Foundation
import Testing
import MacGameBarCore

@Suite("XboxBackendSelectionPolicy Priority & Fallback Tests")
struct XboxBackendSelectionTests {
    private func makeBrowser(_ brand: ChromiumBrowserBrand) -> InstalledChromiumBrowser {
        let bundleURL = URL(fileURLWithPath: "/Applications/\(brand.appBundleName)")
        let executableURL = bundleURL
            .appendingPathComponent("Contents/MacOS/\(brand.defaultExecutableName)")
        return InstalledChromiumBrowser(
            brand: brand,
            displayName: brand.displayName,
            appBundleURL: bundleURL,
            executableURL: executableURL
        )
    }

    @Test("Auto preference selects Microsoft Edge ahead of Chrome, Brave, and Chromium regardless of array order")
    func autoPrefersEdgeRegardlessOfOrder() {
        let edge = makeBrowser(.microsoftEdge)
        let chrome = makeBrowser(.googleChrome)
        let brave = makeBrowser(.braveBrowser)
        let chromium = makeBrowser(.chromium)

        let environment = XboxRuntimeEnvironment(
            installedChromiumBrowsers: [chromium, brave, chrome, edge],
            greenlightAppURL: URL(fileURLWithPath: "/Applications/Greenlight.app")
        )

        let result = XboxBackendSelectionPolicy.resolve(preference: .auto, environment: environment)
        #expect(result.requested == .auto)
        #expect(result.resolved == .chromiumAppMode(browser: edge))
        #expect(result.resolved.backendKind == .chromiumAppMode)
        #expect(result.resolved.displayName == "Microsoft Edge (App Mode)")
        #expect(result.resolved.shortLabel == "Microsoft Edge")
        #expect(result.didFallback == false)
        #expect(result.fallbackReason == nil)
    }

    @Test("Auto preference cascades Edge -> Chrome -> Brave -> Chromium -> Built-in WebKit cleanly")
    func autoCascadesThroughChromiumOrderThenWebKit() {
        let chrome = makeBrowser(.googleChrome)
        let brave = makeBrowser(.braveBrowser)
        let chromium = makeBrowser(.chromium)

        let chromeResult = XboxBackendSelectionPolicy.resolve(
            preference: .auto,
            environment: XboxRuntimeEnvironment(installedChromiumBrowsers: [chromium, brave, chrome])
        )
        #expect(chromeResult.resolved == .chromiumAppMode(browser: chrome))
        #expect(chromeResult.didFallback == false)

        let braveResult = XboxBackendSelectionPolicy.resolve(
            preference: .auto,
            environment: XboxRuntimeEnvironment(installedChromiumBrowsers: [chromium, brave])
        )
        #expect(braveResult.resolved == .chromiumAppMode(browser: brave))
        #expect(braveResult.didFallback == false)

        let chromiumResult = XboxBackendSelectionPolicy.resolve(
            preference: .auto,
            environment: XboxRuntimeEnvironment(installedChromiumBrowsers: [chromium])
        )
        #expect(chromiumResult.resolved == .chromiumAppMode(browser: chromium))
        #expect(chromiumResult.didFallback == false)

        let emptyResult = XboxBackendSelectionPolicy.resolve(
            preference: .auto,
            environment: .empty
        )
        #expect(emptyResult.requested == .auto)
        #expect(emptyResult.resolved == .wkWebView)
        #expect(emptyResult.resolved.backendKind == .wkWebView)
        #expect(emptyResult.resolved.displayName == "Built-in WebKit")
        #expect(emptyResult.resolved.shortLabel == "WebKit")
        #expect(emptyResult.didFallback == false)
        #expect(emptyResult.fallbackReason?.isEmpty == false)
    }

    @Test("Explicit Built-in WebKit overrides installed Chromium browsers and Greenlight")
    func explicitWebKitAlwaysSelectsWebKit() {
        let environment = XboxRuntimeEnvironment(
            installedChromiumBrowsers: [makeBrowser(.microsoftEdge), makeBrowser(.googleChrome)],
            greenlightAppURL: URL(fileURLWithPath: "/Applications/Greenlight.app")
        )

        let result = XboxBackendSelectionPolicy.resolve(preference: .wkWebView, environment: environment)
        #expect(result.requested == .wkWebView)
        #expect(result.resolved == .wkWebView)
        #expect(result.didFallback == false)
        #expect(result.fallbackReason == nil)
    }

    @Test("Explicit Chromium App Mode uses installed browser or falls back to WebKit with diagnostic reason")
    func explicitChromiumAppModeAndUnavailableFallback() {
        let chrome = makeBrowser(.googleChrome)
        let available = XboxBackendSelectionPolicy.resolve(
            preference: .chromiumAppMode,
            environment: XboxRuntimeEnvironment(installedChromiumBrowsers: [chrome])
        )
        #expect(available.resolved == .chromiumAppMode(browser: chrome))
        #expect(available.didFallback == false)
        #expect(available.fallbackReason == nil)

        let unavailable = XboxBackendSelectionPolicy.resolve(
            preference: .chromiumAppMode,
            environment: .empty
        )
        #expect(unavailable.requested == .chromiumAppMode)
        #expect(unavailable.resolved == .wkWebView)
        #expect(unavailable.didFallback == true)
        #expect(unavailable.fallbackReason?.isEmpty == false)
    }

    @Test("Explicit Greenlight sidecar selects installed app or falls back cleanly to Built-in WebKit")
    func explicitGreenlightPresentAndMissing() {
        let greenlightURL = URL(fileURLWithPath: "/Applications/Greenlight.app")
        let installedEnv = XboxRuntimeEnvironment(
            installedChromiumBrowsers: [makeBrowser(.microsoftEdge)],
            greenlightAppURL: greenlightURL
        )
        #expect(installedEnv.isGreenlightInstalled == true)

        let available = XboxBackendSelectionPolicy.resolve(
            preference: .greenlightSidecar,
            environment: installedEnv
        )
        #expect(available.requested == .greenlightSidecar)
        #expect(available.resolved == .greenlightSidecar(appURL: greenlightURL))
        #expect(available.resolved.backendKind == .greenlightSidecar)
        #expect(available.resolved.displayName == "Greenlight")
        #expect(available.resolved.shortLabel == "Greenlight")
        #expect(available.didFallback == false)
        #expect(available.fallbackReason == nil)

        #expect(XboxRuntimeEnvironment.empty.isGreenlightInstalled == false)
        let missing = XboxBackendSelectionPolicy.resolve(
            preference: .greenlightSidecar,
            environment: .empty
        )
        #expect(missing.requested == .greenlightSidecar)
        #expect(missing.resolved == .wkWebView)
        #expect(missing.didFallback == true)
        #expect(missing.fallbackReason?.isEmpty == false)
    }

    @Test("XboxStreamingBackendKind persisted raw value decoding round-trips all cases and defaults unknown to wkWebView")
    func persistedRawValueDecoding() {
        for kind in XboxStreamingBackendKind.allCases {
            #expect(XboxStreamingBackendKind(persistedRawValue: kind.rawValue) == kind)
            #expect(kind.id == kind.rawValue)
            #expect(!kind.displayName.isEmpty)
            #expect(!kind.shortBadgeLabel.isEmpty)
        }

        #expect(XboxStreamingBackendKind(persistedRawValue: nil) == .wkWebView)
        #expect(XboxStreamingBackendKind(persistedRawValue: "") == .wkWebView)
        #expect(XboxStreamingBackendKind(persistedRawValue: "unknownBackend") == .wkWebView)
    }
}
