# Roadmap: MacGameBar

## Overview

MacGameBar delivers a 100% controller-driven, zero-keyboard/zero-mouse couch-gaming shell for Apple Silicon Macs (macOS 15–27+) in six risk-first vertical slices. Phases 1 and 2 immediately de-risk the two highest macOS 27 platform unknowns—background Xbox Guide/HID capture across BLE 5.x/USB-C and full-screen Space overlay activation with zero ghost inputs—before layering real Steam library discovery (Phase 3) and official web-based Xbox Cloud Gaming & Remote Play streaming with Context-Aware Guide Arbitration (Phase 4). Phase 5 unifies both ecosystems into the compact dashboard, 10-foot Full-Screen Library Hub, and controller-driven session switching/quit lifecycle, and Phase 6 closes out the v1 release with the guided First-Run Onboarding Wizard and notarized open-source distribution pipeline.

## Phases

**Phase Numbering:**
- Integer phases (1, 2, 3): Planned milestone work
- Decimal phases (2.1, 2.2): Urgent insertions (marked with INSERTED)

Decimal phases appear between their surrounding integers in numeric order.

- [ ] **Phase 1: Native Agent Foundation & Dual-Layer Controller Engine** - Menu-bar login agent, XcodeGen/SwiftPM CI foundation, and dual-layer Xbox Guide + fallback chord detection with sleep/wake resilience.
- [ ] **Phase 2: Translucent Game Bar Overlay, Gamepad Navigation & Input Isolation** - Floating auxiliary overlay over desktop and full-screen games with 100% gamepad spatial focus, zero ghost inputs, and persistent button glyphs.
- [ ] **Phase 3: Steam Library Discovery, Artwork & One-Press Launching** - Multi-drive Steam VDF/ACF discovery, local/cached box art resolution, Steam Big Picture activation, and direct one-press game launch.
- [ ] **Phase 4: Xbox Play — Cloud Gaming, Remote Play & Guide Arbitration** - Pluggable `SessionRunner` launching chromeless fullscreen `xbox.com/play` and `xbox.com/remoteplay` with LAN wake diagnostics and context-aware Guide arbitration.
- [ ] **Phase 5: Unified Couch Hub & Session Lifecycle Control** - Complete compact dashboard, expandable 10-foot Full-Screen Library Hub, cross-ecosystem session tracking/switching, safe quit escalation, and auto-return on exit.
- [ ] **Phase 6: Guided Onboarding Wizard & Open-Source Release Packaging** - First-run permissions/conflict setup wizard plus verified CI, persistent dev signing, Sparkle auto-updates, notarized DMG, and Homebrew Cask distribution.

## Phase Details

### Phase 1: Native Agent Foundation & Dual-Layer Controller Engine
**Goal:** MacGameBar runs silently as a native macOS login agent that reliably detects Xbox Guide and fallback chord triggers across Bluetooth 5.x, USB-C, and sleep/wake cycles.
**Mode:** mvp
**Depends on:** Nothing (first phase)
**Requirements:** AGENT-01, AGENT-02, AGENT-03, INPUT-01, INPUT-02
**Success Criteria** (what must be TRUE):
  1. User launches MacGameBar and sees only a menu-bar icon (no Dock icon) providing controller connection status, settings access, and Quit.
  2. User toggles auto-launch at macOS login (`SMAppService.mainApp`), reboots or logs back in, and MacGameBar starts automatically ready for controller input.
  3. User presses the Xbox Guide button over Bluetooth 5.x (Consumer Page `0x0C`/`0x0223`) or USB-C from any foreground app and MacGameBar reliably detects the summon/dismiss trigger.
  4. User presses the configurable fallback gamepad chord (default `View + Menu`) even when macOS or Steam intercepts Guide, and MacGameBar reliably triggers.
  5. User wakes the Mac mini from sleep or powers a sleeping Bluetooth Xbox controller back on, and MacGameBar automatically re-attaches controller input without restarting the app.
**Plans:** 5/5 plans executed

Plans:
**Wave 1**
- [x] 01-01-PLAN.md — Walking Skeleton SwiftPM package, pure-Swift domain contracts & immutable service protocols, eager MenuBarExtra shell, and core state/diagnostics/login tests

**Wave 2** *(blocked on Wave 1 completion)*
- [x] 01-02-PLAN.md — App bundle metadata, non-sandboxed Hardened Runtime entitlements, XcodeGen project.yml, MIT LICENSE, persistent LibreSSL dev-signing & CLT build scripts, and Apple Silicon CI
- [x] 01-03-PLAN.md — Pure-Swift TriggerEngine with 50ms dual-source dedup, Guide short/long split, 250ms curated fallback chords, and multi-controller/wake resilience tests

**Wave 3** *(blocked on Wave 2 completion)*
- [x] 01-04-PLAN.md — Live dual-layer GCController + passive IOHIDManager adapters, SMAppService login & TCC permissions services, diagnostic feedback, and full AgentCoordinator wiring

**Wave 4** *(blocked on Wave 3 completion)*
- [x] 01-05-PLAN.md — Rich English MenuBarExtra diagnostic popover, SettingsView, adaptive icon, full signed bundle verification, and on-device Apple Silicon Mac mini hardware verification
**UI hint:** no

### Phase 2: Translucent Game Bar Overlay, Gamepad Navigation & Input Isolation
**Goal:** Users can summon a floating translucent Game Bar overlay over desktop and full-screen games, navigate every control purely with an Xbox controller, and dismiss cleanly with zero ghost inputs or display disruption.
**Mode:** mvp
**Depends on:** Phase 1
**Requirements:** INPUT-03, INPUT-04, UI-01, UI-04
**Success Criteria** (what must be TRUE):
  1. User summons MacGameBar over desktop, native macOS Full-Screen Spaces, and borderless full-screen games without triggering a Space switch, and dismissing cleanly restores full Metal scanout.
  2. User navigates every overlay screen, list, grid, and confirmation dialog exclusively with an Xbox controller (D-pad, Left Stick with radial deadzone + cardinal lock + key repeat, `A`, `B`, `LB`/`RB`, `X`/`Y`).
  3. User moves focus and presses buttons inside MacGameBar without any ghost inputs leaking to the underlying game or stream during navigation or open/close transitions (~120ms input drain guard).
  4. User sees persistent context-sensitive Xbox button glyph prompts (`[A] Launch`, `[B] Close`, `[X] Quit`, `[Y] Expand Hub`) and optional subtle audio/haptic focus feedback throughout the UI.
**Plans:** 3/3 plans executed

Plans:
**Wave 1**
- [x] 02-01-PLAN.md — Pure-Swift FocusNavigationEngine, orthogonal AppStateMachine with 120ms input drain guards, XboxGlyphPrompt models, and Swift Testing suites

**Wave 2** *(blocked on Wave 1 completion)*
- [x] 02-02-PLAN.md — Raycast/Spotlight auxiliary GameOverlayPanel, OverlayPanelController, active-only gamepad navigation streaming, FeedbackService, and AgentCoordinator wiring

**Wave 3** *(blocked on Wave 2 completion)*
- [x] 02-03-PLAN.md — 10-foot translucent CompactOverlayView, FocusRingModifier, modal confirmation sheet, persistent XboxGlyphPromptBar, popover/settings controls, and signed bundle verification
**UI hint:** yes

### Phase 3: Steam Library Discovery, Artwork & One-Press Launching
**Goal:** Users can browse their automatically discovered local Steam games with box art and launch Steam Big Picture or any installed Steam title with a single controller press.
**Mode:** mvp
**Depends on:** Phase 2
**Requirements:** STEAM-01, STEAM-02, STEAM-03
**Success Criteria** (what must be TRUE):
  1. User launches Steam Big Picture (or brings an existing Big Picture window to the foreground) with a single controller press, seeing a clear progress state during Steam cold starts.
  2. User sees installed Steam games discovered automatically across internal and external drives (`libraryfolders.vdf`, `appmanifest_*.acf` with `StateFlags & 4`), with non-game tools/redistributables filtered out and recently played games sorted via `localconfig.vdf`.
  3. User sees local box art for discovered Steam games (`appcache/librarycache/` hashed and legacy layouts with CDN cache and clean typographic fallback) and launches any game in one controller press (`steam://rungameid/<AppID>`).
**Plans:** 3/3 plans executed

Plans:
**Wave 1**
- [x] 03-01-PLAN.md — Pure-Swift GameCatalogModels, VDFParser, SteamManifestParser, SteamArtworkLocator, and 3 Swift Testing suites in MacGameBarCore

**Wave 2** *(blocked on Wave 1 completion)*
- [x] 03-02-PLAN.md — ImageIO ArtworkCacheService, multi-volume DispatchSource SteamGameProvider, resilient SteamLauncherService, and AgentCoordinator wiring

**Wave 3** *(blocked on Wave 2 completion)*
- [x] 03-03-PLAN.md — Async GameCoverCardView with typographic fallback, live CompactOverlayView Steam strip & cold-start progress banner, and full signed bundle gate
**UI hint:** no

### Phase 4: Xbox Play — Cloud Gaming, Remote Play & Guide Arbitration
**Goal:** Users can launch Xbox Cloud Gaming and Xbox Remote Play directly into chromeless full-screen controller-ready sessions with seamless in-stream Guide button arbitration.
**Mode:** mvp
**Depends on:** Phase 2
**Requirements:** XBOX-01, XBOX-02, XBOX-03, XBOX-04
**Success Criteria** (what must be TRUE):
  1. User launches Xbox Cloud Gaming (`xbox.com/play`) directly into a chromeless full-screen session with persistent Microsoft sign-in across reboots and full controller + rumble passthrough.
  2. User launches Xbox Remote Play (`xbox.com/remoteplay`) into chromeless full-screen from a local Xbox console with controller-readable wake/connection status and actionable macOS Local Network Privacy diagnostics.
  3. Xbox streaming runs behind a pluggable `SessionRunner` interface defaulting to an isolated Chromium/Edge `--app --start-fullscreen --user-data-dir` container, with a hardened built-in `WKWebView` fallback and optional Greenlight sidecar detection.
  4. Inside an active Xbox stream, a short Xbox Guide press opens the in-stream Xbox Dashboard while a long-press Guide or `View + Menu` summons MacGameBar, accompanied by a first-launch hint badge.
**Plans:** 3/3 plans executed

Plans:
**Wave 1**
- [x] 04-01-PLAN.md — Pure-Swift XboxPlayModels, XboxBackendSelectionPolicy, GuideArbitrationPolicy, extended AgentSettings, AppStateMachine arbitration, and 3 Swift Testing suites in MacGameBarCore

**Wave 2** *(blocked on Wave 1 completion)*
- [x] 04-02-PLAN.md — NSLocalNetworkUsageDescription plist, WebKit/Network links, Chromium/WKWebView/Greenlight session runners, TN3179 RemotePlayDiagnosticsService, 4.5s Guide Hint Badge, and AgentCoordinator wiring

**Wave 3** *(blocked on Wave 2 completion)*
- [x] 04-03-PLAN.md — Live CompactOverlayView Xbox Cloud & Remote Play tiles, controller-navigable RemotePlayDiagnosticBannerView, SettingsView Xbox Play backend selector & Guide Hint toggle, and full signed bundle gate
**UI hint:** no

### Phase 5: Unified Couch Hub & Session Lifecycle Control
**Goal:** Users can browse a unified Steam + Xbox couch dashboard, expand into a 10-foot Full-Screen Library Hub, switch between active gaming sessions, and cleanly quit any game or stream without touching a keyboard or mouse.
**Mode:** mvp
**Depends on:** Phase 3, Phase 4
**Requirements:** UI-02, UI-03, SESS-01, SESS-02, SESS-03, SESS-04
**Success Criteria** (what must be TRUE):
  1. User opens the compact overlay and sees controller connection/battery status, current clock, live Active Sessions strip, a unified "Continue Playing" row merging recent Steam and Xbox Play sessions, and quick Xbox Play & Steam shortcuts.
  2. User presses `Y` to expand smoothly into the 10-foot Full-Screen Library Hub cover-art grid without a macOS Space switch, and presses `B` to collapse or dismiss cleanly.
  3. User sees active Xbox streams and Steam games (including native arm64, Rosetta 2, and Wine/CrossOver titles) tracked in the Active Sessions strip and switches focus or resumes any session with a single controller press.
  4. User gracefully quits a running game or stream (`terminate()`), escalating after timeout to a focus-trapped controller-confirmed Force Quit modal (defaulting to Cancel) without terminating `steam_osx` or breaking Steam Cloud sync.
  5. When a launched game or Xbox stream exits, focus automatically returns to MacGameBar so the user is never stranded on the macOS desktop.
**Plans:** 3/3 plans executed

Plans:
**Wave 1**
- [x] 05-01-PLAN.md — Pure-Swift SessionLifecycleModels, UnifiedLibraryService, ProtectedProcessPolicy, 3-tier SteamProcessAttributionPolicy, SessionLifecycleEngine, and 3 Swift Testing suites in MacGameBarCore

**Wave 2** *(blocked on Wave 1 completion)*
- [x] 05-02-PLAN.md — Live NSWorkspace/libproc/CGWindowList SessionManagerService, smooth animated OverlayPanelController.setPresentation expansion, and full AgentCoordinator hub/session lifecycle wiring

**Wave 3** *(blocked on Wave 2 completion)*
- [x] 05-03-PLAN.md — Ecosystem-aware GameCoverCardView, ActiveSessionStripView, 10-foot FullScreenHubView, upgraded CompactOverlayView, OverlayContainerView in MacGameBarAppShell, and full signed bundle gate
**UI hint:** yes

### Phase 6: Guided Onboarding Wizard & Open-Source Release Packaging
**Goal:** First-time users can complete macOS permission and Guide-conflict setup effortlessly, and maintainers can build, test, sign, notarize, and ship MacGameBar releases cleanly.
**Mode:** mvp
**Depends on:** Phase 5
**Requirements:** ONBD-01, ONBD-02
**Success Criteria** (what must be TRUE):
  1. On first run, an Onboarding Wizard checks `/Applications` installation, provides live-polled System Settings deep-links for Input Monitoring and Accessibility permissions, and walks the user through disabling macOS Game Controllers and Steam Guide-button conflicts.
  2. Maintainers and contributors cleanly generate the project via XcodeGen, run `MacGameBarCore` unit tests in GitHub Actions macOS Apple Silicon CI, sign local builds with a persistent dev certificate preventing TCC CDHash resets, and package releases with Sparkle auto-updates, notarized DMG, and a Homebrew Cask.
**Plans:** 1/3 plans executed

Plans:
**Wave 1**
- [x] 06-01-PLAN.md — Pure-Swift OnboardingModels, OnboardingStateMachine (InstallLocationPolicy, OnboardingReadinessPolicy), extended AgentSettings, extended PermissionsChecking & UpdateChecking protocols, and OnboardingStateMachineTests in MacGameBarCore

**Wave 2** *(blocked on Wave 1 completion)*
- [ ] 06-02-PLAN.md — PermissionsService Accessibility & /Applications support, conditional Sparkle UpdateService, OnboardingWindowController, AgentCoordinator visible-only 1.5s polling & first-run auto-launch, 4-step OnboardingWizardView, and AppShell/Popover/Settings wiring

**Wave 3** *(blocked on Wave 2 completion)*
- [ ] 06-03-PLAN.md — Sparkle Info.plist & project.yml 2.10.1 config, scripts/release-dmg.sh (ad-hoc/Developer ID/notarytool/DMG/SHA256SUMS/appcast.xml), GitHub Actions release & CI workflows, Homebrew Cask formula, root README.md, and full live macmini release packaging gate
**UI hint:** yes

## Progress

**Execution Order:**
Phases execute in numeric order: 1 → 2 → 3 → 4 → 5 → 6

| Phase | Plans Complete | Status | Completed |
|-------|----------------|--------|-----------|
| 1. Native Agent Foundation & Dual-Layer Controller Engine | 5/5 | In Progress | - |
| 2. Translucent Game Bar Overlay, Gamepad Navigation & Input Isolation | 3/3 | In Progress | - |
| 3. Steam Library Discovery, Artwork & One-Press Launching | 3/3 | In Progress | - |
| 4. Xbox Play — Cloud Gaming, Remote Play & Guide Arbitration | 3/3 | In Progress | - |
| 5. Unified Couch Hub & Session Lifecycle Control | 3/3 | In Progress | - |
| 6. Guided Onboarding Wizard & Open-Source Release Packaging | 1/3 | In Progress | - |
