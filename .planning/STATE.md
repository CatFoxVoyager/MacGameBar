---
gsd_state_version: "1.0"
current_phase: 6
current_phase_name: Guided Onboarding Wizard & Open-Source Release Packaging
status: executing
stopped_at: Completed 06-03-PLAN.md
last_updated: "2026-12-03T13:27:08.000Z"
last_activity: 2026-12-03
last_activity_desc: Completed 06-03-PLAN.md
state_head: 6baa71f6a430d59042184fef0856fc8688cd7879
progress:
  total_phases: 6
  completed_phases: 0
  total_plans: 20
  completed_plans: 20
  percent: 0
---

# Project State

## Project Reference

See: .planning/PROJECT.md (updated 2026-12-02)

**Core value:** Pick up an Xbox controller on macOS, press the Guide button, and seamlessly launch, switch, and exit Xbox Play (Cloud & Remote Play) or Steam games without ever touching a keyboard or mouse.
**Current focus:** Phase 6 — Guided Onboarding Wizard & Open-Source Release Packaging (3/3 plans complete; ready for verification)

## Current Position

Phase: 6 (Guided Onboarding Wizard & Open-Source Release Packaging) — EXECUTED
Plan: 3 of 3 complete (Completed 06-03-PLAN.md)
Status: Phase 6 executed (3/3 plans complete; all 20/20 v1 plans executed, ready for verification)
Last activity: 2026-12-03 — Completed 06-03-PLAN.md

Progress: [░░░░░░░░░░] 0%

## Performance Metrics

**Velocity:**
- Total plans completed: 0
- Average duration: -
- Total execution time: 0.0 hours

**By Phase:**

| Phase | Plans | Total | Avg/Plan |
|-------|-------|-------|----------|
| - | - | - | - |

**Recent Trend:**
- Last 5 plans: -
- Trend: -

*Updated after each plan completion*
**Per-Plan Metrics:**

| Plan | Duration | Tasks | Files |
|------|----------|-------|-------|
| Phase 01-native-agent-foundation-dual-layer-controller-engine P01 | 6min | 2 tasks | 10 files |
| Phase 01-native-agent-foundation-dual-layer-controller-engine P02 | 5min | 2 tasks | 10 files |
| Phase 01-native-agent-foundation-dual-layer-controller-engine P03 | 8min | 2 tasks | 8 files |
| Phase 01-native-agent-foundation-dual-layer-controller-engine P04 | 5 min | 2 tasks | 7 files |
| Phase 02 P01 | 6min | 2 tasks | 8 files |
| Phase 02-translucent-game-bar-overlay-gamepad-navigation-input-isolat P02 | 5min | 2 tasks | 7 files |
| Phase 02-translucent-game-bar-overlay-gamepad-navigation-input-isolat P03 | 4min | 2 tasks | 8 files |
| Phase 03-steam-library-discovery-artwork-one-press-launching P01 | 5min | 2 tasks | 7 files |
| Phase 03-steam-library-discovery-artwork-one-press-launching P02 | 5min | 2 tasks | 6 files |
| Phase 03-steam-library-discovery-artwork-one-press-launching P03 | 4min | 2 tasks | 2 files |
| Phase 04-xbox-play-cloud-gaming-remote-play-guide-arbitration P01 | 4min | 2 tasks | 8 files |
| Phase 04-xbox-play-cloud-gaming-remote-play-guide-arbitration P02 | 5 min | 2 tasks | 8 files |
| Phase 04-xbox-play-cloud-gaming-remote-play-guide-arbitration P03 | 4 min | 2 tasks | 3 files |
| Phase 05-unified-couch-hub-session-lifecycle-control P01 | 6min | 2 tasks | 6 files |
| Phase 05-unified-couch-hub-session-lifecycle-control P02 | 7min | 2 tasks | 3 files |
| Phase 05-unified-couch-hub-session-lifecycle-control P03 | 9min | 2 tasks | 5 files |
| Phase 06-guided-onboarding-wizard-open-source-release-packaging P01 | 5min | 2 tasks | 5 files |
| Phase 06-guided-onboarding-wizard-open-source-release-packaging P02 | 5min | 2 tasks | 8 files |
| Phase 06-guided-onboarding-wizard-open-source-release-packaging P03 | 8min | 2 tasks | 7 files |

## Accumulated Context

### Decisions

Decisions are logged in PROJECT.md Key Decisions table.
Recent architectural decisions from research guiding v1 implementation:

- [Architecture]: Strict 3-layer split (`MacGameBarCore` pure Swift + `MacGameBarMacOS` OS adapters + `MacGameBarUI` focus-driven SwiftUI) generated via XcodeGen (`project.yml`) for Windows authoring and Apple Silicon CI.
- [Overlay Isolation]: Activating auxiliary `NSPanel` (`LSUIElement = true`, zero open desktop windows, `.canJoinAllSpaces` + `.fullScreenAuxiliary`, `orderOut(nil)` when hidden) to prevent both Space-yanking and ghost inputs; reserve `.nonactivatingPanel` for passive HUD toasts.
- [Xbox Runtime]: Pluggable `SessionRunner` defaulting to isolated Chromium/Edge `--app --start-fullscreen --user-data-dir` container, with hardened `WKWebView` fallback and optional Greenlight sidecar detection.
- [Signing]: Unsigned/ad-hoc PR CI, persistent local Keychain dev certificate (`MacGameBarDev`) to prevent TCC CDHash resets during Mac mini dev, Developer ID + `notarytool` + Sparkle EdDSA for public releases.
- [Language]: App UI ships in English only for v1; translations (e.g., French) deferred to v1.x/post-v1 (author UI copy with standard SwiftUI localizable string keys for easy String Catalog localization later).
- [Phase 01-native-agent-foundation-dual-layer-controller-engine]: Locked Swift 6.0 / macOS 15+ Packages/MacGameBar SwiftPM layout, Foundation-only MacGameBarCore, and immutable ControllerInputServing/PermissionsChecking/LoginItemManaging protocols with optional nil-defaulted DI in AgentCoordinator.
- [Phase 01-native-agent-foundation-dual-layer-controller-engine]: Shipped least-privilege non-sandboxed Hardened Runtime App/Info.plist + App/MacGameBar.entitlements, XcodeGen project.yml, LibreSSL 3.3.6 dev-cert & CLT bundle scripts (LF + 100755), and macos-26 GitHub Actions CI.
- [Phase 01-native-agent-foundation-dual-layer-controller-engine]: Implemented Foundation-only clock-injected MonotonicClock, 50ms cross-source GuideDeduplicator, and TriggerEngine (1e-6s IEEE 754 epsilon, <500ms/>=500ms Guide, 250ms 5-preset chords with per-controller isolation, multi-controller handoff, disconnect/wake flush) verified with 35/35 Swift Testing tests on Apple M2.
- [Phase 01]: Implemented DiagnosticFeedbackService in pure AppKit (NSPanel + NSVisualEffectView .hudWindow) so MacGameBarMacOS stays decoupled from SwiftUI with zero focus stealing.
- [Phase 01]: Bridged IOHIDManagerSetCancelHandler in Swift 6.1.2 via @unchecked Sendable HIDCancelContext releasing retained HIDCallbackBox strictly post-drain and filtered Vendor 0x045E .debug telemetry to button/consumer/vendor pages.
- [Phase 02]: Use Schmitt-trigger radial deadzone (0.18 engage / 0.14 release) with 32-degree cardinal lock and 400ms/100ms delta-time key repeat in FocusNavigationEngine
- [Phase 02]: Enforce symmetric 120ms open and close input drain guards in orthogonal AppStateMachine with Cancel-default trapped confirmation modals
- [Phase 02]: Filtered status-bar and MenuBarExtra windows explicitly when ordering out non-auxiliary desktop windows prior to overlay summon to avoid Space-yanking without hiding menu-bar chrome
- [Phase 02]: Routed pointer focus and modal confirmation/cancel helpers in AgentCoordinator through AppStateMachine with post-drain timestamps so AppStateMachine stays the sole state authority
- [Phase 02]: Exported reusable XboxGlyphBadge alongside XboxGlyphPromptBar for consistent 10-foot Xbox pill visuals across bottom dock, section strip, and confirmation modal
- [Phase 02]: Pre-registered CompactOverlayView.defaultFocusGraph() in MacGameBarAppDelegate before coordinator.start() so first controller summon initializes focus deterministically
- [Phase 02]: Gated CompactOverlayView header TimelineView clock behind coordinator.isOverlayVisible so hidden overlay incurs zero periodic SwiftUI frame updates
- [Phase 03]: Implemented Foundation-only VDFParser (64-level depth cap, BOM, comments vs quoted URLs), multi-volume SteamManifestParser (StateFlags bit 4, SteamAppFilter, LastPlayed + local timestamp merge), priority SteamArtworkLocator, and positive appID URL guard in GameCatalogModels
- [Phase 03]: Returned Sendable CGImage from ArtworkCacheService detached utility worker to @MainActor loadImage(for:) for Swift 6 safety while keeping ImageIO decoding and HTTPS CDN fetches off-main-actor
- [Phase 03]: Protected SteamGameProvider DispatchSource watchers and multi-consumer continuations with NSLock and gated AgentCoordinator launch progress updates with a monotonic launchGeneration counter
- [Phase 03]: Used deterministic UTF-8 FNV-1a palette hashing in GameCoverCardView and dynamic 3-zone FocusGraph synchronization (.onChange of steamGames preserving focus) with explicit targetTitle cold-start launch progress banner in CompactOverlayView
- [Phase 04]: Locked pure-Swift XboxPlayModels, strict HTTPS XboxAllowedDomainPolicy (URL + URLComponents userinfo rejection, single trailing-dot normalization), Edge->Chrome->Brave->Chromium->WebKit XboxBackendSelectionPolicy, and GuideArbitrationPolicy integrated into AppStateMachine with backward-compatible defaults
- [Phase 04]: Encapsulated Greenlight NSWorkspace launch, PID capture, and termination observer inside a single @MainActor helper returning Sendable pid_t for Swift 6 strict concurrency
- [Phase 04]: Guarded RemotePlayDiagnosticsService NWBrowser probing with an NSLock-protected ProbeCompletionBox and withTaskCancellationHandler for strict one-shot continuation resumption
- [Phase 04]: Paused Xbox Remote Play launch on blocking LAN diagnostics while providing xbox.diag.launch-anyway escape hatch for non-Bonjour VLANs
- [Phase 04]: Synchronized CompactOverlayView FocusGraph across .onAppear, steamGames, remotePlayDiagnosticState, and launchProgress.isLaunching for atomic RemotePlayDiagnosticBannerView focus trapping without @FocusState
- [Phase 04]: Surfaced concise runtime badges (Edge/Chrome/Brave/Chromium/WebKit/Greenlight) on CompactOverlayView Xbox cards and full runtime/browser diagnostics with scrollable grouped Form bounds in SettingsView
- [Phase 05]: Locked Foundation-only SessionLifecycleModels, UnifiedLibraryService (Continue Playing recency + HubFilterTab), ProtectedProcessPolicy (blocking steam_osx/steamwebhelper/MacGameBar while allowing Valve games), 3-tier SteamProcessAttributionPolicy, and 5s graceful-to-Force-Quit + auto-return SessionLifecycleEngine (97/97 tests across 20 suites)
- [Phase 05]: Implemented live NSWorkspace/libproc/CGWindowList SessionManagerService (using 4 * Int(MAXPATHLEN) for Swift 6.1.2 SDK compatibility and TOCTOU live PID protection including system daemons), smooth single-panel OverlayPanelController.setPresentation(_:animated:) expansion with wake re-clamping, and AgentCoordinator unified hub/LB-RB tab/Quit escalation/auto-return wiring
- [Phase 05]: Built ecosystem-aware GameCoverCardView, reusable ActiveSessionStripView, 10-foot FullScreenHubView (5-col/2-col LazyVGrid + ScrollViewReader), upgraded CompactOverlayView unified dashboard, and single-NSHostingView OverlayContainerView in MacGameBarAppShell, verified live on Apple Silicon Mac mini (97/97 tests across 20 suites, 0 warnings, signed dist/MacGameBar.app)
- [Phase 06]: Implemented Foundation-only OnboardingModels, InstallLocationPolicy (strict prefix/traversal enforcement backing ApplicationInstallLocation), OnboardingReadinessPolicy, OnboardingStateMachine, backward-compatible AgentSettings onboarding fields, and default-implemented PermissionsChecking + UpdateChecking protocols (103/103 tests across 21 suites on Apple Silicon)
- [Phase 06]: Wired Swift 6 concurrency-safe Accessibility prompts ("AXTrustedCheckOptionPrompt" as CFString), conditional #if canImport(Sparkle) UpdateService with GitHub Releases fallback, reusable 680x560 OnboardingWindowController (modern NSApp.activate(), silent .accessory return), visible-only 1.5s polling Task + MACGAMEBAR_SKIP_ONBOARDING guard in AgentCoordinator, and 4-step OnboardingWizardView across AppShell, MenuBarPopoverView, and SettingsView (103/103 tests, 0 warnings on Apple Silicon)
- [Phase 06]: Configured Sparkle 2.10.1 (embed: true) strictly in project.yml + App/Info.plist (keeping Packages/MacGameBar/Package.swift zero-dependency), built dual-mode scripts/release-dmg.sh (ad-hoc/Developer ID/notarytool/create-dmg+hdiutil/SHA256SUMS/appcast.xml), Apple Silicon Homebrew Cask formula, macos-26 CI & release workflows, and root README.md verified live on Apple Silicon Mac mini (103/103 tests, 0 warnings, VALID DMG, OK SHA256SUMS, OK appcast XML)

### Pending Todos

None yet.

### Blockers/Concerns

- [Phase 1 Hardware Verification]: Confirm macOS 27 Golden Gate `System Settings > Game Controllers` preemption behavior, BLE 5.x (`0x0C`/`0x0223`) vs. USB-C HID delivery in `LSUIElement` mode, and sleep/wake reconnect on target Apple Silicon Mac mini.
- [Phase 2 Hardware Verification]: Confirm modern `NSApp.activate()` cooperative activation over macOS 27 native Full-Screen Spaces and Metal games (zero Space-yanking, zero ghost inputs, `NSGlassEffectView` rendering, `orderOut(nil)` scanout restoration).
- [Phase 4 Hardware Verification]: Confirm Chromium `--app --start-fullscreen` zero-click `navigator.getGamepads()` wake, audio autoplay, persistent Microsoft OAuth, and `xbox.com/remoteplay` LAN Sleep wake under macOS 27 Local Network Privacy.
- [Phase 6 Release Prerequisite]: Confirm Apple Developer ID account availability prior to notarized DMG and Sparkle release workflow finalization.

## Deferred Items

Items acknowledged and deferred at milestone close, most recent first:

| Category | Item | Status | Deferred At | Milestone |
|----------|------|--------|-------------|-----------|
| *(none)* | | | | |

## Session Continuity

Last session: 2026-12-03T13:27:08.000Z
Stopped at: Completed 06-03-PLAN.md
Resume file: None
