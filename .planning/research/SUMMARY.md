# Project Research Summary

**Project:** MacGameBar
**Domain:** Native macOS controller-driven Game Bar overlay, Xbox Cloud/Remote Play host, and Steam couch-gaming launcher (Apple Silicon, macOS 15–27+)
**Researched:** 2026-12-03
**Confidence:** MEDIUM-HIGH (Core Apple AppKit/GameController/ServiceManagement, Steam VDF, and Xbox web endpoints corroborated via primary vendor docs; macOS 27 Golden Gate on-device HID, Game Mode z-order, and cooperative activation behaviors remain LOW until validated on the target Apple Silicon Mac mini)

## Executive Summary

MacGameBar is a 100% controller-driven, zero-keyboard/zero-mouse couch-gaming shell for macOS that combines a translucent mid-game floating Game Bar (Windows Game Bar Compact Mode / SteamOS QAM) with an expandable 10-foot full-screen library hub (Playnite / Steam Big Picture). Research across stack, UX, architecture, and macOS system pitfalls points decisively to a single architectural foundation: a **100% native Swift 6 + SwiftUI + AppKit (`NSPanel`) background menu-bar agent (`LSUIElement = true`)**, strictly split into a hardware-free, CI-testable pure-Swift domain package (`MacGameBarCore`) and a thin macOS OS-adapter layer (`MacGameBarMacOS`), generated via **XcodeGen (`project.yml`)** so the repository can be authored cleanly from Windows and built/tested on Apple Silicon GitHub Actions runners (`macos-26` / `xcode-27`). Heavy cross-platform runtimes (Electron, embedded CEF) and App Sandbox are explicitly ruled out due to idle memory bloat (150–300 MB), full-screen Space failures, and hard incompatibilities with global HID monitoring, Steam filesystem discovery, and cross-app session control.

Two high-stakes architectural tensions emerged across the research files and are reconciled here into opinionated v1 decisions:
1. **Overlay Activation vs. Ghost Inputs:** Using `.nonactivatingPanel` for an interactive overlay causes every D-pad/A press to leak directly into the game underneath, while exclusive `IOHIDDeviceOpen(..., kIOHIDOptionsTypeSeizeDevice)` races with Apple's `gamecontrollerd` and wedges controllers. **v1 Decision:** Adopt the **Raycast/Spotlight Auxiliary Activation Pattern** (`LSUIElement = true`, zero open desktop windows, borderless `NSPanel` with `.canJoinAllSpaces` + `.fullScreenAuxiliary` without `.nonactivatingPanel`, activating MacGameBar on summon and restoring `previousFrontmostApp` on dismiss) to suppress ghost inputs in standard `GCController` games and browser streams without Space-switching; reserve `.nonactivatingPanel` strictly for passive HUD toasts.
2. **Xbox Play Runtime (`Chromium --app` vs. `WKWebView`):** Both Cloud Gaming (`xbox.com/play`) and Remote Play (`xbox.com/remoteplay`) are now official Microsoft web endpoints, eliminating the need to bet v1 on brittle reverse-engineered XAL/XSTS private APIs. However, `WKWebView` on macOS suffers from `navigator.getGamepads()` focus fragility, Baseline-only H.264 WebRTC codecs (inferior to Chromium's Mainline profile), autoplay audio locks, and Microsoft MFA popup traps. **v1 Decision:** Isolate Xbox streaming behind a pluggable **`SessionRunner` / `StreamingBackend` protocol**, defaulting v1 to an **isolated Chromium/Edge `--app --start-fullscreen --user-data-dir` runner** for reliable 1080p WebRTC, VideoToolbox decode, rumble, and Better xCloud parity, while keeping a hardened **`WKWebView` fallback backend** (and optional Greenlight `.app` sidecar) swappable behind the same interface.

The primary project risks are macOS-specific platform interactions rather than feature complexity: Xbox Guide button hijacking by macOS Games/Launchpad and Steam Input, BLE 5.x (`0x0C`/`0x0223` Consumer Control) vs. USB-C HID divergence, full-screen Metal Space-yanking or z-order clipping on macOS 27 Golden Gate, Steam multi-process PID drift (`reaper` / Rosetta 2 / CrossOver), and silent TCC permission invalidation when rebuilding with ad-hoc code signing. Mitigating these requires shipping a mandatory fallback chord (`View + Menu`) alongside dual-layer `GCController` + passive `IOHIDManager` input, front-loading a guided permissions/conflict Onboarding Wizard, using a persistent local Keychain signing identity during macOS development, and running explicit on-device hardware verification spikes in Phases 1–2 on the target Apple Silicon Mac mini (macOS 27) before building downstream feature surfaces.

---

## Key Findings

### Recommended Stack

MacGameBar should be built as a lightweight (<15 MB bundle, ~15–25 MB idle RAM) non-sandboxed, Hardened Runtime native macOS app targeting Apple Silicon (`arm64`) with a deployment floor of **macOS 15.0 Sequoia** and compiled on **Xcode 26/27 SDK** to adopt macOS 26–27 Liquid Glass cleanly. Full details in [STACK.md](STACK.md).

**Core technologies:**
- **Swift 6.0–6.4 + SwiftPM (`MacGameBarCore`) + XcodeGen `2.49.x`:** Strict concurrency (`@MainActor`, `Sendable`) protects HID-to-UI boundaries; keeping `.xcodeproj` generated from `project.yml` enables seamless Windows authoring and headless `swift test` (via **Swift Testing**) in GitHub Actions (`macos-26` / `xcode-27`).
- **AppKit (`NSPanel`, `NSWorkspace`, `NSRunningApplication`, `AXUIElement`) + SwiftUI (`@Observable`, `MenuBarExtra`):** Native overlay windowing over full-screen Spaces with `#available(macOS 26, *)` `NSGlassEffectView` / `.glassEffect()` and macOS 15 `NSVisualEffectView` fallback; SwiftUI views are driven by a custom deterministic focus engine rather than macOS `@FocusState`.
- **Dual-Layer `GameController` (`GCController`) + `IOKit.hid` (`IOHIDManager`):** `GCController` (`shouldMonitorBackgroundEvents = true` + dedicated serial `handlerQueue`) provides normalized cross-transport Xbox input and battery telemetry without TCC gates; passive `IOHIDManager` (`kIOHIDOptionsTypeNone`) catches raw Consumer Page `0x0C` / Usage `0x0223` (`AC Home`) Guide presses globally once Input Monitoring is granted.
- **Official Xbox Web Endpoints (`xbox.com/play`, `xbox.com/remoteplay`) via Pluggable `SessionRunner`:** Primary isolated Chromium/Edge `--app` container with dedicated `--user-data-dir` (zero bundle bloat, full WebRTC/Gamepad/rumble parity, Better xCloud compatible), plus hardened `WKWebView` fallback and optional Greenlight sidecar.
- **Zero-Dependency Pure-Swift Steam VDF/ACF Parser + `SMAppService.mainApp` + Sparkle `2.10.1`:** ~150 LOC recursive-descent parser for `libraryfolders.vdf`, `appmanifest_*.acf`, and `localconfig.vdf`; native login-item registration; Developer ID notarized DMG (`create-dmg` + `notarytool`) + Sparkle EdDSA auto-updates + Homebrew Cask distribution.

### Expected Features

Every v1 feature must uphold the core invariant: after a one-time desk-side setup wizard, the user never touches a keyboard or mouse from the couch. Full matrix in [FEATURES.md](FEATURES.md).

**Must have (table stakes — v1):**
- **Background menu-bar agent (`LSUIElement`) + opt-in Login Auto-Start (`SMAppService.mainApp`)** — controller works immediately after Mac mini boot/wake.
- **One-time Onboarding & Permissions Wizard** — deep-links with live polling for Input Monitoring & Accessibility, `/Applications` install check, and explicit checklist to disable macOS Game Controllers Home shortcut and Steam Guide Button Chord conflicts.
- **Reliable Summon Trigger + Sleep/Wake Reconnect Resilience** — Xbox Guide button (short/long press) + configurable fallback chord (`View + Menu`), plus automatic HID/`GCController` re-attachment after Mac wake or controller idle sleep.
- **Floating Translucent Game Bar Overlay + Expandable Full-Screen Hub (`Y` toggle)** — sits above native Full-Screen Spaces and borderless games; shares one 100% gamepad spatial navigation engine (15–25% radial deadzone, cardinal lock, delta-time key repeat, modal focus trapping, 10-foot typography, persistent Xbox button glyph bar).
- **Xbox Cloud Gaming & Xbox Remote Play** — persistent Microsoft auth, borderless fullscreen without browser chrome, console wake/status diagnostics, full gamepad + rumble passthrough, and **Context-Aware Guide Arbitration** (short Guide press inside stream passes through to Xbox Dashboard; long-press Guide or `View + Menu` summons MacGameBar).
- **Steam Big Picture + Local Steam Library Grid** — one-press `steam://open/bigpicture` activation (handling cold-start delays) plus parsed multi-volume installed/recent Steam games (`libraryfolders.vdf`, `StateFlags & 4`, `LastPlayed`, `librarycache` artwork) launching via `steam://rungameid/<AppID>`.
- **Controller-Driven Session Switcher & Safe Quit Escalation** — Active Sessions strip to focus/switch running apps, graceful `terminate()` with 5s timeout, and focus-trapped controller-confirmed **Force Quit** fallback defaulting to Cancel.

**Should have (competitive differentiators — v1 / v1.x):**
- **Unified Cross-Ecosystem "Continue Playing" Row (v1)** — merges recent Steam games and Xbox Cloud/Remote Play sessions into a single default-focus strip.
- **Header Controller Battery & Clock Telemetry + Subtle UI Audio/Haptic Feedback (v1)** — `GCController.battery` pill with <15% low-battery toast and console-grade tick cues.
- **Quick Master Volume & Mute Control, Pinned Favorites, Multi-Controller Glyph Packs (DualSense/Switch), Put Mac to Sleep, Emergency Pointer Chord (v1.x)** — high-value couch polish right after v1 core validation.

**Defer (v2+ / Anti-Features):**
- FPS/GPU/CPU performance HUD (SIP/Metal injection fragility; irrelevant to Xbox streaming).
- Gameplay DVR / Screen Recording (triggers recurring macOS 15+ Screen Recording TCC nags; duplicates macOS Share button).
- Xbox Live social / party chat overlay (brittle private APIs; already accessible via in-stream Xbox Guide).
- Per-app audio mixer (CoreAudio Process Tap / virtual driver complexity).
- Multi-launcher kitchen sink (Heroic, Whisky, CrossOver, App Store, emulators) and custom theme engine — architect cleanly behind `GameProvider` in v1, add providers in v2+.
- Virtual mouse cursor as primary navigation — explicitly forbidden in v1 to enforce true 10-foot spatial UX.

### Architecture Approach

A strict 3-layer modular design isolates pure domain logic from macOS windowing/HID/process APIs so all core state machines, input normalizers, focus grids, and VDF parsers run deterministically under `swift test` in CI without physical controllers or Steam installed. Full diagrams and contracts in [ARCHITECTURE.md](ARCHITECTURE.md).

**Major components:**
1. **`MacGameBarCore` (Pure Swift, Zero AppKit/IOKit):** `GamepadInputPipeline` (normalizer, deadzones, drain guard, `TriggerDetector`), `FocusNavigationEngine` (2D spatial + zone solver), `AppStateMachine` (orthogonal `OverlayPresentation` × `ActiveSession` state), `GameLibraryCatalog`, `VDFParser` / `SteamManifestParser` / `SteamArtworkLocator`, and `SessionOrchestrator` coordinating protocol-backed `GameProvider` & `SessionRunner` implementations.
2. **`MacGameBarMacOS` (Thin OS Adapters):** `AgentLifecycleController` (`LSUIElement`, `SMAppService`), `PermissionsService` (Input Monitoring + Accessibility), `DualGamepadAdapter` (`GCControllerSource` + passive `IOHIDPassiveSource` with 50ms deduplication), `OverlayPanelController` / `GameOverlayPanel`, `SteamGameProvider` (`FSEvents` watcher) + `SteamSessionRunner` (3-tier process attribution), and `XboxPlayProvider` + `ChromiumAppModeSessionRunner` / `WKWebViewSessionRunner`.
3. **`MacGameBarUI` (Dumb Focus-Driven SwiftUI Views):** `CompactGameBarView`, `FullScreenHubView` (`LazyVGrid` + `CGImageSource` thumbnail downsampling + bounded `NSCache`), `ActiveSessionBannerView`, `OnboardingWizardView`, and `SettingsView` rendered inside `NSPanel` via `NSHostingView` (`sizingOptions = []`).

### Key Architectural Tensions Reconciled (v1 Decisions)

Research surfaced three concrete tensions between individual domain reports; the roadmap adopts these explicit resolutions:

1. **Activating vs. `.nonactivatingPanel` `NSPanel` (`STACK.md` / `PITFALLS.md` §4 vs. `ARCHITECTURE.md` Pattern 1 / `PITFALLS.md` §3):**
   - **Tension:** `.nonactivatingPanel` floats over full-screen Spaces without Space-switching, but leaves the underlying game frontmost so D-pad/A inputs leak into the game ("ghost inputs"). Conversely, naive `NSApp.activate` on a regular app or an agent with open desktop windows yanks the user back to Desktop Space 1.
   - **v1 Decision:** Use an **activating auxiliary `NSPanel`** (`styleMask: [.borderless, .fullSizeContentView]`, `canBecomeKey = true`, `canBecomeMain = false`, `collectionBehavior: [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]`, `level = .statusBar` escalatable to `.screenSaver`) inside a strict `LSUIElement = true` (`.accessory`) agent that enforces **zero regular desktop windows open** while hidden. On summon, capture `previousFrontmostApp`, engage a ~120ms input drain guard, and activate MacGameBar using modern `NSApp.activate()` (avoiding deprecated `activateIgnoringOtherApps`, with behavior hardware-verified on macOS 27). On dismiss, fully `orderOut(nil)` (preserving Metal Direct-to-Display scanout) and re-activate `previousFrontmostApp`. Use `.nonactivatingPanel` **exclusively** for passive, non-interactive HUD toasts. Expand to Full-Screen Hub by animating the same auxiliary `NSPanel` to `activeScreen.frame` — **never** call `toggleFullScreen(_:)`.
2. **Chromium `--app` Mode vs. `WKWebView` for `xbox.com/play` & `xbox.com/remoteplay` (`STACK.md` vs. `ARCHITECTURE.md` Pattern 3 & `PITFALLS.md` §5):**
   - **Tension:** `STACK.md` proposed `WKWebView` as v1 default for zero external dependencies and tight in-process control, while `ARCHITECTURE.md` and `PITFALLS.md` warned that macOS `WKWebView` breaks `navigator.getGamepads()` reliability, lacks Chromium's H.264 Mainline WebRTC profile, mutes audio until mouse-click, and breaks Microsoft MFA popups.
   - **v1 Decision:** Build behind a single **`SessionRunner` / `StreamingBackend` protocol** with **`ChromiumAppModeSessionRunner` as the v1 primary default** (auto-detecting Edge → Chrome → Brave → Chromium, launching `--app=<url> --start-fullscreen --user-data-dir=<MacGameBarProfile> --no-first-run`) to guarantee 1080p WebRTC quality, VideoToolbox decode, native Gamepad/rumble, persistent isolated OAuth, exact PID tracking, and Better xCloud support without bundling a 250 MB browser. Ship a **hardened `WKWebViewSessionRunner` as the built-in zero-dependency fallback** (with `WKWebsiteDataStore.default()`, `mediaTypesRequiringUserActionForPlayback = []`, `createWebViewWith` reusing `configuration`, forced `firstResponder`, and `GCController`-to-JS bridge option) if no Chromium browser is installed, plus optional detection of installed `Greenlight.app`.
3. **Local Dev Code Signing vs. PR CI Unsigned Builds (`STACK.md` vs. `PITFALLS.md` §8):**
   - **Tension:** Unsigned / ad-hoc builds (`CODE_SIGN_IDENTITY="-"`) are convenient for PR CI, but macOS TCC binds ad-hoc grants to the binary's CDHash — silently invalidating Input Monitoring and Accessibility on every local rebuild while System Settings still shows them enabled.
   - **v1 Decision:** Keep PR CI unsigned/ad-hoc (`CODE_SIGN_IDENTITY="-"`), require a one-time **persistent local self-signed Keychain cert (`MacGameBarDev`)** scripted for local Mac mini development, and use **Developer ID Application + `notarytool` + Sparkle EdDSA** for public GitHub Releases / Homebrew Cask.

### Critical Pitfalls

Top 5 failure modes to prevent structurally (full catalog of 8 pitfalls + recovery strategies in [PITFALLS.md](PITFALLS.md)):

1. **Xbox Guide Button Hijacking (macOS & Steam) + BLE 5.x / USB HID Divergence** — Set `GCController.shouldMonitorBackgroundEvents = true` with a dedicated serial `handlerQueue`, match Consumer Page `0x0C` / `0x0223` (`AC Home`) + Xbox Vendor ID `0x045E` in passive `IOHIDManager` (never only Generic Desktop Gamepad), deduplicate events within 50ms, ship `View + Menu` fallback chord from Day 1, and guide users to disable OS/Steam Guide hijacks in onboarding.
2. **Ghost Input Leakage & Full-Screen Space-Yanking / Metal Scanout Degradation** — Enforce `LSUIElement = true` before window creation, zero open regular desktop windows, activating auxiliary `NSPanel` with input drain guards on open/close, screen-frame animation instead of `toggleFullScreen(_:)`, and strict `orderOut(nil)` (never `alphaValue = 0`) when hidden so Direct-to-Display Metal frame pacing is untouched.
3. **Xbox Streaming Browser Traps & macOS 15+ Local Network Privacy** — Default to isolated Chromium `--app` mode for `xbox.com/play` and `xbox.com/remoteplay` (avoiding `WKWebView` Gamepad/WebRTC/OAuth traps and reverse-engineered XAL/XSTS token churn); declare `NSLocalNetworkUsageDescription` and treat LAN discovery timeouts / `kDNSServiceErr_PolicyDenied` as actionable controller UI states (per Apple TN3179, no synchronous Local Network query API exists), distinguishing 15–30s Xbox Sleep wake from network failure.
4. **Steam Cold-Start Traps, Multi-Volume Libraries & Multi-Process PID Drift** — Parse `libraryfolders.vdf` across external Thunderbolt/USB SSDs, filter `StateFlags & 4 != 0` and non-game redistributables, inspect Steam's new per-AppID hashed `librarycache/<AppID>/` subfolders before legacy flat filenames, and use 3-tier process attribution (`installdir` bundle path + `reaper SteamLaunch AppId=<id>` / `libproc` → activation delta → `CGWindowListCopyWindowInfo`) so Quit terminates the actual native/Rosetta 2/Wine game without killing `steam_osx` and breaking Steam Cloud sync.
5. **TCC CDHash Invalidation, App Sandbox Incompatibility & Sequoia Gatekeeper Lockdown** — Disable App Sandbox (`app-sandbox = false`), enable Hardened Runtime, script a persistent local dev signing identity (plus `tccutil` reset helper), verify `/Applications` install path before `SMAppService.mainApp.register()`, and notarize public releases via `notarytool` (macOS 15+ removed right-click -> Open).

---

## Implications for Roadmap

Based on dependency chains, vertical-slice testability, and early de-risking of macOS 27 hardware unknowns, a **6-phase roadmap** is recommended:

### Phase 1: Native Agent Foundation, Build Pipeline & Dual-Layer Controller Engine
**Rationale:** Establishes the Windows-friendly XcodeGen + SwiftPM + CI testability boundary (`MacGameBarCore` vs. `MacGameBarMacOS`), eliminates TCC ad-hoc signing traps on day one, and de-risks the single highest hardware unknown (Xbox Guide + BLE 5.x/USB background input on macOS 27) before building UI.
**Delivers:** `project.yml` + `Packages/MacGameBarCore` + GitHub Actions (`macos-26`/`xcode-27`) CI, persistent local dev signing script, `LSUIElement` menu-bar agent, `SMAppService.mainApp` login toggle, `PermissionsService` status/deep-link layer, `DualGamepadAdapter` (`GCController` with `shouldMonitorBackgroundEvents = true` & serial `handlerQueue` + passive `IOHIDManager` matching `0x0C`/`0x0223`), `GamepadInputPipeline` (deadzones, cardinal lock, repeat, deduplication, `View + Menu` fallback chord, sleep/wake reconnect), and full unit test suite in `MacGameBarCoreTests`.
**Addresses:** Background menu-bar agent + login auto-start; reliable Guide + fallback chord trigger; sleep/wake & controller reconnect resilience.
**Avoids:** Pitfall 1 (Guide hijacking), Pitfall 2 (BLE 5.x vs. USB HID divergence), Pitfall 8 (ad-hoc TCC invalidation, App Sandbox).

### Phase 2: Full-Screen Translucent Overlay, Focus Navigation & Ghost-Input Isolation
**Rationale:** Proves the second highest macOS architectural hazard — floating over native Full-Screen Spaces and Metal games without Space-yanking, without ghost inputs, and without degrading Direct-to-Display scanout — before layering Steam/Xbox features on top.
**Delivers:** `GameOverlayPanel` (`NSPanel` using the reconciled Raycast/Spotlight auxiliary activation pattern + passive `.nonactivatingPanel` toasts), `#available(macOS 26, *)` `NSGlassEffectView` with macOS 15 `NSVisualEffectView` fallback, `AppStateMachine` (orthogonal presentation/session state), `FocusNavigationEngine` (100% gamepad spatial navigation, modal focus traps, ~120ms input drain guard), and the Compact Game Bar SwiftUI view with 10-foot typography, persistent Xbox button glyph bar, controller battery/clock header, and subtle audio/haptic cues.
**Addresses:** Floating translucent Game Bar overlay over full-screen apps; 100% gamepad focus navigation; 10-foot UI & glyph prompts; controller battery & clock telemetry; audio/haptic focus feedback.
**Avoids:** Pitfall 3 (ghost input leakage), Pitfall 4 (full-screen Space-yanking, z-order clipping, `alphaValue = 0` Metal scanout overhead).

### Phase 3: Steam Library Discovery, Artwork Cache & Launching
**Rationale:** Pure-Swift VDF/ACF parsing and artwork resolution are 100% CI-testable with checked-in fixtures and immediately populate the overlay with real installed/recent games and one-press launching.
**Delivers:** Recursive-descent `VDFParser` & `SteamManifestParser` (`libraryfolders.vdf` incl. external SSDs, `appmanifest_*.acf` with `StateFlags & 4` & non-game tool filtering, `localconfig.vdf` `LastPlayed`), `SteamArtworkLocator` (hashed `librarycache/<AppID>/` subfolders + legacy flat + Steam CDN disk cache + `CGImageSource` thumbnail downsampling + bounded `NSCache`), `FSEvents` async library watcher, `SteamGameProvider`, resilient Steam Big Picture launcher (cold-start progress + foreground activation), and direct `steam://rungameid/<AppID>` launching.
**Addresses:** Steam Big Picture one-press launch & activation; Steam installed & recently played library discovery + box art.
**Avoids:** Pitfall 7 (hardcoded single Steam path, cold-start stalls), Anti-Pattern 5 (legacy flat `librarycache` lookup), performance trap (un-downsampled artwork & synchronous VDF re-parsing).

### Phase 4: Expandable Full-Screen Library Hub & Unified "Continue Playing"
**Rationale:** Once real Steam library metadata and artwork exist (Phase 3), the 10-foot Full-Screen Hub can be built and ergonomically tuned with realistic grid densities while sharing the exact same `FocusNavigationEngine` and auxiliary `NSPanel` (no Space switching).
**Delivers:** Smooth `Y`-button transition between Compact Game Bar and screen-filling borderless auxiliary `NSPanel` (`activeScreen.frame` — never `toggleFullScreen(_:)`), `FullScreenHubView` (`LazyVGrid` across Recent/Continue Playing, Installed Steam Library, Steam Big Picture, Xbox Play, Active Sessions), unified cross-ecosystem "Continue Playing" row, multi-display active-screen clamping on wake, and `B`-button collapse/dismiss restoration.
**Addresses:** Dual-mode Compact Bar ↔ Expandable Full-Screen Hub; unified cross-ecosystem "Continue Playing" row.
**Avoids:** Pitfall 4 (`toggleFullScreen(_:)` Space-swipe whiplash), multi-monitor / wake-from-sleep off-screen panel traps.

### Phase 5: Xbox Play Integration (Cloud Gaming & Remote Play)
**Rationale:** Slots cleanly into the proven `GameProvider` / `SessionRunner` boundary after overlay activation, focus handoff, and hub browsing are solid; integrates both official Microsoft web endpoints and Context-Aware Guide Arbitration together so in-stream Guide never conflicts with MacGameBar.
**Delivers:** `XboxPlayProvider` + pluggable `SessionRunner` / `StreamingBackend` protocol, primary `ChromiumAppModeSessionRunner` (`BrowserDetector` for Edge/Chrome/Brave/Chromium, isolated `--user-data-dir`, `--app --start-fullscreen` for `xbox.com/play` and `xbox.com/remoteplay`, persistent Microsoft OAuth, optional Better xCloud support, tracked process handle), built-in hardened `WKWebViewSessionRunner` fallback (and optional `GreenlightSidecarRunner` detection), Context-Aware Guide Arbitration (short Guide in-stream → Xbox Dashboard; long-press Guide or `View + Menu` → MacGameBar with first-launch hint badge), and `NSLocalNetworkUsageDescription` + Xbox Sleep-mode / UDP 9002 Remote Play diagnostics.
**Addresses:** Xbox Cloud Gaming fullscreen launch; Xbox Remote Play discovery/wake/stream; Context-Aware Guide Arbitration.
**Avoids:** Pitfall 5 (`WKWebView` Gamepad/WebRTC/OAuth traps), Pitfall 6 (reverse-engineered XAL/XSTS auth churn, macOS 15+ Local Network Privacy silence, Xbox Sleep wake ambiguity).

### Phase 6: Session Lifecycle Management, Guided Onboarding & Release Packaging
**Rationale:** Completes the zero-keyboard/mouse loop across *both* Steam games and Xbox streams via unified `SessionOrchestrator` rules, then packages the first-run setup wizard and notarized open-source release pipeline.
**Delivers:** 3-tier Steam game process attribution (`installdir` + `reaper SteamLaunch AppId=<id>` / `libproc` → activation delta → `CGWindowListCopyWindowInfo` across native arm64, Rosetta 2, and Wine/CrossOver), `ActiveSessionBannerView` session switcher, graceful `terminate()` → 5s poll → focus-trapped controller-confirmed `forceTerminate()` escalation (preserving `steam_osx` for cloud saves) + auto-return to Hub on exit, complete First-Run Onboarding Wizard (TCC deep-links with 1–2s live polling, macOS Game Controllers Home shortcut & Steam Guide conflict checklist, `/Applications` check), Sparkle `2.10.1` auto-updater, Developer ID signed + `notarytool` notarized `create-dmg` GitHub Release workflow, and Homebrew Cask formula.
**Addresses:** Controller-driven session switching & clean/force quit; complete one-time macOS permissions & conflict onboarding wizard; open-source distribution.
**Avoids:** Pitfall 7 (`steam_osx` PID drift & killing cloud saves), Pitfall 8 (macOS 15+ Gatekeeper lockdown, `SMAppService` from Downloads/DerivedData).

### Phase Ordering Rationale

- **Risk-first foundation (Phases 1–2):** The two unverified macOS 27 platform risks — Guide/HID background capture and activating auxiliary `NSPanel` over Full-Screen Metal Spaces without ghost inputs — are isolated and hardware-tested before writing a single line of Steam or Xbox integration.
- **CI-first testability (Phases 1 & 3):** Because development is scaffolded on Windows with testing on a physical Apple Silicon Mac mini, keeping `MacGameBarCore` pure Swift lets Phases 1 and 3 validate 100% of input math, state machines, focus traversal, and VDF/artwork parsing in GitHub Actions without hardware.
- **Seam before streaming (Phase 5 after Phase 2–4):** Placing Xbox Play behind `SessionRunner` after overlay activation and Hub UI exist guarantees that switching between `ChromiumAppModeSessionRunner`, `WKWebViewSessionRunner`, or `GreenlightSidecarRunner` never ripples into Core or UI.
- **Unified lifecycle closure (Phase 6):** Running multi-signal Steam attribution and Xbox process lifecycle through one `SessionOrchestrator` delivers identical controller Switch/Resume/Quit UX across every launch source.

### Research Flags

Phases likely needing deeper research or **mandatory on-device hardware spikes on macOS 27 (Apple Silicon Mac mini)** during planning/execution:
- **Phase 1 (Hardware Spike + Targeted Research):** Verify macOS 27 Golden Gate `System Settings > Game Controllers` shortcut preemption behavior, `com.apple.GameController` defaults keys, BLE 5.x (`0x0C`/`0x0223`) vs. USB-C wired Xbox controller `GCController`/`IOHIDManager` event delivery in background `LSUIElement` mode, and `GCController` wake/reconnect behavior on the M3 Mac mini.
- **Phase 2 (Hardware Spike + Targeted Research):** Verify modern `NSApp.activate()` (non-deprecated replacement for `activateIgnoringOtherApps`) on an `.accessory` app over native macOS 27 Full-Screen Spaces, borderless Metal/GPTK games, and Steam Big Picture — confirming (a) zero Space-yanking, (b) `level = .statusBar` vs. `.screenSaver` z-order, (c) zero ghost inputs, (d) `NSGlassEffectView` rendering on macOS 27, and (e) `orderOut(nil)` Metal Direct-to-Display restoration.
- **Phase 5 (Hardware Spike + Targeted Research):** Verify Edge/Chrome `--app --start-fullscreen --user-data-dir` cold launch, auto-fullscreen focus, `navigator.getGamepads()` wake without mouse click, audio autoplay, persistent Microsoft OAuth across reboots, `xbox.com/remoteplay` LAN Sleep-mode wake under macOS 27 Local Network Privacy, and whether macOS 27 WebKit `WKWebView` Gamepad/WebRTC parity is viable for the fallback backend.
- **Phase 6 (Targeted Research):** Verify Steam `reaper` / `libproc` process-tree attribution on Apple Silicon native, Rosetta 2, and CrossOver/Wine titles, plus `AXUIElement` focus behavior for stubborn Steam Big Picture / third-party launcher windows.

Phases with well-documented, standard patterns (skip deep research-phase):
- **Phase 3 (Steam VDF/ACF & Artwork):** Well-documented Valve KeyValues format, `libraryfolders.vdf`, `appmanifest_*.acf`, `localconfig.vdf`, and 2024/2025 hashed `librarycache/<AppID>/` directory conventions — straightforward pure-Swift implementation with fixture tests.
- **Phase 4 (Expandable Full-Screen Hub & 10-Foot Grid):** Standard SwiftUI `LazyVGrid`, `CGImageSource` thumbnail downsampling, and deterministic 2D spatial focus grid built directly on Phase 2's proven `FocusNavigationEngine` and auxiliary `NSPanel`.

---

## Confidence Assessment

| Area | Confidence | Notes |
|------|------------|-------|
| Stack | **HIGH** (macOS 15–26) / **MEDIUM** (macOS 27) | Official Apple SDKs, verified GitHub releases (`Sparkle 2.10.1`, `XcodeGen 2.49.x`), verified GitHub Actions runner manifests (`macos-26`, `xcode-27`); macOS 27 on-device HID/WebKit nuances need hardware check. |
| Features | **HIGH** | Strong cross-checked consensus across Microsoft 10-foot UX docs, Windows Game Bar Compact Mode, SteamOS QAM, Playnite, Apple Games app, and Better xCloud/Greenlight feature sets. |
| Architecture | **MEDIUM-HIGH** | Solid modular Core/MacOS/UI boundaries and proven Raycast/Spotlight overlay + Chromium `--app` patterns corroborated by Apple/Microsoft docs; macOS 27 cooperative activation & Wine/GPTK process matching need on-device verification. |
| Pitfalls | **HIGH** (macOS 15–26) / **MEDIUM** (macOS 27) | Backed by Apple TN3179, Apple TCC/Gatekeeper/GameController docs, WebKit/Better xCloud docs, and corroborated SDL/Greenlight/Steam issue trackers. |

**Overall confidence:** **MEDIUM-HIGH** (architecture, stack, and feature scope are ready for roadmap creation; hardware-sensitive macOS 27 edge cases are explicitly gated by Phase 1, 2, and 5 verification spikes).

### Gaps to Address (Hardware-Verification Checklist for Apple Silicon Mac mini on macOS 27)

- **macOS 27 Guide Button Preemption & `com.apple.GameController` Keys (`LOW`):** Verify on the M3 Mac mini whether macOS 27 Golden Gate changes the *System Settings > Game Controllers* UI path or private defaults keys, and test both Bluetooth BLE 5.x and USB-C wired Xbox controllers in background `LSUIElement` mode.
- **Modern `NSApp.activate()` Cooperative Activation Over Full-Screen Spaces (`LOW`):** Verify whether non-deprecated `NSApp.activate()` reliably takes foreground `GCController` focus from full-screen Metal games and Chromium streams on macOS 27 without Space-yanking, or if `NSApp.yieldActivation` / compatibility flags are required.
- **Ghost Input Behavior in Background-Polling Games (`LOW`):** Test target Steam native, Rosetta 2, and CrossOver/Wine/GPTK titles to identify any games that ignore focus loss (raw `IOHIDManager` / `SDL_HINT_JOYSTICK_ALLOW_BACKGROUND_EVENTS`); decide whether a v1.1 per-app pause prompt is needed.
- **Chromium `--app` Zero-Click Gamepad Wake & `xbox.com/remoteplay` LAN Wake (`MEDIUM-LOW`):** Verify on macOS 27 that launching Edge/Chrome with `--app --start-fullscreen --user-data-dir` focuses the viewport cleanly so the first physical controller press wakes `navigator.getGamepads()`, audio plays unmuted without a mouse click, and `xbox.com/remoteplay` wakes a sleeping Xbox on LAN under macOS 27 Local Network Privacy.
- **`WKWebView` Fallback Viability on macOS 27 WebKit (`LOW`):** Test macOS 27's WebKit Gamepad API and WebRTC codec behavior during Phase 5 to confirm whether the zero-dependency `WKWebView` fallback needs a JS `navigator.getGamepads()` polyfill bridge or should prompt the user to install Edge/Chrome.
- **Apple Developer ID Availability (`Process Gap`):** Confirm before Phase 6 release packaging whether an Apple Developer Program account is available for Developer ID notarization & Sparkle appcast signing, or whether initial v1 OSS releases will ship unsigned with documented macOS 15–27 Sequoia/Gatekeeper (`xattr -dr com.apple.quarantine`) instructions.

---

## Sources

### Primary (HIGH confidence)
- **Apple Developer Documentation (`developer.apple.com`)** — `GCController.shouldMonitorBackgroundEvents`, `GCExtendedGamepad.buttonHome`, `GCControllerElement.preferredSystemGestureState`, `GCController.battery`, `NSPanel`, `NSWindow.CollectionBehavior` (`.fullScreenAuxiliary`, `.canJoinAllSpaces`), `NSGlassEffectView` / `NSVisualEffectView`, `SMAppService.mainApp`, `LSUIElement`, `IOHIDCheckAccess`/`IOHIDRequestAccess`, `AXIsProcessTrustedWithOptions`, `NSRunningApplication`, `CGWindowListCopyWindowInfo`, Direct-to-Display Metal & `CGDisplayCapture`, Hardened Runtime & Notarization (`notarytool`).
- **Apple Technical Note TN3179 (`developer.apple.com`)** — Understanding Local Network Privacy (`NSLocalNetworkUsageDescription`, absence of synchronous query API, `kDNSServiceErr_PolicyDenied`).
- **Microsoft Xbox Official Support (`support.xbox.com`, `xbox.com`)** — Browser support for `xbox.com/play` and `xbox.com/remoteplay` on macOS (Edge, Chrome, Safari), Xbox Sleep mode & NAT/port requirements (UDP 9002 / 3074 / 5050), 10-foot UI guidelines.
- **Valve / Steam Documentation (`steampowered.com`, `steamcommunity.com`)** — `steam://open/bigpicture`, `steam://rungameid/<AppID>`, Steam Controller Guide Button Chord behavior.
- **Official Tooling & Release Manifests** — Sparkle (`github.com/sparkle-project/Sparkle`, `2.10.1`), XcodeGen (`github.com/yonaskolb/XcodeGen`, `2.49.x`), GitHub Actions Runner Images (`macos-15`, `macos-26`, `xcode-27`), SDL3 docs (`libsdl.org`), WebKit/MDN Gamepad API & `WKWebView` docs.

### Secondary (MEDIUM confidence)
- **Better xCloud (`redphx.github.io/better-xcloud`)** — Chromium vs. Safari/WebKit WebRTC codec limitations (Mainline vs. Baseline H.264), Remote Play support, `better-xcloud.user.js` behavior.
- **Greenlight (`github.com/unknownskl/greenlight`) & iGreenLight (`github.com/andreencar/iGreenLight`)** — Open-source Xbox Cloud/Remote Play (xHome) architectures, XAL/XSTS token churn history, Electron vs. native Swift/Metal tradeoffs on Apple Silicon.
- **Steam macOS Filesystem & Launcher Ecosystem** — `libraryfolders.vdf`, `appmanifest_*.acf` (`StateFlags`), `userdata/<SteamID3>/config/localconfig.vdf` (`LastPlayed`), 2024/2025 `appcache/librarycache/<AppID>/<hash>` subfolder layout, `reaper` process launching.
- **Competitor & macOS Overlay Engineering References** — Windows Game Bar Compact Mode, SteamOS QAM, Playnite Fullscreen, Apple Tahoe Games app & Game Overlay, Raycast/Spotlight `LSUIElement` + `.fullScreenAuxiliary` activation pattern, SDL/Godot macOS HID/BLE 5.x (`0x0C`/`0x0223`) and TCC CDHash post-mortems.

### Tertiary (LOW confidence — hardware validation required)
- **macOS 27 Golden Gate (`apple.com` / community synthesis)** — Exact `com.apple.GameController` shortcut keys, Game Mode z-order interactions with `.statusBar`/`.screenSaver` auxiliary panels, modern `NSApp.activate()` behavior over full-screen Spaces, and Wine/CrossOver/GPTK background-HID & process-attribution edge cases (flagged for on-device M3 Mac mini verification).

---
*Research completed: 2026-12-03*
*Ready for roadmap: yes*
