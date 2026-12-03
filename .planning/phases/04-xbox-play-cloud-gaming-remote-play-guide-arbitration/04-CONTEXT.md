# Phase 4: Xbox Play — Cloud Gaming, Remote Play & Guide Arbitration - Context

**Gathered:** 2026-12-03
**Status:** Ready for planning (autonomous smart-discuss)

<domain>
## Phase Boundary

Deliver first-class Xbox Cloud Gaming (`https://www.xbox.com/play`) and Xbox Remote Play (`https://www.xbox.com/remoteplay`) launching in chromeless full-screen controller-ready sessions behind a pluggable `XboxStreamingBackend` / `SessionRunner` protocol, defaulting to isolated Chromium/Edge `--app --start-fullscreen --user-data-dir` containers with a hardened built-in `WKWebView` zero-dependency fallback and optional Greenlight `.app` sidecar detection, complete with macOS 15+ Local Network Privacy & Xbox Sleep-wake diagnostics, persistent Microsoft auth, and Context-Aware Guide Button Arbitration (short Guide press inside active Xbox stream passes through to Xbox Dashboard; long-press Guide or `View + Menu` summons MacGameBar with a first-launch hint badge) (`XBOX-01`, `XBOX-02`, `XBOX-03`, `XBOX-04`).

Out of scope for Phase 4: Unified cross-ecosystem "Continue Playing" row, Expandable 10-foot Full-Screen Library Hub, 3-tier Steam game process attribution & Force Quit escalation (Phase 5), and First-Run Onboarding Wizard / Sparkle / DMG release packaging (Phase 6).

</domain>

<decisions>
## Implementation Decisions

### Pluggable Streaming Runtime & Backend Selection (`XBOX-01`, `XBOX-02`, `XBOX-03`)
- **D-01:** Define pure-Swift `XboxPlayModels` and `XboxSessionRunning` / `XboxStreamingBackendKind` (`.auto`, `.chromiumAppMode`, `.wkWebView`, `.greenlightSidecar`) in `MacGameBarCore` alongside `XboxStreamMode` (`.cloudGaming` -> `https://www.xbox.com/play`, `.remotePlay` -> `https://www.xbox.com/remoteplay`) and `XboxBackendSelectionPolicy` (when `.auto`: prefer installed Edge -> Chrome -> Brave -> Chromium for `ChromiumAppModeSessionRunner`, automatically falling back to hardened built-in `WKWebViewSessionRunner` when no Chromium browser is installed — matching the live Mac mini state where no Chromium browser is installed yet).
- **D-02:** Implement `ChromiumAppModeSessionRunner` in `MacGameBarMacOS` with `ChromiumBrowserDetector` (checks `/Applications/Microsoft Edge.app`, `/Applications/Google Chrome.app`, `/Applications/Brave Browser.app`, `/Applications/Chromium.app` + user `~/Applications/`), launching with `--app=<https_url> --start-fullscreen --user-data-dir=~/Library/Application Support/MacGameBar/XboxProfile --no-first-run --no-default-browser-check --autoplay-policy=no-user-gesture-required`, tracking the exact `Process` / PID handle for focus/termination and persisting Microsoft sign-in across reboots.
- **D-03:** Implement hardened built-in `WKWebViewSessionRunner` in `MacGameBarMacOS` (linking `WebKit`) hosting a borderless screen-filling full-screen window (`screen.frame`, never `toggleFullScreen`) with `WKWebsiteDataStore.default()` (persistent Microsoft cookies/auth), `configuration.mediaTypesRequiringUserActionForPlayback = []` (autoplay audio without click), desktop Safari User-Agent, `preferences.isElementFullscreenEnabled = true`, `WKUIDelegate.webView(_:createWebViewWith:for:windowFeatures:)` reusing the passed `configuration` in-window/popup sheet so Microsoft OAuth/MFA sign-in popups never fail silently, forced `window.makeFirstResponder(webView)`, and strict HTTPS allowlist for `xbox.com`, `microsoft.com`, `live.com`, `microsoftonline.com`, `msauth.net`, `msftauth.net`.
- **D-04:** Implement optional `GreenlightSidecarRunner` in `MacGameBarMacOS` detecting `/Applications/Greenlight.app` or `~/Applications/Greenlight.app` via `NSWorkspace`, selectable in Settings when present.

### Local Network Privacy & Xbox Remote Play Diagnostics (`XBOX-02`)
- **D-05:** Add `NSLocalNetworkUsageDescription` to `App/Info.plist` explaining clearly that MacGameBar uses the local network for Xbox Remote Play console discovery and streaming, and implement `RemotePlayDiagnosticsService` in `MacGameBarMacOS` using `Network` (`NWBrowser` / UDP reachability probe for local network denial / timeout classification per Apple TN3179 — never claiming a synchronous permission query API exists) producing controller-readable states (`Ready`, `Waking Xbox console (15–30s)…`, `Local Network permission denied — open System Settings → Privacy & Security → Local Network`, `Console unreachable — check Xbox Sleep power mode & UDP 9002`).

### Context-Aware Guide Button Arbitration & First-Launch Hint (`XBOX-04`)
- **D-06:** Implement pure-Swift `GuideArbitrationPolicy` inside `MacGameBarCore` (`TriggerEngine` / `AppStateMachine` integration):
  - When `activeXboxStream` is `nil` (outside Xbox streams): both `guideShortPress` (`<500ms`) and `guideLongPress` (`>=500ms`) plus `fallbackChord` (`View + Menu`) toggle MacGameBar overlay.
  - When `activeXboxStream` is active AND overlay is `.hidden`: **`guideShortPress` (`<500ms`) is passed through** (returns `.passThroughToXboxStream` — does NOT summon MacGameBar, so the user opens the in-stream Xbox Dashboard naturally!), while **`guideLongPress` (`>=500ms`)** and **`fallbackChord` (`View + Menu` 250ms)** summon MacGameBar!
  - When overlay is already visible over an Xbox stream: `guideShortPress`, `guideLongPress`, `fallbackChord`, and `B` at root dismiss MacGameBar back to the stream cleanly.
- **D-07:** Show a brief, non-activating, auto-dismissing (`4.5s`) **first-launch Xbox Stream Hint Badge** (`"Short Guide: Xbox Dashboard  •  Hold Guide or View + Menu: MacGameBar"`) via a passive `.nonactivatingPanel` HUD toast when entering an Xbox Cloud or Remote Play session, with a Settings toggle to re-show or disable.

### Overlay & Settings UI Wiring (`XBOX-01`..`XBOX-04`)
- **D-08:** Wire real **Xbox Cloud Gaming** and **Xbox Remote Play** tiles in `CompactOverlayView` (replacing the Phase 2 placeholders), surface live Remote Play wake/LAN diagnostic status inline in a controller-navigable status banner/modal (with Retry / Open Local Network Settings / Dismiss), record Xbox launch history timestamps alongside Steam (ready for Phase 5's unified Continue Playing row), and add **Xbox Play Backend** selector (`Auto`, `Chromium App Mode`, `Built-in WebKit`, `Greenlight`) + detected browser badge in `SettingsView`.

</decisions>

<canonical_refs>
## Canonical References

- `.planning/PROJECT.md` — Both Xbox Cloud Gaming & Xbox Remote Play in v1, English-only UI.
- `.planning/REQUIREMENTS.md` — Phase 4 requirements (`XBOX-01`, `XBOX-02`, `XBOX-03`, `XBOX-04`).
- `.planning/ROADMAP.md` — Phase 4 goal, `Mode: mvp`, and 4 observable success criteria.
- `.planning/research/SUMMARY.md` — Reconciled Tension #2 (`ChromiumAppModeSessionRunner` primary + hardened `WKWebViewSessionRunner` fallback + optional `Greenlight` behind `SessionRunner`).
- `.planning/research/PITFALLS.md` — Pitfall 5 (`WKWebView` autoplay/OAuth/Gamepad traps) & Pitfall 6 (Apple TN3179 Local Network Privacy, Xbox Sleep wake diagnostics).
- `GEMINI.md` — Swift 6.1.2 / `MacOSX15.5.sdk` compatibility, zero deprecated APIs, zero `print()`, Swift Testing, LF line endings.

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets (Verified from Phases 1–3)
- `Packages/MacGameBar/Sources/MacGameBarCore/Engine/TriggerEngine.swift` — Already emits distinct `.guideShortPress` (`<500ms`), `.guideLongPress` (`>=500ms`), and `.fallbackChord` (`250ms`), built specifically for Phase 4 arbitration!
- `Packages/MacGameBar/Sources/MacGameBarCore/Models/GameCatalogModels.swift` — Already has `GameEcosystem` (`.steam`, `.xboxCloud`, `.xboxRemotePlay`) and `LaunchProgressState`.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Overlay/OverlayPanelController.swift` — Already has `hide(restorePreviousApp:)` for clean focus handoff to launched apps/streams.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/DiagnosticFeedbackService.swift` — Existing passive `.nonactivatingPanel` HUD toast pattern reusable for the first-launch Xbox Guide arbitration hint badge.
- `App/Info.plist` — Ready for `NSLocalNetworkUsageDescription` addition.

</code_context>

<specifics>
## Specific Ideas

- Keep all Phase 4 code 100% compatible with **Apple Swift 6.1.2 CLT + `MacOSX15.5.sdk`** on `ssh macmini` (link `WebKit` and `Network` frameworks cleanly in `Package.swift` and `project.yml`).
- Because the live Mac mini currently has zero Chromium browsers installed, `.auto` selection seamlessly launching the hardened `WKWebViewSessionRunner` fallback guarantees Xbox Cloud & Remote Play work immediately on first test, while installing Edge/Chrome immediately upgrades to `ChromiumAppModeSessionRunner`.

</specifics>

<deferred>
## Deferred Ideas

- Unified cross-ecosystem "Continue Playing" row merging Xbox + Steam recents and full Active Sessions switcher / Force Quit escalation — Phase 5 (`UI-02`, `SESS-01`..`SESS-04`).
- Optional Better xCloud userscript / quality bitrate presets — deferred to v1.x (`POL-05`).

</deferred>

---

*Phase: 04-xbox-play-cloud-gaming-remote-play-guide-arbitration*
*Context gathered: 2026-12-03*
