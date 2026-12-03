---
phase: 04-xbox-play-cloud-gaming-remote-play-guide-arbitration
verified: 2026-12-03T12:08:20Z
status: human_needed
score: 14/18 must-haves verified
covered_files:
  - ".planning/phases/04-xbox-play-cloud-gaming-remote-play-guide-arbitration/04-01-PLAN.md"
  - ".planning/phases/04-xbox-play-cloud-gaming-remote-play-guide-arbitration/04-01-SUMMARY.md"
  - ".planning/phases/04-xbox-play-cloud-gaming-remote-play-guide-arbitration/04-02-PLAN.md"
  - ".planning/phases/04-xbox-play-cloud-gaming-remote-play-guide-arbitration/04-02-SUMMARY.md"
  - ".planning/phases/04-xbox-play-cloud-gaming-remote-play-guide-arbitration/04-03-PLAN.md"
  - ".planning/phases/04-xbox-play-cloud-gaming-remote-play-guide-arbitration/04-03-SUMMARY.md"
  - "App/Info.plist"
  - "Packages/MacGameBar/Package.swift"
  - "Packages/MacGameBar/Sources/MacGameBarCore/Models/AgentDiagnostics.swift"
  - "Packages/MacGameBar/Sources/MacGameBarCore/Models/XboxPlayModels.swift"
  - "Packages/MacGameBar/Sources/MacGameBarCore/State/AppStateMachine.swift"
  - "Packages/MacGameBar/Sources/MacGameBarCore/Xbox/GuideArbitrationPolicy.swift"
  - "Packages/MacGameBar/Sources/MacGameBarCore/Xbox/XboxBackendSelectionPolicy.swift"
  - "Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift"
  - "Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/DiagnosticFeedbackService.swift"
  - "Packages/MacGameBar/Sources/MacGameBarMacOS/Xbox/ChromiumAppModeSessionRunner.swift"
  - "Packages/MacGameBar/Sources/MacGameBarMacOS/Xbox/GreenlightSidecarRunner.swift"
  - "Packages/MacGameBar/Sources/MacGameBarMacOS/Xbox/RemotePlayDiagnosticsService.swift"
  - "Packages/MacGameBar/Sources/MacGameBarMacOS/Xbox/WKWebViewSessionRunner.swift"
  - "Packages/MacGameBar/Sources/MacGameBarUI/Overlay/CompactOverlayView.swift"
  - "Packages/MacGameBar/Sources/MacGameBarUI/Overlay/RemotePlayDiagnosticBannerView.swift"
  - "Packages/MacGameBar/Sources/MacGameBarUI/SettingsView.swift"
  - "Packages/MacGameBar/Tests/MacGameBarCoreTests/GuideArbitrationTests.swift"
  - "Packages/MacGameBar/Tests/MacGameBarCoreTests/XboxBackendSelectionTests.swift"
  - "Packages/MacGameBar/Tests/MacGameBarCoreTests/XboxDomainPolicyTests.swift"
covered_digest: "v4:sha256:5eabc6fb7643d886cbe4b9c863c59d9587733932dc3d8e3716d274eb53a002f8"
behavior_unverified: 4
overrides_applied: 0
behavior_unverified_items:
  - truth: "SC-1 (Physical macOS Xbox Cloud Gaming & Persistent Sign-In): User launches Xbox Cloud Gaming (xbox.com/play) directly into a chromeless full-screen session with persistent Microsoft sign-in across reboots and full controller + rumble passthrough"
    test: "On the Apple Silicon Mac mini with an Xbox controller connected, summon MacGameBar, press A on Xbox Cloud Gaming, complete Microsoft OAuth/MFA sign-in, play a cloud stream testing audio autoplay + controller + rumble passthrough, then reboot macOS and relaunch (04-UAT.md Test #1)"
    expected: "Chromeless full-screen xbox.com/play opens cleanly without popup auth breaks, controller and rumble pass through with autoplay audio, and Microsoft sign-in persists across app restarts and macOS reboot"
    why_human: "Requires physical Apple Silicon WindowServer session, live Microsoft Xbox Game Pass account OAuth/MFA authentication, WebKit/Chromium Gamepad API + rumble hardware observation, and reboot persistence check (tracked as [pending] in 04-UAT.md)"
  - truth: "SC-2 (Physical macOS Xbox Remote Play, Local Network Privacy & Console Wake): User launches Xbox Remote Play (xbox.com/remoteplay) into chromeless full-screen from a local Xbox console with controller-readable wake/connection status and actionable macOS Local Network Privacy diagnostics"
    test: "Trigger Xbox Remote Play / Check Network on the Mac mini, observe macOS Local Network permission prompt and RemotePlayDiagnosticBannerView denial/unreachable remediation paths by controller, then allow Local Network and wake a home Xbox in Sleep power mode (04-UAT.md Test #2)"
    expected: "macOS prompts with NSLocalNetworkUsageDescription; denial/unreachable states present controller-navigable Open Local Network Settings / Retry / Launch Anyway / Dismiss actions; permitted LAN wakes the Xbox console (15–30s) and opens chromeless full-screen xbox.com/remoteplay"
    why_human: "Requires live macOS 15+ Local Network TCC prompt interaction and a physical Xbox console in Sleep power mode on the local LAN (tracked as [pending] in 04-UAT.md)"
  - truth: "SC-3 (Physical macOS Pluggable Streaming Runtime Switching): Xbox streaming runs behind a pluggable SessionRunner interface defaulting to an isolated Chromium/Edge --app --start-fullscreen --user-data-dir container, with a hardened built-in WKWebView fallback and optional Greenlight sidecar detection"
    test: "Verify Auto resolves to Built-in WebKit on the zero-Chromium Mac mini, then install Edge/Chrome (and optionally Greenlight.app), click Refresh in Settings -> Xbox Play, verify Auto upgrades to isolated Chromium App Mode with 0o700 XboxProfile, and verify explicit backend switching (04-UAT.md Test #3)"
    expected: "Built-in WebKit launches cleanly out of the box when no Chromium browser is installed; installing Edge/Chrome upgrades Auto to Chromium App Mode with persistent isolated XboxProfile; Greenlight.app is detected when present"
    why_human: "Live Mac mini currently has zero Chromium browsers and no Greenlight.app installed; requires interactive browser installation and visual runtime verification (tracked as [pending] in 04-UAT.md)"
  - truth: "SC-4 (Physical macOS In-Stream Guide Arbitration & 4.5s Hint Badge): Inside an active Xbox stream, a short Xbox Guide press opens the in-stream Xbox Dashboard while a long-press Guide or View + Menu summons MacGameBar, accompanied by a first-launch hint badge"
    test: "Enter a live Xbox Cloud or Remote Play stream on the Mac mini, observe the 4.5s top-center non-activating Guide Hint Badge, test short Guide (<500ms) opening the Xbox Dashboard, then test Hold Guide (>=500ms) and View + Menu summoning MacGameBar and Guide/B dismissing back to the stream (04-UAT.md Test #4)"
    expected: "4.5s hint badge floats non-activating without stealing stream focus; short Guide opens in-stream Xbox Dashboard without summoning MacGameBar; Hold Guide and View + Menu summon MacGameBar over the stream; Guide or B dismisses back cleanly"
    why_human: "Requires physical Xbox controller hardware, active WebKit/Chromium Xbox stream window focus, and real-time in-stream Xbox Dashboard vs. MacGameBar overlay observation (tracked as [pending] in 04-UAT.md)"
human_verification:
  - test: "Xbox Cloud Gaming Chromeless Full-Screen Launch, Persistent Microsoft OAuth & Controller/Rumble Passthrough (04-UAT.md #1, XBOX-01, D-01, D-02, D-03)"
    expected: "Pressing A once on Xbox Cloud Gaming launches chromeless full-screen xbox.com/play, completes Microsoft OAuth/MFA cleanly, passes controller + rumble + audio through without clicks, and persists Microsoft sign-in across restarts and macOS reboot."
    why_human: "Requires live Microsoft OAuth/MFA login, physical Xbox controller + rumble hardware, and macOS reboot persistence testing."
  - test: "Xbox Remote Play Local Network Privacy Prompt, Sleep-Wake Diagnostics & Chromeless Console Stream (04-UAT.md #2, XBOX-02, D-05, D-08)"
    expected: "Triggers macOS Local Network prompt using NSLocalNetworkUsageDescription, renders controller-navigable RemotePlayDiagnosticBannerView remediation on denial/unreachable states, wakes a home Xbox in Sleep mode (15–30s), and streams xbox.com/remoteplay full screen."
    why_human: "Requires live macOS Local Network TCC permission prompt and a physical home Xbox console on LAN."
  - test: "Pluggable Streaming Runtime Selection (Built-in WebKit Fallback, Chromium App Mode & Optional Greenlight Sidecar) (04-UAT.md #3, XBOX-03, D-01..D-04, D-08)"
    expected: "Auto uses Built-in WebKit cleanly on the zero-Chromium Mac mini, automatically upgrades to Edge/Chrome App Mode with isolated 0o700 XboxProfile once installed, and detects optional Greenlight.app in Settings."
    why_human: "Live Mac mini currently has zero Chromium browsers and no Greenlight.app installed; requires interactive runtime installation and launch check."
  - test: "In-Stream Context-Aware Guide Button Arbitration & 4.5s First-Launch Hint Badge (04-UAT.md #4, XBOX-04, D-06, D-07)"
    expected: "4.5s non-activating top-center Guide Hint Badge displays on first Xbox stream entry without stealing focus; short Guide opens in-stream Xbox Dashboard; Hold Guide (>=500ms) or View + Menu summons MacGameBar above the stream; Guide or B dismisses back cleanly."
    why_human: "Requires physical Xbox controller + active live Xbox stream to verify real-time Xbox Dashboard pass-through vs. MacGameBar summon."
---

# Phase 4: Xbox Play — Cloud Gaming, Remote Play & Guide Arbitration Verification Report

**Phase Goal:** Users can launch Xbox Cloud Gaming and Xbox Remote Play directly into chromeless full-screen controller-ready sessions with seamless in-stream Guide button arbitration.
**Verified:** 2026-12-03T12:08:20Z
**Status:** `human_needed` *(0 code, build, test, wiring, or security gaps; all 14 automated truths and 83/83 Swift Testing unit tests across 17 suites passed live on Apple Silicon `macmini`; 4 physical interactive Xbox Cloud Gaming / Remote Play / runtime switching / in-stream Guide arbitration checks remain `[pending]` in `04-UAT.md`)*
**Re-verification:** No — initial verification

## Goal Achievement

### Observable Truths

| # | Truth | Status | Evidence |
|---|-------|--------|----------|
| 1 | `XboxPlayModels` defines `XboxStreamMode` (`.cloudGaming` -> `https://www.xbox.com/play`, `.remotePlay` -> `https://www.xbox.com/remoteplay`), `XboxStreamingBackendKind` (`.auto`, `.chromiumAppMode`, `.wkWebView`, `.greenlightSidecar`), `ChromiumBrowserBrand`, `InstalledChromiumBrowser`, `XboxRuntimeEnvironment`, `ResolvedXboxBackend`, `XboxBackendSelectionResult`, `XboxActiveStreamSession`, `RemotePlayDiagnosticState`, `XboxSessionRunnerError`, `XboxSessionRunning`, and strict HTTPS `XboxAllowedDomainPolicy` in pure Foundation-only Swift | ✓ VERIFIED | Inspected `XboxPlayModels.swift` lines 1–434 (`allowedRootDomains` = `xbox.com`, `microsoft.com`, `live.com`, `microsoftonline.com`, `msauth.net`, `msftauth.net`; checks `https`, `URL.user`/`password`, `URLComponents.user`/`password`, single trailing dot, forbidden control/whitespace scalars, exact/subdomain match); 4/4 tests in `XboxDomainPolicyTests` passed live on `macmini`. |
| 2 | `XboxBackendSelectionPolicy` resolves `.auto` by prioritizing installed Edge -> Chrome -> Brave -> Chromium for `ChromiumAppModeSessionRunner` and automatically falling back to Built-in WebKit (`didFallback == false`) when zero Chromium browsers are installed, while honoring explicit overrides and falling back cleanly (`didFallback == true`) with diagnostic reason when a requested runtime is absent | ✓ VERIFIED | Inspected `XboxBackendSelectionPolicy.swift` lines 1–84 (`chromiumPriorityOrder = [.microsoftEdge, .googleChrome, .braveBrowser, .chromium]`); 6/6 tests in `XboxBackendSelectionTests` passed live on `macmini` covering unsorted priority arrays, zero-browser `.auto` -> `.wkWebView`, explicit overrides, and `persistedRawValue` round-trips. |
| 3 | `GuideArbitrationPolicy` and `AppStateMachine.handleTrigger(_:at:activeXboxStream:)` implement context-aware Guide button arbitration: outside Xbox streams short Guide, long Guide, and fallback chord all summon MacGameBar; inside an active Xbox stream while hidden, short Guide passes through (`[]`, zero presentation/drain mutation) while long Guide and fallback chord summon MacGameBar; whenever MacGameBar is visible, any trigger or `B` at root dismisses cleanly | ✓ VERIFIED | Inspected `GuideArbitrationPolicy.swift` lines 1–33 and `AppStateMachine.swift` lines 60–84; 4/4 tests in `GuideArbitrationTests` (exhaustive policy matrix + end-to-end `AppStateMachine` state transitions) passed live on `macmini`. |
| 4 | `AgentSettings` persists `xboxBackendKind` (default `.auto`) and `showXboxGuideHint` (default `true`) without breaking existing Phase 1–3 callers | ✓ VERIFIED | Inspected `AgentDiagnostics.swift` lines 39–70 and `AgentCoordinator.swift` lines 169–193, 482–499; verified by `agentSettingsDefaultsAndRemotePlayDiagnostics` and zero regressions across all 69 Phase 1–3 tests. |
| 5 | `App/Info.plist` declares `NSLocalNetworkUsageDescription` explaining Xbox Remote Play local network discovery and `Packages/MacGameBar/Package.swift` links Apple first-party `WebKit` and `Network` frameworks into `MacGameBarMacOS` | ✓ VERIFIED | Inspected `App/Info.plist` lines 29–30 and `Packages/MacGameBar/Package.swift` lines 32–34 (`dependencies: []`); live `plutil -lint`, `defaults read` on bundled `dist/MacGameBar.app/Contents/Info.plist`, and `otool -L` confirm `NSLocalNetworkUsageDescription`, `Network.framework`, and `WebKit.framework`. |
| 6 | `ChromiumBrowserDetector` detects installed Edge, Chrome, Brave, and Chromium across `/Applications` and `~/Applications` plus optional `Greenlight.app`, and `ChromiumAppModeSessionRunner` launches chromeless fullscreen `--app` sessions directly via `Foundation.Process` (never `/bin/sh`) with owner-only `0o700` isolated `~/Library/Application Support/MacGameBar/XboxProfile`, `--autoplay-policy=no-user-gesture-required`, strict `XboxAllowedDomainPolicy` guard, and tracked PID focus/termination/exit lifecycle | ✓ VERIFIED | Inspected `ChromiumAppModeSessionRunner.swift` lines 1–250 (fixed `/Applications` & `~/Applications` bundle search, `XboxAllowedDomainPolicy.isAllowedURL` guard at line 124, `0o700` profile creation at lines 229–249, direct `Process` argument array at lines 138–147, `NSLock`-guarded one-shot `terminationHandler`, modern `activate(options: [])`). |
| 7 | `WKWebViewSessionRunner` hosts a hardened borderless key/main-capable screen-filling `XboxStreamWindow` (`NSWindow`, never `toggleFullScreen`) with persistent `WKWebsiteDataStore.default()`, autoplay media enabled, desktop Safari User-Agent, `isElementFullscreenEnabled`, OAuth/MFA popup `createWebViewWith` reusing WebKit's passed `configuration` and restoring primary focus on close, forced `makeFirstResponder(webView)`, and strict `XboxAllowedDomainPolicy` HTTPS navigation enforcement | ✓ VERIFIED | Inspected `WKWebViewSessionRunner.swift` lines 1–320 (`XboxStreamWindow` `canBecomeKey`/`canBecomeMain` at lines 7–10, `websiteDataStore = .default()`, `mediaTypesRequiringUserActionForPlayback = []`, `isElementFullscreenEnabled = true`, Safari UA, `decidePolicyFor` allowlist at lines 107–124, popup `configuration` reuse at lines 134–175, `restorePrimaryFocus()` on `webViewDidClose`/`windowWillClose`, forced `makeFirstResponder`). |
| 8 | `GreenlightSidecarRunner` detects and launches `/Applications/Greenlight.app` or `~/Applications/Greenlight.app` via `@MainActor` `NSWorkspace.openApplication` with PID tracking, focus/termination, and `didTerminateApplicationNotification` exit observation | ✓ VERIFIED | Inspected `GreenlightSidecarRunner.swift` lines 1–161 (`@MainActor` `openAndObserveGreenlight` capturing `pid_t`, registering `didTerminateApplicationNotification` observer, handling immediate termination, and modern `activate(options: [])` / `terminate()`). |
| 9 | `RemotePlayDiagnosticsService` uses bounded (`2.5s`) `Network` `NWBrowser` probing per Apple TN3179 (`kDNSServiceErr_PolicyDenied` `-65570` / POSIX `EPERM`/`EACCES`) with `NSLock`-guarded one-shot completion + cancellation safety and a System Settings Local Network deep-link, while `DiagnosticFeedbackService` provides the `4.5s` passive `.nonactivatingPanel` top-center Xbox Guide Hint Badge (`presentHintBanner`) and `AgentCoordinator` wires end-to-end Xbox launches, launch timestamp persistence, context-aware Guide arbitration, and first-launch Hint Badge delivery | ✓ VERIFIED | Inspected `RemotePlayDiagnosticsService.swift` lines 1–182 (`ProbeCompletionBox` + `withTaskCancellationHandler`, `isLocalNetworkPolicyDenied`, `Privacy_LocalNetwork` URL), `DiagnosticFeedbackService.swift` lines 34–57, 199–208 (`520x68` top-center `.nonactivatingPanel`, `orderFrontRegardless()`, `4.5s` cancellable dismiss), and `AgentCoordinator.swift` lines 473–621, 884–905, 986–1025, 1084–1118. |
| 10 | `CompactOverlayView` replaces Phase 2 Xbox placeholders with live one-press Xbox Cloud Gaming and Xbox Remote Play launcher tiles displaying the resolved runtime badge, updates Active Session with active Xbox stream title/backend and Guide arbitration reminder, and renders Xbox-specific subtitles in the launch progress banner | ✓ VERIFIED | Inspected `CompactOverlayView.swift` lines 72–89, 250–307, 521–585, 890–912, 1007–1025; zero `"(Phase 4)"` placeholders remain; live resolved badges (`WebKit`/`Edge`/`Chrome`/`Brave`/`Chromium`/`Greenlight`/`Active`) and `Live` Active Session pill wired to `AgentCoordinator`. |
| 11 | `RemotePlayDiagnosticBannerView` renders controller-navigable Xbox Remote Play wake and Local Network Privacy diagnostic states (`Open Local Network Settings`, `Retry`, `Launch Anyway`, `Dismiss`) driven strictly by `FocusNavigationEngine` via `coordinator.focusedNodeID` and dynamic `FocusGraph` swapping with zero `@FocusState` | ✓ VERIFIED | Inspected `RemotePlayDiagnosticBannerView.swift` lines 1–360 and `CompactOverlayView.swift` lines 192–211, 236–247, 989–1005 (`focusGraph(for:)` swaps atomically across `.onAppear`, `steamGames`, `remotePlayDiagnosticState`, and `launchProgress.isLaunching`; 0 `@FocusState` hits). |
| 12 | `SettingsView` exposes the **Xbox Play** section with Streaming Backend picker (`Auto (Recommended)`, `Chromium App Mode`, `Built-in WebKit`, `Greenlight`), live Active Runtime status pill and fallback warning, Detected Browsers & Greenlight readout with `Refresh`, `Show Xbox Stream Guide Hint` toggle with `Preview Hint Badge`, and `Check Local Network` / `Open Local Network Settings…` controls | ✓ VERIFIED | Inspected `SettingsView.swift` lines 14–117, 210–270 (bounded scrollable grouped `Form`, live `resolvedXboxBackend`, `xboxRuntimeEnvironment`, `previewXboxGuideHint`, `runRemotePlayDiagnostics`, `openLocalNetworkSettings`). |
| 13 | All security, anti-regression, and prohibition invariants pass across the codebase (`XboxAllowedDomainPolicy` strict HTTPS allowlist on `WKWebViewSessionRunner` & `ChromiumAppModeSessionRunner`, reused `WKWebViewConfiguration` in OAuth popups, zero `toggleFullScreen`, zero `activateIgnoringOtherApps`, zero `/bin/sh` shell invocation, zero `print()`, zero `@FocusState`, Foundation-only `MacGameBarCore`, zero `SwiftUI` in `MacGameBarMacOS`, zero unguarded macOS 26 APIs, zero Phase 2 `"(Phase 4)"` placeholders, zero debt/stub markers, 0 CRLF) | ✓ VERIFIED | Automated static scan across all Swift sources confirmed 0 violations across every invariant check and 0 CRLF bytes across all 19 Phase 4 files. |
| 14 | Live remote verification on `ssh -o BatchMode=yes macmini` (`arm64`, `macOS 27.2.1`, Swift 6.1.2) passes `plutil -lint`, all 17 Swift Testing suites (`83/83` tests), `swift build --product MacGameBar`, `./scripts/dev-run.sh --build-only --adhoc`, `codesign --verify --verbose=2 dist/MacGameBar.app`, Hardened Runtime entitlements, bundled `Info.plist` keys (`LSUIElement=1`, `CFBundleIdentifier=com.macgamebar.MacGameBar`, non-empty `NSLocalNetworkUsageDescription`), and `otool -L` first-party `WebKit` & `Network` framework linkage | ✓ VERIFIED | Live `ssh macmini` run exited `0` on every step: `plutil -lint` OK, `83/83` tests passed across 17 suites in `0.014s`, `MacGameBar` built in `0.18s` (0 warnings), `dist/MacGameBar.app` valid on disk (`flags=0x10002(adhoc,runtime)`, `Mach-O thin (arm64)`, `app-sandbox=false` only, `LSUIElement=1`, `CFBundleIdentifier=com.macgamebar.MacGameBar`, `NSLocalNetworkUsageDescription` present, `WebKit.framework` & `Network.framework` linked). |
| 15 | **SC-1 (Physical macOS Xbox Cloud Gaming & Persistent Sign-In):** Launching Xbox Cloud Gaming (`xbox.com/play`) enters chromeless full-screen with persistent Microsoft sign-in across reboots and full controller + rumble passthrough | ⚠️ PRESENT_BEHAVIOR_UNVERIFIED | `XboxStreamMode.cloudGaming`, `WKWebViewSessionRunner`, `ChromiumAppModeSessionRunner`, `AgentCoordinator.launchXboxStream`, and `CompactOverlayView` verified in code & signed bundle; live Microsoft OAuth/MFA reboot persistence and real-time controller/rumble passthrough require physical Mac mini Xbox session (`04-UAT.md` Test #1 `[pending]`). |
| 16 | **SC-2 (Physical macOS Xbox Remote Play, Local Network Privacy & Console Wake):** Launching Xbox Remote Play (`xbox.com/remoteplay`) handles macOS 15+ Local Network Privacy prompts, presents controller-navigable wake/denial/unreachable diagnostics, wakes a local Xbox console in Sleep mode, and streams chromeless full screen | ⚠️ PRESENT_BEHAVIOR_UNVERIFIED | `NSLocalNetworkUsageDescription`, `RemotePlayDiagnosticsService`, `RemotePlayDiagnosticBannerView`, `AgentCoordinator`, and unit tests verified; live macOS Local Network TCC prompt and physical home Xbox console wake require hands-on Mac mini LAN testing (`04-UAT.md` Test #2 `[pending]`). |
| 17 | **SC-3 (Physical macOS Pluggable Streaming Runtime Switching):** Under `.auto`, MacGameBar launches via hardened Built-in WebKit when zero Chromium browsers are installed, upgrades to isolated Chromium/Edge `--app --start-fullscreen --user-data-dir` once installed, and detects optional Greenlight sidecar | ⚠️ PRESENT_BEHAVIOR_UNVERIFIED | `XboxBackendSelectionPolicy` (6/6 tests), `ChromiumBrowserDetector`, `ChromiumAppModeSessionRunner`, `WKWebViewSessionRunner`, `GreenlightSidecarRunner`, and `SettingsView` verified; live `macmini` currently has zero Chromium browsers and no `Greenlight.app` installed, so interactive runtime installation & switching require physical verification (`04-UAT.md` Test #3 `[pending]`). |
| 18 | **SC-4 (Physical macOS In-Stream Guide Arbitration & 4.5s Hint Badge):** Inside an active Xbox stream, short Guide (`<500ms`) opens the in-stream Xbox Dashboard while long Guide (`>=500ms`) or `View + Menu` summons MacGameBar, accompanied by the non-activating `4.5s` first-launch hint badge | ⚠️ PRESENT_BEHAVIOR_UNVERIFIED | `GuideArbitrationPolicy`, `AppStateMachine` (4/4 tests), `DiagnosticFeedbackService.presentHintBanner`, and `AgentCoordinator` arbitration wiring verified; real-time in-stream Xbox Dashboard pass-through vs. MacGameBar summon with a physical Xbox controller require hands-on Mac mini testing (`04-UAT.md` Test #4 `[pending]`). |

**Score:** 14/18 truths verified (4 present, behavior-unverified — all 4 are physical macOS Xbox Cloud Gaming / Remote Play / runtime switching / in-stream Guide arbitration interactive checks tracked honestly as `[pending]` in `04-UAT.md`; **0 code gaps**).

### Required Artifacts

All 19 Phase 4 created/modified implementation, plist, manifest, and test files exist on disk with pure LF line endings, contain substantive non-stub implementations, and are wired end-to-end (`gsd-tools query verify.artifacts` passed `19/19` entries across Plans `04-01` (`8/8`), `04-02` (`8/8`), and `04-03` (`3/3`), and `gsd-tools query verify.commits` confirmed all `6/6` task commits valid in git history):

| Artifact | Expected | Status | Details |
|----------|----------|--------|---------|
| `App/Info.plist` | Declares `NSLocalNetworkUsageDescription` for Xbox Remote Play console discovery | ✓ VERIFIED | 32 lines; passes `plutil -lint`; verified inside assembled `dist/MacGameBar.app/Contents/Info.plist`. |
| `Packages/MacGameBar/Package.swift` | Links Apple first-party `Network` and `WebKit` into `MacGameBarMacOS` with zero third-party deps | ✓ VERIFIED | 57 lines; `dependencies: []`; `otool -L` confirms both `Network.framework` and `WebKit.framework` linked cleanly. |
| `Packages/MacGameBar/Sources/MacGameBarCore/Models/XboxPlayModels.swift` | Pure-Swift `XboxStreamMode`, `XboxStreamingBackendKind`, `ChromiumBrowserBrand`, `InstalledChromiumBrowser`, `XboxRuntimeEnvironment`, `ResolvedXboxBackend`, `XboxBackendSelectionResult`, `XboxActiveStreamSession`, `RemotePlayDiagnosticState`, `XboxSessionRunnerError`, `XboxSessionRunning`, and strict HTTPS `XboxAllowedDomainPolicy` | ✓ VERIFIED | 434 lines; Foundation-only; consumed across Core, MacOS, and UI targets. |
| `Packages/MacGameBar/Sources/MacGameBarCore/Xbox/XboxBackendSelectionPolicy.swift` | Deterministic `.auto` Edge -> Chrome -> Brave -> Chromium -> Built-in WebKit policy and explicit override fallback handling | ✓ VERIFIED | 84 lines; Foundation-only; 6/6 tests pass in `XboxBackendSelectionTests`. |
| `Packages/MacGameBar/Sources/MacGameBarCore/Xbox/GuideArbitrationPolicy.swift` | Context-aware Guide button decision policy (`summonOverlay`, `dismissOverlay`, `passThroughToXboxStream`) | ✓ VERIFIED | 33 lines; Foundation-only; 4/4 tests pass in `GuideArbitrationTests`. |
| `Packages/MacGameBar/Sources/MacGameBarCore/Models/AgentDiagnostics.swift` | Extended `AgentSettings` with `xboxBackendKind` (`.auto`) and `showXboxGuideHint` (`true`) | ✓ VERIFIED | 129 lines; Foundation-only; 100% backward-compatible with Phase 1–3 callers. |
| `Packages/MacGameBar/Sources/MacGameBarCore/State/AppStateMachine.swift` | `handleTrigger(_:at:activeXboxStream:)` routed through `GuideArbitrationPolicy.decide` | ✓ VERIFIED | 360 lines; Foundation-only; verified by `GuideArbitrationTests` and Phase 2 suites. |
| `Packages/MacGameBar/Sources/MacGameBarMacOS/Xbox/ChromiumAppModeSessionRunner.swift` | `ChromiumBrowserDetector` + direct `Process` `--app --start-fullscreen --user-data-dir` runner with `0o700` isolated `XboxProfile` and PID lifecycle tracking | ✓ VERIFIED | 250 lines; zero `/bin/sh`, zero `SwiftUI`, zero `activateIgnoringOtherApps`; wired into `AgentCoordinator`. |
| `Packages/MacGameBar/Sources/MacGameBarMacOS/Xbox/WKWebViewSessionRunner.swift` | Hardened borderless key-capable `XboxStreamWindow`, persistent `WKWebsiteDataStore.default()`, autoplay media, desktop Safari UA, OAuth popup `configuration` reuse, forced `makeFirstResponder`, strict `XboxAllowedDomainPolicy` allowlist | ✓ VERIFIED | 320 lines; zero `toggleFullScreen`, zero `SwiftUI`; wired into `AgentCoordinator`. |
| `Packages/MacGameBar/Sources/MacGameBarMacOS/Xbox/GreenlightSidecarRunner.swift` | Optional `Greenlight.app` detector & `NSWorkspace` runner with `@MainActor` PID & termination observer | ✓ VERIFIED | 161 lines; zero `SwiftUI`, zero `activateIgnoringOtherApps`; wired into `AgentCoordinator`. |
| `Packages/MacGameBar/Sources/MacGameBarMacOS/Xbox/RemotePlayDiagnosticsService.swift` | Apple TN3179-compliant bounded `2.5s` `NWBrowser` LAN probe (`-65570`/`EPERM`/`EACCES`) + System Settings Local Network deep-link | ✓ VERIFIED | 182 lines; `NSLock`-guarded one-shot `ProbeCompletionBox` + `withTaskCancellationHandler`; wired into `AgentCoordinator`. |
| `Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/DiagnosticFeedbackService.swift` | Reusable `4.5s` top-center passive `.nonactivatingPanel` HUD hint banner (`presentHintBanner`) | ✓ VERIFIED | 209 lines; `ignoresMouseEvents = true`, `orderFrontRegardless()`; wired into `AgentCoordinator`. |
| `Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift` | End-to-end Xbox Cloud/Remote Play orchestration, runtime refresh, backend persistence, timestamp history, Guide arbitration, diagnostic actions, and first-launch Hint Badge delivery | ✓ VERIFIED | 1319 lines; wired into `MacGameBarAppShell`, `CompactOverlayView`, and `SettingsView`. |
| `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/RemotePlayDiagnosticBannerView.swift` | 10-foot controller-navigable Xbox Remote Play wake and Local Network Privacy diagnostic sheet + `focusGraph(for:)` | ✓ VERIFIED | 360 lines; zero `@FocusState`; rendered by `CompactOverlayView`. |
| `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/CompactOverlayView.swift` | Live Xbox Cloud Gaming & Xbox Remote Play launcher tiles, active Xbox stream status card, Xbox-aware launch progress banner, dynamic diagnostic `FocusGraph` switching | ✓ VERIFIED | 1097 lines; zero `@FocusState`, zero `"(Phase 4)"` placeholders; mounted via `NSHostingView(sizingOptions: [])`. |
| `Packages/MacGameBar/Sources/MacGameBarUI/SettingsView.swift` | **Xbox Play** section with Streaming Backend picker, Active Runtime badge, Detected Browsers + Greenlight readout with Refresh, Guide Hint toggle + Preview Hint Badge, Local Network check/Settings buttons | ✓ VERIFIED | 345 lines; zero `@FocusState`; mounted in `Settings` scene. |
| `Packages/MacGameBar/Tests/MacGameBarCoreTests/{XboxBackendSelection,GuideArbitration,XboxDomainPolicy}Tests.swift` | 14 new deterministic Swift Testing unit tests across 3 new suites | ✓ VERIFIED | 161 + 207 + 113 lines; all 14 new + 69 Phase 1–3 tests (`83/83` across 17 suites) pass live on `macmini`. |

### Key Link Verification

All 12 end-to-end Phase 4 Swift wiring links verified directly by source inspection and live Swift 6.1.2 compilation:

| From | To | Via | Status | Details |
|------|----|-----|--------|---------|
| `XboxBackendSelectionPolicy.swift` | `XboxPlayModels.swift` | Evaluates `XboxStreamingBackendKind` & `XboxRuntimeEnvironment` to produce `ResolvedXboxBackend` & `XboxBackendSelectionResult` | ✓ WIRED | Verified `XboxBackendSelectionPolicy.swift` lines 4–83. |
| `AppStateMachine.swift` | `GuideArbitrationPolicy.swift` | Routes `handleTrigger(_:at:activeXboxStream:)` through `GuideArbitrationPolicy.decide` | ✓ WIRED | Verified `AppStateMachine.swift` lines 60–84. |
| `AgentDiagnostics.swift` | `XboxPlayModels.swift` | Stores `XboxStreamingBackendKind` on `AgentSettings` | ✓ WIRED | Verified `AgentDiagnostics.swift` lines 46, 58. |
| `AgentCoordinator.swift` | `ChromiumAppModeSessionRunner.swift` | Detects `XboxRuntimeEnvironment` via `ChromiumBrowserDetector` and delegates `.chromiumAppMode` launches to `ChromiumAppModeSessionRunner` | ✓ WIRED | Verified `AgentCoordinator.swift` lines 38, 130, 134–136, 474, 545–550, 1086–1087. |
| `AgentCoordinator.swift` | `WKWebViewSessionRunner.swift` | Delegates `.wkWebView` and zero-Chromium `.auto` launches to `WKWebViewSessionRunner` | ✓ WIRED | Verified `AgentCoordinator.swift` lines 39, 131, 550, 1088–1089. |
| `AgentCoordinator.swift` | `GreenlightSidecarRunner.swift` | Delegates `.greenlightSidecar` launches to `GreenlightSidecarRunner` | ✓ WIRED | Verified `AgentCoordinator.swift` lines 40, 132, 550, 1090–1091. |
| `AgentCoordinator.swift` | `RemotePlayDiagnosticsService.swift` | Probes Local Network before `.remotePlay` launch and opens System Settings Local Network pane | ✓ WIRED | Verified `AgentCoordinator.swift` lines 41, 133, 509–534, 549, 555–578. |
| `AgentCoordinator.swift` | `DiagnosticFeedbackService.swift` | Displays `4.5s` non-activating first-launch Xbox Guide Hint Badge via `presentHintBanner` | ✓ WIRED | Verified `AgentCoordinator.swift` lines 33, 501–507, 607–611. |
| `AgentCoordinator.swift` | `GuideArbitrationPolicy.swift` & `AppStateMachine.swift` | Evaluates `GuideArbitrationPolicy.decide` and passes `activeXboxStream` into `appStateMachine.handleTrigger` | ✓ WIRED | Verified `AgentCoordinator.swift` lines 890–905. |
| `CompactOverlayView.swift` | `RemotePlayDiagnosticBannerView.swift` | Presents `RemotePlayDiagnosticBannerView` and swaps `FocusGraph` atomically when `isShowingRemotePlayDiagnosticBanner` is true | ✓ WIRED | Verified `CompactOverlayView.swift` lines 192–211, 236–247, 989–1005. |
| `CompactOverlayView.swift` | `AgentCoordinator.swift` | Observes `resolvedXboxBackend`, `activeXboxStream`, `remotePlayDiagnosticState`, `launchProgress`, and `focusedNodeID` | ✓ WIRED | Verified `CompactOverlayView.swift` lines 72–89, 250–307, 521–585, 895–912. |
| `SettingsView.swift` | `AgentCoordinator.swift` | Binds `xboxBackendKind` & `showXboxGuideHint`, displays `resolvedXboxBackend`/`xboxRuntimeEnvironment`, triggers `refreshXboxRuntimeEnvironment`, `previewXboxGuideHint`, `runRemotePlayDiagnostics`, `openLocalNetworkSettings` | ✓ WIRED | Verified `SettingsView.swift` lines 14–117, 211–270. |

### Data-Flow Trace (Level 4)

| Artifact | Data Variable | Source | Produces Real Data | Status |
|----------|---------------|--------|--------------------|--------|
| `CompactOverlayView.swift` & `SettingsView.swift` | `coordinator.xboxRuntimeEnvironment` & `coordinator.resolvedXboxBackend` | `ChromiumBrowserDetector.detectRuntimeEnvironment` (`/Applications` & `~/Applications` filesystem scan) -> `XboxBackendSelectionPolicy.resolve` -> `AgentCoordinator` | Yes (live filesystem detection of Edge/Chrome/Brave/Chromium & Greenlight.app; resolves cleanly to Built-in WebKit on zero-Chromium Mac mini) | ✓ FLOWING |
| `CompactOverlayView.swift` | `coordinator.activeXboxStream` | `XboxSessionRunning.launch(mode:onExit:)` (`ChromiumAppModeSessionRunner` / `WKWebViewSessionRunner` / `GreenlightSidecarRunner`) -> `AgentCoordinator.activeXboxStream` + `UserDefaults` timestamp history | Yes (real `Process`/PID or `WKWebViewSessionHost` session lifecycle with automatic exit clearing) | ✓ FLOWING |
| `CompactOverlayView.swift`, `RemotePlayDiagnosticBannerView.swift` & `SettingsView.swift` | `coordinator.remotePlayDiagnosticState` | `RemotePlayDiagnosticsService.probeLocalNetwork` (`NWBrowser` Apple TN3179 LAN probe) -> `AgentCoordinator.remotePlayDiagnosticState` | Yes (real `NWBrowser` state transitions classifying ready/waking/denied/unreachable) | ✓ FLOWING |
| `SettingsView.swift` & `DiagnosticFeedbackService.swift` | `coordinator.settings.xboxBackendKind` & `showXboxGuideHint` | `UserDefaults` persisted settings -> `AgentCoordinator` -> `DiagnosticFeedbackService.presentHintBanner` | Yes (persisted preferences driving backend selection and first-launch 4.5s hint badge) | ✓ FLOWING |

### Behavioral Spot-Checks (Live `ssh -o BatchMode=yes macmini`)

Executed live on `arm64`, `macOS 27.2.1` (`26B131`), `Apple Swift version 6.1.2`:

| Behavior | Command | Result | Status |
|----------|---------|--------|--------|
| Plist & Entitlements lint | `plutil -lint App/Info.plist App/MacGameBar.entitlements` | `App/Info.plist: OK`, `App/MacGameBar.entitlements: OK` (exit 0) | ✓ PASS |
| Full pure-Swift unit test suite (Phases 1–4) | `swift test --package-path Packages/MacGameBar` | `Test run with 83 tests passed after 0.014 seconds.` across all 17 suites (0 warnings, exit 0) | ✓ PASS |
| Executable product build | `swift build --package-path Packages/MacGameBar --product MacGameBar` | `Build of product 'MacGameBar' complete! (0.18s)` (0 warnings, exit 0) | ✓ PASS |
| `.app` bundle assembly & Hardened Runtime ad-hoc sign | `./scripts/dev-run.sh --build-only --adhoc` | Built & signed `dist/MacGameBar.app` (exit 0) | ✓ PASS |
| Code signature, Hardened Runtime & entitlement verification | `codesign --verify --verbose=2 dist/MacGameBar.app` + `codesign -dvv` + `codesign -d --entitlements - --xml` + `defaults read` | `valid on disk`, `satisfies its Designated Requirement`, `Mach-O thin (arm64)`, `flags=0x10002(adhoc,runtime)`, `Runtime Version=15.5.0`, `com.apple.security.app-sandbox = false` only, `LSUIElement=1`, `CFBundleIdentifier=com.macgamebar.MacGameBar`, `LSMinimumSystemVersion=15.0`, `NSLocalNetworkUsageDescription="MacGameBar uses the local network to discover and wake your home Xbox console for Xbox Remote Play streaming."` | ✓ PASS |
| Framework linkage check | `otool -L dist/MacGameBar.app/Contents/MacOS/MacGameBar` | Links first-party `AppKit`, `SwiftUI`, `CoreHaptics`, `GameController`, `IOKit`, `ImageIO`, `Network`, `ServiceManagement`, `WebKit` cleanly with zero third-party frameworks (exit 0) | ✓ PASS |
| Live `macmini` Chromium & Greenlight inspection | Check `/Applications` & `~/Applications` for Edge, Chrome, Brave, Chromium, Greenlight | 0 installed — confirms `.auto` immediately resolves to hardened Built-in WebKit (`WKWebViewSessionRunner`) out of the box (exit 0) | ✓ PASS |

### Security, Anti-Regression & Prohibition Audit

Static scan across all Swift sources (`Packages/MacGameBar/Sources`, `Packages/MacGameBar/Tests`, `App`):

| Invariant / Prohibition | Scan Result | Status |
|-------------------------|-------------|--------|
| Strict HTTPS `XboxAllowedDomainPolicy` on `WKWebViewSessionRunner` & `ChromiumAppModeSessionRunner` | Enforced in `WKWebViewSessionHost.decidePolicyFor` (`WKWebViewSessionRunner.swift:118`), `createWebViewWith` (`WKWebViewSessionRunner.swift:141`), `WKWebViewSessionRunner.launch` (`WKWebViewSessionRunner.swift:262`), and `ChromiumAppModeSessionRunner.launch` (`ChromiumAppModeSessionRunner.swift:124`); rejects HTTP, `file:`, `javascript:`, `data:`, userinfo, double dots, and lookalike suffixes (`XboxDomainPolicyTests` 4/4 pass) | ✓ VERIFIED |
| OAuth popup `WKWebViewConfiguration` reuse in `WKUIDelegate` | `WKWebViewSessionRunner.swift:147–150` reuses the exact `configuration` passed into `createWebViewWith` so Microsoft OAuth/MFA preserves `window.opener` | ✓ VERIFIED |
| Zero `NSWindow.toggleFullScreen` anywhere | 0 hits (borderless key/main-capable `XboxStreamWindow` sized to `screen.frame` used instead) | ✓ VERIFIED |
| Zero deprecated `activateIgnoringOtherApps` anywhere | 0 hits (`NSApp.activate()` and `NSRunningApplication.activate(options: [])` used exclusively) | ✓ VERIFIED |
| Zero `/bin/sh` (or `/bin/zsh`, `/bin/bash`) shell invocation in Chromium launch | 0 hits (`Foundation.Process` invoked directly with fixed executable path & argument array, `0o700` isolated `XboxProfile`) | ✓ VERIFIED |
| Zero `print()` statements in Swift sources | 0 hits (`os.Logger(subsystem: "com.macgamebar.MacGameBar", ...)` used exclusively) | ✓ VERIFIED |
| Zero SwiftUI `@FocusState` anywhere | 0 hits (100% driven by `FocusNavigationEngine` via `coordinator.focusedNodeID`) | ✓ VERIFIED |
| Foundation-only `MacGameBarCore` (zero AppKit/SwiftUI/WebKit/Network/GameController/IOKit/ImageIO/CoreHaptics/ServiceManagement/Darwin/OSLog) | 0 hits | ✓ VERIFIED |
| Zero `SwiftUI` imports in `MacGameBarMacOS` | 0 hits | ✓ VERIFIED |
| Zero unguarded macOS 26 SDK APIs (`NSGlassEffectView` / `.glassEffect`) | 0 hits; compiles cleanly on Swift 6.1.2 `MacOSX15.5.sdk` | ✓ VERIFIED |
| Zero Phase 2 `"(Phase 4)"` placeholder strings in UI | 0 hits | ✓ VERIFIED |
| Zero debt/stub markers (`TBD`, `FIXME`, `XXX`, `TODO`, `HACK`, `PLACEHOLDER`) & zero CRLF | 0 hits across all Swift sources; 0 raw CR bytes across all 19 Phase 4 files | ✓ VERIFIED |

*Note (ADR-550 D4):* All 9 `judgment`-tier prohibitions across Plans `04-01`..`04-03` passed automated static verification with 0 violations; human review remains recommended alongside the physical Mac mini Xbox Play UAT checklist.

### Requirements Coverage

| Requirement | Source Plan(s) | Description | Status | Evidence |
|-------------|----------------|-------------|--------|----------|
| `XBOX-01` | `04-01`, `04-02`, `04-03` | Launch Xbox Cloud Gaming (`xbox.com/play`) directly into a chromeless full-screen session with persistent Microsoft sign-in across reboots and full controller + rumble passthrough | ? NEEDS HUMAN *(code/test/build ✓)* | `XboxStreamMode.cloudGaming`, `XboxAllowedDomainPolicy`, `ChromiumAppModeSessionRunner` (`0o700` isolated profile), hardened `WKWebViewSessionRunner` (`WKWebsiteDataStore.default()`, autoplay, Safari UA, OAuth popup reuse, `makeFirstResponder`), `AgentCoordinator`, and `CompactOverlayView` verified; live OAuth reboot persistence & rumble UAT pending `04-UAT.md` #1. |
| `XBOX-02` | `04-01`, `04-02`, `04-03` | Launch Xbox Remote Play (`xbox.com/remoteplay`) into chromeless full-screen from a local Xbox console with controller-readable wake/connection status and actionable macOS Local Network Privacy diagnostics | ? NEEDS HUMAN *(code/test/build ✓)* | `App/Info.plist` `NSLocalNetworkUsageDescription`, `RemotePlayDiagnosticState`, TN3179 `RemotePlayDiagnosticsService` (`NWBrowser`), `RemotePlayDiagnosticBannerView`, `CompactOverlayView`, and `SettingsView` verified; live macOS Local Network prompt & Xbox Sleep wake UAT pending `04-UAT.md` #2. |
| `XBOX-03` | `04-01`, `04-02`, `04-03` | Pluggable `SessionRunner` interface defaulting to isolated Chromium/Edge `--app --start-fullscreen --user-data-dir` container, with hardened built-in `WKWebView` fallback and optional Greenlight sidecar detection | ? NEEDS HUMAN *(code/test/build ✓)* | `XboxSessionRunning`, `XboxBackendSelectionPolicy` (6/6 tests), `ChromiumBrowserDetector`, `ChromiumAppModeSessionRunner`, `WKWebViewSessionRunner`, `GreenlightSidecarRunner`, and `SettingsView` picker verified; interactive runtime switching UAT pending `04-UAT.md` #3. |
| `XBOX-04` | `04-01`, `04-02`, `04-03` | Context-aware Guide button arbitration inside active Xbox streams (short Guide opens in-stream Xbox Dashboard; long-press Guide or `View + Menu` summons MacGameBar, with a first-launch hint badge) | ? NEEDS HUMAN *(code/test/build ✓)* | `GuideArbitrationPolicy`, `AppStateMachine` (4/4 tests), `DiagnosticFeedbackService.presentHintBanner` (`4.5s` passive `.nonactivatingPanel`), `AgentCoordinator`, `CompactOverlayView`, and `SettingsView` controls verified; live in-stream Guide arbitration UAT pending `04-UAT.md` #4. |

Orphaned Phase 4 requirements in `.planning/REQUIREMENTS.md`: **None (0 orphaned).**

### Anti-Patterns Found

| File | Line | Pattern | Severity | Impact |
|------|------|---------|----------|--------|
| *(none)* | — | Zero `TBD`/`FIXME`/`XXX`/`TODO`/`HACK`/`PLACEHOLDER`, zero `print()`, zero `@FocusState`, zero `toggleFullScreen`, zero `/bin/sh`, zero empty stubs | — | None |

### Human Verification Required

All 4 items below are persisted verbatim as `[pending]` in `.planning/phases/04-xbox-play-cloud-gaming-remote-play-guide-arbitration/04-UAT.md` and require physical interaction on the Apple Silicon Mac mini (`macOS 27.2.1`) with an Xbox controller:

### 1. Xbox Cloud Gaming Chromeless Full-Screen Launch, Persistent Microsoft OAuth & Controller/Rumble Passthrough (`04-UAT.md` #1 — `XBOX-01`)

**Test:** On the Mac mini with an Xbox controller connected, summon MacGameBar, press `A` on **Xbox Cloud Gaming**, complete Microsoft OAuth/MFA sign-in, enter a cloud game verifying autoplay audio + controller + rumble passthrough, then quit MacGameBar and reboot macOS to confirm sign-in persists.
**Expected:** `https://www.xbox.com/play` opens chromeless full screen (via `WKWebViewSessionRunner` or `ChromiumAppModeSessionRunner`), OAuth/MFA popups complete without errors, controller + rumble + audio work immediately without clicking, and Microsoft auth persists across restarts and reboot.
**Why human:** Requires live Microsoft OAuth/MFA sign-in, physical Xbox controller + rumble hardware, and macOS reboot persistence verification.

### 2. Xbox Remote Play Local Network Privacy Prompt, Sleep-Wake Diagnostics & Chromeless Console Stream (`04-UAT.md` #2 — `XBOX-02`)

**Test:** Press `A` on **Xbox Remote Play** (and `X` for `Check Network`) on the Mac mini. Verify macOS Local Network Privacy prompt wording (`NSLocalNetworkUsageDescription`), test denial/unreachable controller-navigable remediation in `RemotePlayDiagnosticBannerView`, then permit Local Network and wake a home Xbox console in Sleep power mode.
**Expected:** Denied/unreachable states display controller-navigable `Open Local Network Settings`, `Retry`, `Launch Anyway`, and `Dismiss` actions; allowed LAN wakes the Xbox console (`15–30s`) and streams `https://www.xbox.com/remoteplay` chromeless full screen.
**Why human:** Requires live macOS 15+ Local Network TCC prompt interaction and a physical Xbox console on LAN.

### 3. Pluggable Streaming Runtime Selection (`Auto` -> Built-in WebKit, Chromium App Mode & Optional Greenlight Sidecar) (`04-UAT.md` #3 — `XBOX-03`)

**Test:** Inspect **Settings → Xbox Play** on the zero-Chromium Mac mini (`Auto` -> `Built-in WebKit`), then install Microsoft Edge or Google Chrome (and optionally `/Applications/Greenlight.app`), click `Refresh`, verify `Auto` upgrades to `<Browser> (App Mode)` with isolated `0o700` `XboxProfile`, and test explicit backend switching.
**Expected:** Built-in WebKit works immediately with zero browsers installed; installing Edge/Chrome upgrades `Auto` seamlessly; `Greenlight.app` is detected when present and all overrides persist cleanly.
**Why human:** Live Mac mini currently has zero Chromium browsers and no `Greenlight.app` installed; requires interactive runtime installation and visual verification.

### 4. In-Stream Context-Aware Guide Button Arbitration & 4.5s First-Launch Hint Badge (`04-UAT.md` #4 — `XBOX-04`)

**Test:** Enter a live Xbox Cloud Gaming or Remote Play stream, confirm the `4.5s` passive top-center Guide Hint Badge appears without stealing focus, press short Guide (`<500ms`), then hold Guide (`>=500ms`) and press `View + Menu`, and dismiss with Guide or `B`.
**Expected:** Short Guide opens the in-stream Xbox Dashboard without summoning MacGameBar; Hold Guide and `View + Menu` summon MacGameBar over the active stream (displaying `Live` Active Session status); pressing Guide or `B` dismisses cleanly back to the stream.
**Why human:** Requires physical Xbox controller hardware and active live Xbox stream focus observation.

### Gaps Summary

**0 code, build, test, wiring, or security gaps found.** Every Phase 4 artifact (`19/19`), key link (`12/12`), Swift 6.1.2 build, `83/83` Swift Testing unit test across all 17 suites, `plutil -lint`, Hardened Runtime `codesign --verify --verbose=2` check, `NSLocalNetworkUsageDescription` plist key, `WebKit` & `Network` framework linkage, and security/anti-regression invariant passed live verification on Apple Silicon `macmini`. Overall status is set strictly to `human_needed` solely because the 4 physical interactive Xbox Cloud Gaming / Remote Play / runtime switching / in-stream Guide arbitration checks require hands-on Apple Silicon hardware execution and remain transparently tracked as `[pending]` in `04-UAT.md`.

---

_Verified: 2026-12-03T12:08:20Z_
_Verifier: the agent (gsd-verifier)_
