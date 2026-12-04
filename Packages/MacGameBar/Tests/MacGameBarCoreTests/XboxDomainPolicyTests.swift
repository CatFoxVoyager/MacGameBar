import Foundation
import Testing
import MacGameBarCore

@Suite("XboxAllowedDomainPolicy, Stream URLs & Remote Play Diagnostic State Tests")
struct XboxDomainPolicyTests {
    @Test("XboxStreamMode launch URLs and ecosystems match Xbox Cloud Gaming and Remote Play contracts")
    func streamModeLaunchURLsAndEcosystems() {
        #expect(XboxStreamMode.cloudGaming.launchURL.absoluteString == "https://www.xbox.com/play")
        #expect(XboxStreamMode.cloudGaming.ecosystem == .xboxCloud)
        #expect(XboxStreamMode.cloudGaming.displayName == "Xbox Cloud Gaming")
        #expect(XboxAllowedDomainPolicy.isAllowedURL(XboxStreamMode.cloudGaming.launchURL))

        #expect(XboxStreamMode.remotePlay.launchURL.absoluteString == "https://www.xbox.com/remoteplay")
        #expect(XboxStreamMode.remotePlay.ecosystem == .xboxRemotePlay)
        #expect(XboxStreamMode.remotePlay.displayName == "Xbox Remote Play")
        #expect(XboxAllowedDomainPolicy.isAllowedURL(XboxStreamMode.remotePlay.launchURL))
    }

    @Test("XboxAllowedDomainPolicy accepts HTTPS exact roots, OAuth subdomains, mixed case, and single trailing dot FQDN")
    func allowsValidHTTPSRootsAndSubdomains() throws {
        let allowedURLStrings = [
            "https://xbox.com/play",
            "https://www.xbox.com/play",
            "https://www.xbox.com/remoteplay",
            "https://WWW.XBOX.COM/en-US/play",
            "https://www.xbox.com./play",
            "https://sisu.xboxlive.com/connect/XboxLive/",
            "https://xhome.gssv-play-prod.xboxlive.com/v5/sessions/home/play",
            "https://microsoft.com",
            "https://account.microsoft.com/devices",
            "https://live.com",
            "https://login.live.com/oauth20_authorize.srf",
            "https://microsoftonline.com",
            "https://login.microsoftonline.com/common/oauth2/v2.0/authorize",
            "https://msauth.net",
            "https://aadcdn.msauth.net/shared/1.0/content/js/app.js",
            "https://msftauth.net",
            "https://aadcdn.msftauth.net/shared/1.0/content/js/app.js"
        ]

        for rawURL in allowedURLStrings {
            let url = try #require(URL(string: rawURL))
            #expect(XboxAllowedDomainPolicy.isAllowedURL(url), "Expected allowed URL: \(rawURL)")
        }
    }

    @Test("XboxAllowedDomainPolicy rejects non-HTTPS schemes, lookalike domains, double trailing dots, userinfo, and default about:blank")
    func rejectsDisallowedAndAdversarialURLs() throws {
        let disallowedURLStrings = [
            "http://www.xbox.com/play",
            "http://login.live.com/",
            "https://evil-xbox.com/play",
            "https://xbox.com.attacker.org/play",
            "https://xbox.com.evil.org",
            "https://microsoft.com.evil.net/login",
            "https://notlive.com/",
            "https://www.xbox.com../play",
            "https://xbox.com@evil.example/play",
            "https://www.xbox.com@evil.org/play",
            "https://user:pass@www.xbox.com/play",
            "javascript:alert(1)",
            "file:///etc/passwd",
            "data:text/html,hi",
            "ftp://www.xbox.com/play"
        ]

        for rawURL in disallowedURLStrings {
            let url = try #require(URL(string: rawURL))
            #expect(!XboxAllowedDomainPolicy.isAllowedURL(url), "Expected rejected URL: \(rawURL)")
        }

        let aboutBlank = try #require(URL(string: "about:blank"))
        #expect(!XboxAllowedDomainPolicy.isAllowedURL(aboutBlank))
        #expect(XboxAllowedDomainPolicy.isAllowedURL(aboutBlank, allowAboutBlank: true))
    }

    @Test("AgentSettings defaults xboxBackendKind to wkWebView and showXboxGuideHint to true while preserving RemotePlayDiagnosticState helpers")
    func agentSettingsDefaultsAndRemotePlayDiagnostics() {
        let settings = AgentSettings.default
        #expect(settings.xboxBackendKind == .wkWebView)
        #expect(settings.showXboxGuideHint == true)

        let idle = RemotePlayDiagnosticState.idle
        #expect(idle.isActiveBanner == false)
        #expect(idle.isBlockingError == false)
        #expect(idle.shouldOfferLocalNetworkSettings == false)

        let probing = RemotePlayDiagnosticState.probing
        #expect(probing.isActiveBanner == true)
        #expect(probing.isBlockingError == false)

        let ready = RemotePlayDiagnosticState.defaultReady()
        #expect(ready.isActiveBanner == false)
        #expect(ready.isBlockingError == false)
        #expect(ready.detailMessage == "Ready")

        let waking = RemotePlayDiagnosticState.defaultWakingConsole()
        #expect(waking.isActiveBanner == true)
        #expect(waking.isBlockingError == false)
        #expect(waking.detailMessage == "Waking Xbox console (15–30s)…")

        let denied = RemotePlayDiagnosticState.defaultLocalNetworkDenied()
        #expect(denied.isActiveBanner == true)
        #expect(denied.isBlockingError == true)
        #expect(denied.shouldOfferLocalNetworkSettings == true)
        #expect(denied.detailMessage.contains("Local Network"))

        let unreachable = RemotePlayDiagnosticState.defaultConsoleUnreachable()
        #expect(unreachable.isActiveBanner == true)
        #expect(unreachable.isBlockingError == true)
        #expect(unreachable.shouldOfferLocalNetworkSettings == false)
        #expect(unreachable.detailMessage.contains("UDP 9002"))
    }
}
