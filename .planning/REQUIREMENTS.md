# Requirements: MacGameBar

**Defined:** 2026-12-03
**Core Value:** Pick up an Xbox controller on macOS, press the Guide button, and seamlessly launch, switch, and exit Xbox Play (Cloud & Remote Play) or Steam games without ever touching a keyboard or mouse.

## v1 Requirements

Requirements for initial release. Each maps to roadmap phases.

### Agent & Startup (`AGENT`)

- [x] **AGENT-01**: User can run MacGameBar silently as a background menu-bar agent (`LSUIElement`, no Dock icon) with menu-bar access to settings, controller status, and quit
- [x] **AGENT-02**: User can enable or disable automatic launch at macOS login (`SMAppService.mainApp`) so the controller works immediately after Mac mini boot/wake
- [x] **AGENT-03**: User can wake the Mac or power on a sleeping Bluetooth Xbox controller and have MacGameBar automatically re-attach controller input without restarting the app

### Controller Input & Triggers (`INPUT`)

- [x] **INPUT-01**: User can summon and dismiss MacGameBar from any screen or game by pressing the Xbox Guide button over Bluetooth 5.x (Consumer Page `0x0C`/`0x0223`) or USB-C
- [x] **INPUT-02**: User can summon and dismiss MacGameBar with a configurable fallback gamepad chord (default `View + Menu`) even when macOS or Steam intercepts the Guide button
- [x] **INPUT-03**: User can navigate every MacGameBar screen, list, grid, and confirmation dialog exclusively with an Xbox controller (D-pad, Left Stick with radial deadzone + cardinal lock + key repeat, `A` confirm, `B` back/dismiss, `LB`/`RB` tabs, `X`/`Y` contextual actions)
- [x] **INPUT-04**: User does not send ghost inputs to an underlying game or stream while navigating MacGameBar (activating auxiliary panel isolation plus ~120ms input drain guard on open/close)

### Overlay & Full-Screen Hub (`UI`)

- [x] **UI-01**: User can summon a floating translucent Game Bar overlay above the desktop, native macOS Full-Screen Spaces, and borderless games without triggering a macOS Space switch or degrading Metal scanout when dismissed
- [x] **UI-02**: User can view controller connection/battery status, current clock, active session strip, a unified "Continue Playing" row (merging recent Steam and Xbox Play sessions), and quick Xbox Play & Steam shortcuts in the compact overlay
- [x] **UI-03**: User can toggle (`Y`) between the compact floating Game Bar and an expandable 10-foot Full-Screen Library Hub (TV-readable cover-art grid) and collapse/dismiss cleanly with `B`
- [x] **UI-04**: User sees persistent context-sensitive Xbox button glyph prompts (`[A] Launch`, `[B] Close`, `[X] Quit`, `[Y] Expand Hub`) and optional subtle audio/haptic focus feedback throughout the UI

### Xbox Play — Cloud Gaming & Remote Play (`XBOX`)

- [x] **XBOX-01**: User can launch Xbox Cloud Gaming (`xbox.com/play`) directly into a chromeless full-screen session with persistent Microsoft sign-in across reboots and full controller + rumble passthrough
- [x] **XBOX-02**: User can launch Xbox Remote Play (`xbox.com/remoteplay`) to stream from a local Xbox console in chromeless full-screen with controller-readable wake/connection status and macOS Local Network Privacy diagnostics
- [x] **XBOX-03**: System isolates Xbox streaming behind a pluggable `SessionRunner` interface defaulting to an isolated Chromium/Edge `--app --start-fullscreen --user-data-dir` container, with a hardened built-in `WKWebView` fallback and optional Greenlight sidecar detection
- [x] **XBOX-04**: User benefits from context-aware Guide button arbitration inside active Xbox streams (short Guide press opens the in-stream Xbox Dashboard; long-press Guide or `View + Menu` summons MacGameBar, with a first-launch hint badge)

### Steam Integration (`STEAM`)

- [x] **STEAM-01**: User can launch Steam Big Picture (or bring an existing Big Picture window to the foreground) with a single controller press, including a visible progress state during cold start
- [x] **STEAM-02**: System automatically discovers installed Steam games across internal and external drives (`libraryfolders.vdf`, `appmanifest_*.acf` with `StateFlags & 4`), filters non-game tools/redistributables, and sorts recently played games via `localconfig.vdf`
- [x] **STEAM-03**: User sees local box art for discovered Steam games (`appcache/librarycache/` hashed & legacy layouts with CDN cache + clean typographic fallback) and can launch any game in one controller press (`steam://rungameid/<AppID>`)

### Session Lifecycle Management (`SESS`)

- [x] **SESS-01**: System tracks active gaming sessions across Xbox streams and Steam games (including native arm64, Rosetta 2, and Wine/CrossOver processes) and surfaces them in the Active Sessions strip
- [x] **SESS-02**: User can switch focus to any active gaming session or resume the current game/stream with a single controller press without keyboard or mouse
- [x] **SESS-03**: User can gracefully quit a running game or stream from MacGameBar (`terminate()`), escalating after timeout to a focus-trapped controller-confirmed Force Quit modal (defaulting to Cancel) without terminating `steam_osx` or breaking Steam Cloud sync
- [x] **SESS-04**: System automatically returns focus to MacGameBar when a launched game or Xbox stream exits so the user is never stranded on the macOS desktop

### Onboarding & Open-Source Distribution (`ONBD`)

- [x] **ONBD-01**: User is guided on first run through an onboarding wizard with live-polled System Settings deep-links for Input Monitoring and Accessibility permissions, `/Applications` install check, and step-by-step checklist to disable macOS Game Controllers and Steam Guide-button conflicts
- [x] **ONBD-02**: Maintainers and contributors can build and run pure-Swift unit tests (`MacGameBarCore`) cleanly via XcodeGen + GitHub Actions macOS Apple Silicon CI, sign locally with a persistent dev certificate (preventing TCC CDHash resets), and package releases with Sparkle auto-updates, notarized DMG, and Homebrew Cask

## v2 Requirements

Deferred to v1.x / v2+ releases. Tracked but not in current roadmap.

### Couch Polish (v1.x)

- **POL-01**: User can adjust macOS master output volume and toggle mute directly from the Game Bar overlay
- **POL-02**: User can pin favorite games to the top of the compact overlay and manually hide unwanted titles
- **POL-03**: User sees dynamic button glyphs automatically adapting to PlayStation DualSense and Nintendo Switch Pro controllers
- **POL-04**: User can put the Mac to sleep from a controller-confirmed Power action in MacGameBar
- **POL-05**: User can toggle Xbox stream quality/resolution/bitrate quick presets from MacGameBar
- **POL-06**: User can hold an optional emergency pointer chord to click through stubborn third-party game launcher dialogs
- **POL-07**: User can use MacGameBar in additional languages (starting with French) via macOS String Catalog (`Localizable.xcstrings`) localization — v1 ships in English only

### Future Expansion (v2+)

- **EXP-01**: User can browse and launch games from additional macOS providers (Heroic, Whisky, CrossOver, Apple Games / App Store, emulators) behind the `GameProvider` interface

## Out of Scope

Explicitly excluded. Documented to prevent scope creep.

| Feature | Reason |
|---------|--------|
| FPS / GPU / CPU performance telemetry HUD | Requires fragile SIP/Metal injection or privileged `powermetrics`, irrelevant to Xbox Cloud/Remote Play; deferred out of v1 |
| Gameplay DVR recording & clip sharing | Adds Screen Recording TCC friction and duplicates macOS native Share-button capture |
| Xbox Live social overlay (party chat, friends, messaging, achievements) | Depends on brittle unofficial Xbox Live APIs and duplicates the in-stream Xbox Guide already accessible via short Guide press |
| Per-app audio mixer widget | High CoreAudio Process Tap / virtual audio driver complexity; system master volume (v1.x) covers couch needs |
| Virtual mouse cursor as primary navigation | Degrades 10-foot TV ergonomics and masks poor spatial focus design |
| Custom theme engine / skin marketplace | High UI maintenance cost before core couch workflow is validated |
| Windows / Linux support | macOS-first project specifically targeting Apple Silicon macOS Xbox controller & launcher friction |
| Multilingual UI / translations in v1 | v1 ships in English only; translations (French, etc.) deferred until UI copy stabilizes |

## Traceability

Which phases cover which requirements. Updated during roadmap creation.

| Requirement | Phase | Status |
|-------------|-------|--------|
| AGENT-01 | Phase 1 | Complete |
| AGENT-02 | Phase 1 | Complete |
| AGENT-03 | Phase 1 | Complete |
| INPUT-01 | Phase 1 | Complete |
| INPUT-02 | Phase 1 | Complete |
| INPUT-03 | Phase 2 | Complete |
| INPUT-04 | Phase 2 | Complete |
| UI-01 | Phase 2 | Complete |
| UI-02 | Phase 5 | Complete |
| UI-03 | Phase 5 | Complete |
| UI-04 | Phase 2 | Complete |
| XBOX-01 | Phase 4 | Complete |
| XBOX-02 | Phase 4 | Complete |
| XBOX-03 | Phase 4 | Complete |
| XBOX-04 | Phase 4 | Complete |
| STEAM-01 | Phase 3 | Complete |
| STEAM-02 | Phase 3 | Complete |
| STEAM-03 | Phase 3 | Complete |
| SESS-01 | Phase 5 | Complete |
| SESS-02 | Phase 5 | Complete |
| SESS-03 | Phase 5 | Complete |
| SESS-04 | Phase 5 | Complete |
| ONBD-01 | Phase 6 | Complete |
| ONBD-02 | Phase 6 | Complete |

**Coverage:**
- v1 requirements: 24 total
- Mapped to phases: 24
- Unmapped: 0

---
*Requirements defined: 2026-12-03*
*Last updated: 2026-12-03 after adding v1 English-only language constraint (POL-07 deferred)*
