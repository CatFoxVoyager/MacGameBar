# Architecture Research

**Domain:** Native macOS Controller-Driven Game Bar Overlay, Session Manager & Multi-Platform Game Launcher (Apple Silicon macOS)
**Researched:** 2026-12-03
**Confidence:** MEDIUM (seam: `websearch --verified` = `MEDIUM`; primary Apple Developer Documentation + Microsoft Xbox Support docs corroborate core macOS AppKit/IOKit/GameController and `xbox.com` browser-streaming claims, flooring primary-source claims at MEDIUM–HIGH; unverified hardware-specific edge cases on macOS 27 / third-party Wine/SDL games remain LOW pending on-device validation)

> **Confidence & Source-Class Notation:** Every architectural claim in this document pairs its `gsd-tools` seam confidence tier (`MEDIUM` for cross-checked websearch, `LOW` for single/unverified websearch) with its source class (`primary vendor docs`, `OSS repo / implementation evidence`, `community synthesis`, or `hardware-validation-required`).

## Standard Architecture

### Architectural Thesis (Opinionated)

Build **MacGameBar** as a **single native Swift/AppKit/SwiftUI menu-bar agent (`LSUIElement = true`)** with a **strict separation between a pure-Swift, hardware-free domain package (`MacGameBarCore`)** and a **thin macOS system integration shell (`MacGameBarMacOS` + `MacGameBarApp`)**, delegating Xbox streaming runtime execution to an **isolated, pluggable out-of-process `SessionRunner`** (defaulting to isolated Chromium/Edge `--app` containers for `xbox.com/play` and `xbox.com/remoteplay` in v1, with a clean swap boundary for Greenlight/xHome or a future native WebRTC client).

Do **not** build the Game Bar shell itself in Electron (excessive idle RAM/wake latency for an always-on background agent and poor `NSPanel` Space/Game Mode fidelity), and do **not** embed Xbox Cloud Gaming inside `WKWebView` for v1 (WebKit Gamepad API focus fragility, WebRTC/codec quirks, and Microsoft user-agent friction).

### System Overview

```
┌──────────────────────────────────────────────────────────────────────────────┐
│                       PRESENTATION & WINDOWING LAYER                         │
│   (MacGameBarApp — SwiftUI Views hosted inside AppKit NSPanel Controllers)   │
│                                                                              │
│  ┌───────────────────────┐  ┌─────────────────────┐  ┌────────────────────┐  │
│  │ CompactOverlayPanel   │  │ FullScreenHubPanel  │  │ MenuBarStatusItem  │  │
│  │ (NSPanel: translucent │  │ (NSPanel: couch 10ft│  │ & OnboardingSheet  │  │
│  │  floating Game Bar)   │  │  grid + sessions)   │  │ (Permissions UI)   │  │
│  └───────────┬───────────┘  └──────────┬──────────┘  └─────────┬──────────┘  │
├──────────────┴─────────────────────────┴───────────────────────┴─────────────┤
│                     DOMAIN & ORCHESTRATION LAYER (Pure Swift)                │
│                (MacGameBarCore — 100% CI Unit-Testable, No AppKit)           │
│                                                                              │
│  ┌──────────────────┐  ┌────────────────────┐  ┌──────────────────────────┐  │
│  │ AppStateMachine  │◄─┤ FocusNavEngine     │◄─┤ GamepadInputPipeline     │  │
│  │ (OverlayMode ×   │  │ (2D spatial grid,  │  │ (Normalizer, deadzones,  │  │
│  │  ActiveSession)  │  │  zones, repeat)    │  │  Guide/Chord detector)   │  │
│  └────────┬─────────┘  └────────────────────┘  └────────────▲─────────────┘  │
│           │                                                 │                │
│           ▼                                                 │                │
│  ┌────────────────────────────────────┐   ┌─────────────────┴─────────────┐  │
│  │ SessionOrchestrator                │   │ GameLibraryCatalog            │  │
│  │ (Launch / Focus / Switch / Quit)   │   │ (Merged Steam + Xbox items,   │  │
│  │                                    │   │  recents, artwork resolution) │  │
│  └────────┬──────────────────┬────────┘   └──────────▲───────────▲────────┘  │
├───────────┼──────────────────┼───────────────────────┼───────────┼───────────┤
│           │     PROVIDER &   │   SYSTEM ADAPTER      │   LAYER   │           │
│           ▼      (Protocols) ▼   (MacGameBarMacOS)   │           │           │
│  ┌────────────────────┐  ┌────────────────────┐  ┌───┴────────┐ ┌┴────────┐  │
│  │ SteamSessionRunner │  │ XboxSessionRunner  │  │ SteamVDF   │ │ XboxPlay│  │
│  │ (steam:// + PID/   │  │ (Isolated Chromium │  │ Scanner &  │ │ Provider│  │
│  │  bundle/AX tracker)│  │  PWA / Greenlight) │  │ ArtCache   │ │ (Cloud/ │  │
│  └────────┬───────────┘  └─────────┬──────────┘  └─────▲──────┘ │  Remote)│  │
├───────────┴────────────────────────┴───────────────────┴────────┴────────────┤
│                       macOS OS & HARDWARE BOUNDARIES                         │
│                                                                              │
│  ┌─────────────────┐ ┌────────────────┐ ┌─────────────────┐ ┌─────────────┐  │
│  │ GameController  │ │ IOKit HID      │ │ AppKit/CG/AX    │ │ ServiceMgmt │  │
│  │ (GCController)  │ │ (IOHIDManager) │ │ (NSWorkspace,   │ │ (SMAppSvc,  │  │
│  │                 │ │ (Passive tap)  │ │  CGWindowList,  │ │  TCC Perm   │  │
│  │                 │ │                │ │  AXUIElement)   │ │  Manager)   │  │
│  └─────────────────┘ └────────────────┘ └─────────────────┘ └─────────────┘  │
└──────────────────────────────────────────────────────────────────────────────┘
```

### Component Responsibilities

| Component | Responsibility | Typical Implementation | Confidence & Source Class |
|-----------|----------------|------------------------|---------------------------|
| **AgentLifecycleController** | Boots silently as menu-bar accessory (`LSUIElement = true`), manages `SMAppService.mainApp` login item, ensures zero lingering desktop windows when returning to games | `NSApplicationDelegate`, `NSStatusItem`, `SMAppService.mainApp` | **MEDIUM** (seam: `websearch --verified`; primary Apple Developer Docs for `LSUIElement` & `SMAppService`) |
| **PermissionsManager** | Checks & guides one-time user grants for **Input Monitoring** (`IOHIDCheckAccess`/`IOHIDRequestAccess`) and **Accessibility** (`AXIsProcessTrustedWithOptions`), plus onboarding checklist for disabling OS/Steam Guide button hijacks | `IOKit.hid` + `ApplicationServices` + `NSWorkspace` deep-links to System Settings | **MEDIUM** (seam: `websearch --verified`; primary Apple Developer Docs for `IOHIDCheckAccess` & `AXIsProcessTrustedWithOptions`) |
| **GamepadInputAdapter** | Connects physical Xbox controllers (Series X\|S, Xbox One, Elite over BT & USB) via `GCController` (`shouldMonitorBackgroundEvents = true`) plus passive `IOHIDManager` observer for raw Guide/Home button fallback | Dual-source adapter emitting raw normalized snapshots to `MacGameBarCore` | **MEDIUM** (seam: `websearch --verified`; primary Apple Developer Docs for `GCController.shouldMonitorBackgroundEvents` + OSS SDL/IOKit reports) |
| **GamepadInputPipeline** | Pure Swift normalizer: stick deadzones, analog-to-digital D-pad synthesis, repeat-rate curves, Xbox Guide press/hold detector, configurable fallback chord detector (`View + Menu`), neutral-state drain window on focus handoff | Pure Swift state machine in `MacGameBarCore` (deterministic clock injection) | **HIGH** (internal domain design; standard deterministic input-pipeline pattern) |
| **AppStateMachine** | Single source of truth for orthogonal **Overlay Presentation** (`hidden`, `compactBar`, `fullScreenHub`, `onboarding`) and **Active Session** (`idle`, `launching`, `running(Session)`, `terminating`) | Swift `@Observable` / unidirectional reducer in `MacGameBarCore` | **HIGH** (internal domain design; standard unidirectional state management) |
| **FocusNavigationEngine** | 100% controller navigation across overlay tabs, action strips, and full-screen game grids (2D spatial nearest-neighbor + wrap/zone rules, `A` confirm, `B` back/dismiss, `LB/RB` section switch, `Y` quit/context menu) | Pure Swift focus graph in `MacGameBarCore` bound to SwiftUI focus rings | **HIGH** (internal domain design; decoupled from SwiftUI's mouse-centric `@FocusState` quirks) |
| **OverlayPanelController** | Owns the floating Compact Game Bar `NSPanel` and Full-Screen Hub `NSPanel`, controls activation/deactivation without Space switching, manages z-order above full-screen Metal games & Game Mode | AppKit `NSPanel` subclass (`.borderless`, `.fullSizeContentView`, `.canJoinAllSpaces`, `.fullScreenAuxiliary`) + `NSHostingView` | **MEDIUM** (seam: `websearch --verified`; primary Apple docs for `.fullScreenAuxiliary` + Raycast/Spotlight community pattern) |
| **GameLibraryCatalog** | Aggregates playable entries from all `GameProvider`s (Steam installed/recent games, Steam Big Picture, Xbox Cloud Gaming, Xbox Remote Play, pinned favorites) and resolves box art | Actor/service coordinating `SteamGameProvider` & `XboxPlayProvider` | **MEDIUM** (seam: `websearch --verified`; Steam VDF/ACF & librarycache community specs) |
| **SteamIntegration** | Parses `libraryfolders.vdf`, `appmanifest_*.acf`, `localconfig.vdf`; resolves `appcache/librarycache/<AppID>/` hashed assets + CDN fallback; launches via `steam://`; tracks/focuses/quits game processes | Pure Swift VDF parser + `NSWorkspace` / `CGWindowListCopyWindowInfo` / `AXUIElement` | **MEDIUM** (seam: `websearch --verified`; Steam macOS filesystem specs & Apple AppKit/CoreGraphics docs) |
| **XboxPlayModule** | Abstracts Xbox Cloud Gaming (`xbox.com/play`) and Xbox Remote Play (`xbox.com/remoteplay` / xHome) behind `GameProvider` + `SessionRunner`, isolating browser/streaming engine lifecycle | v1: `ChromiumAppModeSessionRunner` (isolated `--user-data-dir` Edge/Chrome `--app --start-fullscreen`); pluggable for Greenlight/xHome | **MEDIUM** (seam: `websearch --verified`; primary Microsoft Xbox Support docs + Greenlight/Better xCloud OSS evidence) |
| **SessionOrchestrator** | Tracks active gaming/streaming sessions (Steam games, Steam Big Picture, Xbox Cloud/Remote Play), handles mid-game overlay summon, session switching, and controller-driven graceful quit + force-terminate escalation | Protocol-backed service coordinating `NSRunningApplication`, child `Process` handles, and `AXUIElement` | **MEDIUM** (seam: `websearch --verified`; Apple `NSRunningApplication` / `AXUIElement` docs; Wine/GPTK edge cases **LOW** pending hardware verification) |

---

## Recommended Project Structure

Use a **Swift Package Manager workspace** hosting pure Swift libraries + a macOS executable/Xcode `.app` wrapper (required for `Info.plist`, `.entitlements`, `SMAppService.mainApp` bundle identity, code signing, and TCC permissions).

```
MacGameBar/
├── Package.swift                              # Multi-target SPM manifest (CI-testable via `swift test`)
├── App/                                       # Xcode app bundle shell (Info.plist, Assets, Entitlements)
│   ├── Info.plist                             # LSUIElement = YES, URL schemes, bundle metadata
│   ├── MacGameBar.entitlements                # Non-sandboxed (com.apple.security.app-sandbox = false)
│   └── MacGameBarApp.swift                    # @main entry, AppDelegate wiring, MenuBarExtra/NSStatusItem
├── Sources/
│   ├── MacGameBarCore/                        # PURE SWIFT — Zero AppKit/IOKit imports (CI headless tests)
│   │   ├── State/
│   │   │   ├── AppState.swift                 # OverlayPresentation × SessionState + active focus target
│   │   │   ├── AppAction.swift                # All intents (controller, system, provider, lifecycle)
│   │   │   └── AppStateMachine.swift          # Deterministic reducer + side-effect commands
│   │   ├── Input/
│   │   │   ├── GamepadSnapshot.swift          # Canonical Xbox controller state (buttons, axes, triggers)
│   │   │   ├── GamepadNormalizer.swift        # Deadzones, stick-to-nav, repeat timers, drain guard
│   │   │   ├── TriggerDetector.swift          # Guide press/hold + configurable fallback chord (View+Menu)
│   │   │   └── NavigationCommand.swift        # Semantic commands: up/down/left/right/confirm/back/tabPrev/tabNext/context
│   │   ├── Navigation/
│   │   │   ├── FocusNode.swift                # Zone/grid item geometry & enabled state
│   │   │   └── FocusNavigationEngine.swift    # Deterministic 2D spatial + zone focus solver
│   │   ├── Domain/
│   │   │   ├── GameItem.swift                 # Unified playable item (SteamGame, SteamBigPicture, XboxCloud, XboxRemote)
│   │   │   ├── GameProvider.swift             # Protocol: discover(), refresh(), resolveArtwork()
│   │   │   ├── SessionHandle.swift            # Active session descriptor (id, provider, pid, bundleID, title)
│   │   │   ├── SessionRunner.swift            # Protocol: launch(), focus(), terminate(), forceTerminate(), observeState()
│   │   │   └── SessionOrchestrator.swift      # Multi-session switching, previous-app restore, quit timeout logic
│   │   └── Steam/
│   │       ├── VDFParser.swift                # Pure Swift recursive-descent Valve KeyValues (VDF/ACF) parser
│   │       ├── SteamManifestParser.swift      # Parses libraryfolders.vdf, appmanifest_*.acf, localconfig.vdf
│   │       └── SteamArtworkLocator.swift      # Resolves new per-AppID hashed subfolders + legacy flat files + CDN URL
│   ├── MacGameBarMacOS/                       # macOS SYSTEM ADAPTERS (AppKit, IOKit, GameController, AX)
│   │   ├── Lifecycle/
│   │   │   ├── LoginItemService.swift         # SMAppService.mainApp wrapper
│   │   │   └── PermissionsService.swift       # IOHIDCheckAccess/RequestAccess + AXIsProcessTrustedWithOptions
│   │   ├── Input/
│   │   │   ├── GCControllerSource.swift       # GCController + shouldMonitorBackgroundEvents = true
│   │   │   ├── IOHIDPassiveSource.swift       # Passive IOHIDManager (non-seizing) for Guide/raw HID fallback
│   │   │   └── DualGamepadAdapter.swift       # Deduplicates GCController + IOHID by vendor/product/locationID
│   │   ├── Windowing/
│   │   │   ├── GameOverlayPanel.swift         # Custom NSPanel (.borderless, .fullScreenAuxiliary, .canJoinAllSpaces)
│   │   │   └── OverlayPanelController.swift   # Manages Compact Bar vs Full-Screen Hub + clean focus handoff
│   │   ├── Providers/
│   │   │   ├── Steam/
│   │   │   │   ├── SteamGameProvider.swift    # FileSystem-backed scanner + FSEvents watcher on steamapps/
│   │   │   │   ├── SteamSessionRunner.swift   # steam:// launcher + 3-tier NSRunningApplication/CGWindowList tracker
│   │   │   │   └── ProcessControlAdapter.swift# NSRunningApplication.activate/terminate/forceTerminate + AX raise
│   │   │   └── Xbox/
│   │   │       ├── XboxPlayProvider.swift     # Exposes Xbox Cloud Gaming & Xbox Remote Play catalog entries
│   │   │       ├── ChromiumAppRunner.swift    # Spawns isolated Edge/Chrome --app --start-fullscreen --user-data-dir
│   │   │       ├── BrowserDetector.swift      # Auto-detects Edge, Chrome, Brave, Chromium on /Applications
│   │   │       └── GreenlightSidecarRunner.swift # Optional runner if user prefers installed Greenlight.app
│   └── MacGameBarUI/                          # SWIFTUI VIEWS (Driven purely by AppState + FocusNavigationEngine)
│       ├── Overlay/
│       │   ├── CompactGameBarView.swift       # Translucent floating Windows-Game-Bar-style command strip + quick cards
│       │   └── ActiveSessionBannerView.swift  # Current running game/stream + Switch / Resume / Quit actions
│       ├── Hub/
│       │   ├── FullScreenHubView.swift        # 10-foot couch UI: Recent Games, Steam Library Grid, Xbox Play, Sessions
│       │   └── GameTileView.swift             # High-contrast focus ring, artwork, badge, scale animation
│       └── Setup/
│           ├── OnboardingWizardView.swift     # Input Monitoring, Accessibility, disable macOS/Steam Guide hijack
│           └── SettingsView.swift             # Chord config, Xbox runner choice, Launch at Login toggle
└── Tests/
    ├── MacGameBarCoreTests/                   # Fast, deterministic CI tests (NO physical controller, NO Steam install)
    │   ├── VDFParserTests.swift               # Fixtures: libraryfolders.vdf, appmanifest_*.acf, escaped strings
    │   ├── SteamArtworkLocatorTests.swift     # Fixtures: hashed subfolder layout vs legacy flat layout
    │   ├── GamepadPipelineTests.swift         # Deadzones, Guide hold vs tap, View+Menu chord, drain window
    │   ├── FocusNavigationEngineTests.swift   # 2D grid wrapping, zone jumps, empty states
    │   └── SessionOrchestratorTests.swift     # Fake SessionRunners: launch, switch, graceful->force quit escalation
    └── MacGameBarMacOSTests/                  # Integration tests gated for macOS runners (NSPanel config, BrowserDetector)
```

### Structure Rationale

- **`MacGameBarCore/` (Zero Apple UI/Hardware Dependencies):** The maintainer scaffolds from Windows and targets GitHub Actions macOS CI runners that have **no physical Xbox controller**, **no Steam installation**, and **no TCC Accessibility grants**. Keeping 100% of VDF parsing, gamepad normalization, chord detection, focus grid math, and session state machines in pure Swift with protocol-injected clocks/filesystems/runners guarantees fast, deterministic CI verification on every commit.
- **`MacGameBarMacOS/` (Thin OS Adapter Boundary):** Isolates fragile macOS APIs (`IOHIDManager`, `GCController`, `NSPanel`, `AXUIElement`, `CGWindowListCopyWindowInfo`, `Process`) behind narrow protocols defined in `MacGameBarCore`. If macOS 27+ changes a GameController or WindowServer behavior, fixes stay localized inside a single adapter file.
- **`MacGameBarUI/` (Dumb, Focus-Driven Views):** SwiftUI's native `@FocusState` on macOS was built for keyboard Tab navigation and breaks unpredictably inside borderless `NSPanel` overlays. Driving highlight/selection exclusively from `MacGameBarCore`'s `FocusNavigationEngine` guarantees rock-solid 100% gamepad UX.

---

## Architectural Patterns

### Pattern 1: The Raycast/Spotlight Activation Pattern (Solving Full-Screen Overlay + Zero Ghost Inputs Simultaneously)

**What:** A critical paradox exists on macOS for controller overlays:
- If an overlay uses `NSPanel` with `.nonactivatingPanel` + `orderFrontRegardless()`, the overlay renders over a full-screen game **without** stealing application focus — which means **the game stays the frontmost active app and continues receiving `GCController` inputs**, causing ghost inputs (firing weapons / navigating game pause menus while moving inside MacGameBar).
- Conversely, if a normal Dock app calls `NSApp.activate(ignoringOtherApps: true)` while a game is in a macOS Full-Screen Space, **macOS yanks the user out of the full-screen Space** back to the desktop Space where the app's normal windows live.
- Meanwhile, trying to block ghost inputs by seizing the controller via `IOHIDDeviceOpen(..., kIOHIDOptionsTypeSeizeDevice)` **conflicts with Apple's `gamecontrollerd` daemon**, causing race conditions, controller-disconnect dialogs in games, and crash hazards on Bluetooth disconnect (**MEDIUM**; seam: `websearch --verified`; primary Apple IOKit/GameController docs + SDL issue reports).

**The Solution:** Combine four exact AppKit properties so MacGameBar **can** activate cleanly *inside* the active full-screen Space without Space-switching (the same pattern proven by Spotlight, Alfred, and Raycast — **MEDIUM**; seam: `websearch --verified`; Apple `.fullScreenAuxiliary` docs + community implementations):

1. Set `LSUIElement = YES` in `Info.plist` (`NSApp.setActivationPolicy(.accessory)`).
2. Ensure **zero regular desktop `NSWindow` instances are open/visible** during gameplay (Settings/Onboarding windows must close before dismissing the overlay).
3. Present both the Compact Game Bar and Full-Screen Hub inside `NSPanel` subclasses configured with:
   - `styleMask: [.borderless, .fullSizeContentView]` (do **not** use `.nonactivatingPanel` while the overlay is open for controller interaction; only use `.nonactivatingPanel` if showing a passive non-interactive toast).
   - `collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]`
   - `level = .statusBar` (escalatable to `NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.screenSaverWindow)))` if a specific Metal full-screen game draws above `.statusBar`).
4. **On Overlay Summon:**
   - Capture `previousFrontmostApp = NSWorkspace.shared.frontmostApplication` (excluding MacGameBar itself).
   - Engage a short **input drain guard** (`~120ms` or wait-for-neutral on trigger buttons) so the Guide/chord release never triggers an accidental `A`/`B` action.
   - Call `panel.makeKeyAndOrderFront(nil)` + `NSApp.activate(ignoringOtherApps: true)`.
   - **Result:** MacGameBar becomes the active foreground app **on top of the full-screen Space without switching Spaces**. Because `GCController.shouldMonitorBackgroundEvents` defaults to `false` on macOS 11.3+ (**MEDIUM**; seam: `websearch --verified`; primary Apple Developer Docs), the underlying game, Steam Big Picture, or Chromium Xbox stream **immediately stops receiving `GCController` / HTML5 Gamepad API inputs** — zero ghost inputs, zero `IOHID` seizing crashes!
5. **On Overlay Dismiss (Resume Game):**
   - Wait for `B`/Guide release (drain guard) so the dismiss press never leaks to the game.
   - Call `panel.orderOut(nil)`.
   - Call `previousFrontmostApp?.activate(options: .activateIgnoringOtherApps)`.
   - `GamepadInputPipeline` transitions back to **Passive Trigger-Only Mode** (ignoring sticks/face buttons, watching *only* for Guide or fallback chord).

**Trade-offs:**
- *Pro:* Cleanly solves both Space preservation and ghost-input suppression for 95%+ of macOS games, Metal apps, Steam Big Picture, and Chromium/WebRTC streams using supported Apple APIs.
- *Con / Known Edge Case:* A minority of third-party games/emulators that explicitly set `GCController.shouldMonitorBackgroundEvents = true` or poll raw `IOHIDManager` continuously even when unfocused may still observe inputs while the overlay is open (**LOW** — hardware validation required on target Steam/Wine/GPTK titles). Mitigation: document this clearly and expose an optional "Send Pause (`Esc`/Start) before opening overlay" or per-app setting in v1.1 if testing reveals affected games.

**Example:**
```swift
import AppKit

final class GameOverlayPanel: NSPanel {
    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        hidesOnDeactivate = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .statusBar // Escalatable to .screenSaver via user setting
        collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle
        ]
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
```

---

### Pattern 2: Dual-Source Controller Pipeline with Deterministic Guide & Fallback Chord Detection

**What:** Never rely solely on `IOHIDManager` (breaks/duplicates Apple's macOS 14+ synthetic HID emulation layer and requires Input Monitoring before basic navigation even works) and never rely solely on the Xbox Guide button (macOS captures Guide for Launchpad/Apple Games app by default, and Steam captures Guide when "Guide Button Focuses Steam" is enabled — **MEDIUM**; seam: `websearch --verified`; Apple GameController docs + Steam/macOS community reports).

**When to use:** Always — this is the heart of MacGameBar's reliability.

**Architecture:**
1. **Primary Source (`GCControllerSource`):** Sets `GCController.shouldMonitorBackgroundEvents = true` at launch. Handles Xbox Series X|S, Xbox One S/X, and Xbox Elite Series 2 over both Bluetooth and USB via Apple's unified `GCExtendedGamepad` profile (consistent D-pad, thumbsticks, triggers, bumpers, `buttonA/B/X/Y`, `buttonMenu`, `buttonOptions`, `buttonHome`).
2. **Secondary Passive Source (`IOHIDPassiveSource`):** Opens `IOHIDManager` with `kIOHIDOptionsTypeNone` (**never** `kIOHIDOptionsTypeSeizeDevice`) when Input Monitoring permission is granted. Specifically listens for Consumer Page (`0x0C`) `AC Home` (`0x0223`) / `System Main Menu` (`0x0085`) and Xbox Guide vendor reports in case macOS suppresses `GCExtendedGamepad.buttonHome` in background mode.
3. **Deduplicator (`DualGamepadAdapter`):** Coalesces `GCController` + `IOHID` Guide events within a `50ms` debounce window so a single physical press never toggles the overlay open and immediately shut.
4. **Trigger Detector (`TriggerDetector` in `MacGameBarCore`):**
   - Primary trigger: Xbox Guide (`buttonHome` or HID `0x0223`) short press (`< 400ms`) toggles Compact Game Bar; long hold (`>= 500ms`) opens Full-Screen Hub directly (or Quick Quit prompt when in-game).
   - **Mandatory Configurable Fallback Chord:** Default `View (Options) + Menu` held simultaneously for `250ms` (or `LB + RB + View`). Works 100% via `GCController` even if macOS or Steam steals the Guide button!
   - **Onboarding Guide-Button Liberation:** First-run wizard guides the user through: (a) *System Settings > Bluetooth > [Xbox Controller] (i) / Game Controllers* -> disable Home button shortcut, and (b) *Steam > Settings > Controller* -> disable "Guide button focuses Steam".

**Trade-offs:**
- *Pro:* Works out of the box even before the user disables macOS/Steam Guide bindings (via fallback chord), and gives zero-latency Guide button summoning once configured.
- *Con:* Passive `IOHIDManager` requires the macOS **Input Monitoring** TCC permission; therefore `GCControllerSource` must remain fully functional even when Input Monitoring is not yet granted (graceful degradation).

---

### Pattern 3: Pluggable `GameProvider` & `SessionRunner` Boundary (Decoupling Xbox Play & Steam)

**What:** Treat every launchable experience — Xbox Cloud Gaming, Xbox Remote Play, Steam Big Picture, and individual installed Steam games — as a uniform `GameItem` backed by a `GameProvider` (discovery + metadata) and a `SessionRunner` (launch + focus + health + quit).

**Why this matters specifically for Xbox Play on macOS:**
Microsoft shifted both **Xbox Cloud Gaming** (`https://www.xbox.com/play`) and **Xbox Remote Play** (`https://www.xbox.com/remoteplay`) to first-class browser web apps on macOS (**MEDIUM**; seam: `websearch --verified`; primary Microsoft Xbox Support docs). Meanwhile, embedding `WKWebView` inside Swift hits severe `navigator.getGamepads()` focus/gesture issues, WebKit WebRTC/codec inconsistencies, and Microsoft browser-sniffing blocks (**MEDIUM**; seam: `websearch --verified`; WebKit/developer reports + Microsoft supported-browser docs).

Using a strict `SessionRunner` protocol gives MacGameBar a **clean two-tier Xbox Play architecture**:

1. **v1 Default Runner — `ChromiumAppModeSessionRunner`:**
   - Auto-detects an installed Chromium-based browser on macOS (preference order: **Microsoft Edge** -> **Google Chrome** -> **Brave** -> **Chromium**, configurable in Settings).
   - Spawns an **isolated, chromeless full-screen app instance** via `Foundation.Process`:
     ```text
     /Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge \
       --app=https://www.xbox.com/play \ # or https://www.xbox.com/remoteplay
       --start-fullscreen \
       --user-data-dir="$HOME/Library/Application Support/MacGameBar/XboxChromiumProfile" \
       --disable-features=TranslateUI \
       --no-first-run
     ```
   - **Why this wins for v1:**
     - Zero 250 MB+ bundled Electron/CEF binary bloat in MacGameBar's open-source repo & binary.
     - 100% native Blink WebRTC, VideoToolbox hardware decode on Apple Silicon, and W3C Gamepad API + rumble parity with officially supported Microsoft Edge/Chrome.
     - `--user-data-dir` isolates cookies/Microsoft OAuth login so signing into Xbox once persists across reboots without clashing with the user's daily browser profile — AND lets power users optionally install the open-source **Better xCloud** extension inside that isolated profile for 1080p/Clarity Boost/codec tuning (**MEDIUM**; seam: `websearch --verified`; Better xCloud & Chrome/Edge kiosk docs).
     - Because MacGameBar spawns the isolated browser instance directly as a tracked process with its own `--user-data-dir`, `SessionOrchestrator` holds its exact `PID` / `NSRunningApplication` to **switch to it, detect when it exits, or cleanly quit it with the controller** without closing the user's normal browser windows!
2. **Pluggable Future/Optional Runners (Zero Architectural Rewrite):**
   - `GreenlightSidecarRunner`: If the user has open-source **Greenlight** (`unknownskl/greenlight`, Apple Silicon native `.app`) installed, MacGameBar can launch/focus/quit Greenlight as an alternative Xbox Cloud/Remote Play runner via the exact same `SessionRunner` protocol (**MEDIUM**; seam: `websearch --verified`; Greenlight GitHub repo).
   - `NativeWebRTCXboxRunner` (v2+ optional): If the community later builds a pure Swift/Metal `xbox-xcloud-player` / xHome protocol client, it slots behind `SessionRunner` without modifying UI, Input, or Session Management.

**Example Protocol Contract:**
```swift
public protocol SessionRunner: Sendable {
    var providerID: GameProviderID { get }
    func launch(_ item: GameItem) async throws -> SessionHandle
    func focus(_ session: SessionHandle) async throws
    func isRunning(_ session: SessionHandle) async -> Bool
    func terminate(_ session: SessionHandle) async throws       // Graceful quit
    func forceTerminate(_ session: SessionHandle) async throws  // Controller-confirmed kill
}
```

---

### Pattern 4: Three-Tier Steam Process Attribution & Controller-Driven Session Lifecycle

**What:** Launching a Steam game via `steam://rungameid/<AppID>` is asynchronous and indirect — `NSWorkspace.shared.open` hands the URL to the Steam client, which updates/validates the game and then spawns a *separate* child process (a native `.app` bundle inside `steamapps/common/<installdir>/`, or a Wine/CrossOver/Whisky/Game Porting Toolkit wrapper process). Therefore, MacGameBar cannot rely on a single PID returned at launch time.

**Architecture (`SteamSessionRunner` + `SessionOrchestrator`):**
1. **Pre-Launch Snapshot:** Record the currently running `NSRunningApplication` PIDs and on-screen `CGWindowID`s, plus resolve the expected install path `<libraryRoot>/steamapps/common/<installdir>/` from `appmanifest_<AppID>.acf`.
2. **Tier 1 Attribution (Bundle Path Match — Primary, Native macOS Steam Games):** Subscribe to `NSWorkspace.didLaunchApplicationNotification` (for up to 30s post-launch) and scan `NSWorkspace.shared.runningApplications` for any app whose `bundleURL` or `executableURL` resides under `<libraryRoot>/steamapps/common/<installdir>/` (**MEDIUM**; seam: `websearch --verified`; Apple `NSRunningApplication` docs + Steam macOS directory layout).
3. **Tier 2 Attribution (New Full-Screen / Foreground App Delta):** If Tier 1 does not match within 5 seconds (e.g., game launches via a separate launcher binary or Wine/CrossOver wrapper), inspect newly launched `.regular` activation-policy apps (`NSWorkspace.didActivateApplicationNotification`) that were not in the pre-launch snapshot and are not Steam itself.
4. **Tier 3 Attribution (CoreGraphics Window Fallback):** Query `CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)` to locate the owning PID of a newly appeared full-screen / large window (**MEDIUM**; seam: `websearch --verified`; Apple CoreGraphics docs).
5. **Controller-Driven Quit Escalation (Zero Keyboard/Mouse):**
   - User presses `Y` (or selects **Quit Session**) in the Game Bar overlay -> Confirmation prompt (`A` Quit / `B` Cancel).
   - Step 1: Call `runningApp.terminate()` (sends standard Apple Event `kAEQuitApplication` so the game saves cleanly).
   - Step 2: Poll `runningApp.isTerminated` for `5.0` seconds.
   - Step 3: If the game ignores graceful quit (common with full-screen SDL/Metal games or stuck Wine processes), surface a controller prompt: **"Game isn't responding — Press A to Force Quit / B to Wait"** -> invokes `runningApp.forceTerminate()` (`SIGKILL`).
   - Step 4: Upon termination, automatically transition `AppStateMachine` to `OverlayPresentation.fullScreenHub` or `compactBar` so the user is never stranded on an empty macOS desktop without a mouse!

---

## Data Flow

### 1. Controller Input Routing & State Flow (Overlay Hidden vs. Active)

```
Physical Xbox Controller (BT / USB)
   │
   ├──────────────────────────┐
   ▼                          ▼
[GCControllerSource]    [IOHIDPassiveSource]
(shouldMonitorBG=true)  (kIOHIDOptionsTypeNone; Guide fallback)
   │                          │
   └────────────┬─────────────┘
                ▼
       [DualGamepadAdapter]  (Deduplicate by device + 50ms Guide debounce)
                │
                ▼  GamepadSnapshot (immutable value type)
     [GamepadInputPipeline]  (Deadzones, stick->dpad, repeat timer, drain guard)
                │
                ├─── IF Overlay == .hidden ──────────────────────────────────┐
                │    • Pass ONLY to [TriggerDetector]                        │
                │      (Guide tap/hold OR fallback chord View+Menu)          │
                │    • ALL other buttons/sticks DROPPED by MacGameBar        │
                │    • Active Game / Steam / Xbox stream is frontmost app    │
                │      → Receives 100% native controller input undisturbed   │
                │                                                            │
                │    [Trigger Fired] ──► AppAction.summonOverlay             │
                │        │                                                   │
                │        ▼                                                   │
                │    [OverlayPanelController]                                │
                │      1. Save previousFrontmostApp                          │
                │      2. Arm input drain guard (ignore release of trigger)  │
                │      3. Show NSPanel (.fullScreenAuxiliary, .statusBar)    │
                │      4. NSApp.activate(ignoringOtherApps: true)            │
                │         → Takes active focus ON SAME FULLSCREEN SPACE      │
                │         → Underlying GCController/Web game stops receiving │
                │           inputs (NO ghost inputs!)                        │
                │                                                            │
                └─── IF Overlay == .compactBar | .fullScreenHub ─────────────┘
                     • Route to [FocusNavigationEngine] → NavigationCommand
                     • Dispatch AppAction → [AppStateMachine]
                     • SwiftUI Overlay / Hub re-renders from AppState
                     • On Dismiss / Resume:
                         1. Arm drain guard (wait for B/Guide release)
                         2. panel.orderOut(nil)
                         3. previousFrontmostApp.activate()
```

### 2. Orthogonal Application State Machine

Modeling **Overlay Presentation** and **Active Session Lifecycle** as two orthogonal sub-states inside `AppState` avoids an explosion of tangled boolean flags:

```
OVERLAY PRESENTATION STATE:
  ┌──────────┐  Guide Tap / Chord   ┌──────────────┐  Expand (X / Tile)   ┌────────────────┐
  │  Hidden  │─────────────────────►│  CompactBar  │─────────────────────►│ FullScreenHub  │
  │ (Passive)│◄─────────────────────│ (Floating    │◄─────────────────────│ (10-ft Library │
  └────▲─────┘  B / Guide / Resume  │  NSPanel)    │  B (Collapse)        │  & Sessions)   │
       │                            └──────┬───────┘                      └───────┬────────┘
       │                                   │                                      │
       │         Auto-hide on Launch       │         Auto-hide on Launch          │
       └───────────────────────────────────┴──────────────────────────────────────┘
  (Special gate: OnboardingWizard shown on first run if permissions missing; exits to CompactBar)

ACTIVE SESSION STATE (Orthogonal):
  ┌────────┐   Launch(item)   ┌───────────┐  Process Attributed   ┌──────────────────────┐
  │  Idle  │─────────────────►│ Launching │──────────────────────►│ Active(SessionHandle)│
  └────▲───┘                  │ (timeout) │                       │ • .steamGame(appID)  │
       │                      └─────┬─────┘                       │ • .steamBigPicture   │
       │                            │ Failed/Cancelled            │ • .xboxCloud         │
       │                            ▼                             │ • .xboxRemotePlay    │
       │                      ┌───────────┐                       └──────────┬───────────┘
       │  Terminated          │   Error   │                                  │ Quit Action
       │  (Auto-show Hub)     │  (Toast)  │                                  ▼
       └──────────────────────┴───────────┴───────────────────────┌──────────────────────┐
                                                                  │ Terminating          │
                                                                  │ (Graceful -> Force)  │
                                                                  └──────────────────────┘
```

### 3. Game Library & Artwork Data Flow

```
~/Library/Application Support/Steam/
  ├── steamapps/libraryfolders.vdf ──► [VDFParser] ──► All Library Roots (incl. /Volumes/*)
  │     └── steamapps/appmanifest_*.acf ──► Filter StateFlags (installed) & skip tools/redists
  ├── userdata/<SteamID3>/config/localconfig.vdf ──► Merge LastPlayed timestamps
  └── appcache/librarycache/
        ├── <AppID>/<hash>*.jpg (2024/2025+ subfolder layout) ──┐
        ├── <AppID>_library_600x900.jpg (legacy flat layout) ───┼─► [SteamArtworkLocator]
        └── Miss? ──► Steam CDN async fetch + local disk cache ─┘        │
                                                                         ▼
[XboxPlayProvider] (Xbox Cloud Gaming, Xbox Remote Play) ──────► [GameLibraryCatalog]
[SteamBigPicture entry] ───────────────────────────────────────►   (Sorted: Active -> Recent -> Alpha)
                                                                         │
                                                                         ▼
                                                                   [AppState.catalog]
```

*(Note on Steam `librarycache` migration: Steam transitioned `appcache/librarycache/` from flat `[AppID]_library_600x900.jpg` files to per-AppID subfolders `appcache/librarycache/<AppID>/<hashed_filename>.jpg` — **MEDIUM**; seam: `websearch --verified`; Steam/OSS launcher issue trackers. `SteamArtworkLocator` must inspect per-AppID subfolders by aspect ratio/filename tokens first, fall back to legacy flat names, and finally fall back to Valve's public CDN cached under `~/Library/Caches/MacGameBar/Artwork/`.)*

---

## Scaling Considerations (Desktop Performance & Responsiveness Budgets)

Unlike a SaaS backend, a macOS couch-gaming agent scales along **idle resource footprint**, **library size**, and **latency during active Metal/WebRTC gaming**:

| Dimension | Small Setup (5–20 games) | Heavy Library (200–1,000+ Steam games) | Architectural Safeguard |
|-----------|--------------------------|----------------------------------------|-------------------------|
| **Idle Background Footprint** | < 30 MB RAM, < 0.5% CPU | Must stay < 40 MB RAM, < 0.5% CPU while hidden | Keep `GameOverlayPanel` SwiftUI view hierarchy lightweight/unmounted or paused when `Overlay == .hidden`; zero polling timers when hidden (`GCController` callbacks are event-driven). |
| **Steam VDF/ACF Scanning** | < 10 ms | `localconfig.vdf` can exceed 5–20 MB | Parse VDF/ACF on a background Swift `Task.detached` / actor; cache parsed catalog to disk and re-scan incrementally via `FSEvents` on `steamapps/` only. |
| **Artwork Decoding & Memory** | Instant | 500 full-res PNG/JPGs will spike RAM & drop overlay FPS | Use `LazyVGrid` in `FullScreenHubView` + `CGImageSourceCreateThumbnailAtIndex` downsampling to exact tile pixel size + bounded `NSCache` (e.g., 100 MB cap). |
| **Game Mode Frame-Pacing Impact** | Negligible | Heavy blur/animation over 120Hz Metal games can stutter | Keep Compact Bar translucent material simple (`NSVisualEffectView.Material.hudWindow`), avoid continuous shaders/animations while hidden, immediately `orderOut(nil)` panel on dismiss. |

### Performance Priorities

1. **First bottleneck:** Decoding un-downsampled Steam `librarycache` hero/grid images inside SwiftUI when expanding the Full-Screen Hub -> fix from day one with `CGImageSource` thumbnail downsampling + bounded `NSCache`.
2. **Second bottleneck:** Repeatedly parsing multi-megabyte `localconfig.vdf` on overlay summon -> fix by parsing asynchronously at boot + `FSEvents` change notification, keeping an in-memory `GameLibraryCatalog` snapshot ready for `< 16ms` overlay summon.

---

## Anti-Patterns

### Anti-Pattern 1: Calling `IOHIDDeviceOpen(..., kIOHIDOptionsTypeSeizeDevice)` Alongside `GCController`

**What people do:** Attempt to block ghost controller inputs to underlying games by seizing the Xbox controller exclusively via `IOHIDManager` whenever the overlay opens.
**Why it's wrong:** Seizing an Xbox controller while Apple's `gamecontrollerd` and `GCController` manage the same physical hardware causes race conditions, triggers "Controller Disconnected" modals inside running games, and can cause assertion crashes if the Bluetooth controller sleeps or disconnects while seized (**MEDIUM**; seam: `websearch --verified`; Apple IOKit docs + SDL macOS crash reports).
**Do this instead:** Keep `IOHIDManager` strictly passive (`kIOHIDOptionsTypeNone`) for Guide-button fallback only, and rely on `LSUIElement` + `.fullScreenAuxiliary` `NSPanel` activation (`NSApp.activate(ignoringOtherApps: true)`) to cleanly take foreground `GCController` focus on the same full-screen Space without Space switching.

### Anti-Pattern 2: Using `.nonactivatingPanel` for an Interactive Gamepad Overlay

**What people do:** Copy standard HUD tutorials that set `.nonactivatingPanel` + `orderFrontRegardless()` so the overlay floats over full-screen games without activating.
**Why it's wrong:** `.nonactivatingPanel` keeps the underlying game as the active foreground macOS application, so **every D-pad and A-button press inside MacGameBar is simultaneously processed by the game behind it** (shooting, unpausing, buying items).
**Do this instead:** Use `.nonactivatingPanel` *only* for passive, non-interactive notifications/toasts. When the user actively summons the interactive Game Bar or Full-Screen Hub, activate the `.accessory` (`LSUIElement`) app via `NSApp.activate(ignoringOtherApps: true)` + `panel.makeKeyAndOrderFront(nil)` with zero desktop windows open, then restore `previousFrontmostApp` on dismiss.

### Anti-Pattern 3: Embedding `WKWebView` for Xbox Cloud Gaming / Remote Play

**What people do:** Wrap `https://www.xbox.com/play` inside a Swift `WKWebView` to make the app appear "100% native" without Chromium.
**Why it's wrong:** `WKWebView` on macOS has notorious `navigator.getGamepads()` first-responder/wake issues, WebKit WebRTC/codec quirks, rumble limitations, and Microsoft browser-detection blocks — turning the core Xbox Play feature into an endless maintenance sink (**MEDIUM**; seam: `websearch --verified`; WebKit/developer reports + Microsoft Edge/Chrome support matrix).
**Do this instead:** Isolate Xbox Play behind `SessionRunner` and default v1 to launching an isolated, chromeless Chromium/Edge app-mode container (`--app`, `--start-fullscreen`, dedicated `--user-data-dir`) targeting `xbox.com/play` and `xbox.com/remoteplay` (with optional Better xCloud / Greenlight support).

### Anti-Pattern 4: Relying Exclusively on the Xbox Guide Button Without a Fallback Chord

**What people do:** Hard-code overlay summon exclusively to `GCExtendedGamepad.buttonHome`.
**Why it's wrong:** Modern macOS binds the Xbox Guide button to Launchpad / Apple's Games app by default, and Steam intercepts Guide when "Guide button focuses Steam" is active (**MEDIUM**; seam: `websearch --verified`; Apple Support + Steam Controller docs). Users who haven't disabled both OS and Steam overrides think MacGameBar is broken.
**Do this instead:** Support **both** Xbox Guide detection (via `GCController.buttonHome` + passive `IOHIDManager` Consumer `0x0223`) **and** a zero-conflict configurable fallback chord (`View + Menu` held `250ms`) from Day 1, paired with a guided first-run checklist to disable OS/Steam Guide hijacks.

### Anti-Pattern 5: Hard-Coding Legacy Flat `librarycache/<AppID>_library_600x900.jpg` Paths

**What people do:** Assume Steam still saves box art as flat files in `~/Library/Application Support/Steam/appcache/librarycache/<AppID>_library_600x900.jpg`.
**Why it's wrong:** Steam migrated `librarycache` to per-AppID subfolders containing hashed filenames (`appcache/librarycache/<AppID>/<hash>*.jpg`), breaking legacy flat-path lookups (**MEDIUM**; seam: `websearch --verified`; Steam/OSS launcher reports).
**Do this instead:** Implement a 3-step `SteamArtworkLocator`: (1) inspect `appcache/librarycache/<AppID>/` subfolders, (2) check legacy flat filename, (3) fall back to Steam CDN with local disk caching.

### Anti-Pattern 6: Leaving Regular Desktop Windows Open in an `LSUIElement` Overlay App

**What people do:** Leave a Settings or Onboarding `NSWindow` minimized or sitting on Desktop Space 1 while the user plays a full-screen game on Space 2.
**Why it's wrong:** When the user summons the Game Bar over a full-screen Space and MacGameBar calls `NSApp.activate(ignoringOtherApps: true)`, macOS sees a normal window on Desktop Space 1 and **yanks the user out of the full-screen game Space** (**MEDIUM**; seam: `websearch --verified`; Apple Spaces & AppKit docs).
**Do this instead:** Enforce an invariant in `OverlayPanelController`: before returning to `OverlayPresentation.hidden`, any standard settings/onboarding `NSWindow` is closed (`close()`), leaving *only* `.fullScreenAuxiliary` `NSPanel` windows alive in the process.

---

## Integration Points

### External Services & Local Systems

| System / Service | Integration Pattern | Gotchas | Confidence & Source Class |
|------------------|---------------------|---------|---------------------------|
| **macOS GameController (`GCController`)** | Event-driven `GCControllerDidConnect` + `shouldMonitorBackgroundEvents = true` | Defaults to `false` on macOS 11.3+; must set `true` early in `applicationDidFinishLaunching` | **MEDIUM** (seam: `websearch --verified`; primary Apple Developer Docs) |
| **macOS IOKit HID (`IOHIDManager`)** | Passive observer (`kIOHIDOptionsTypeNone`) for raw Xbox Guide (`0x0C`/`0x0223`) | Requires Input Monitoring TCC permission (`IOHIDRequestAccess`); macOS 14+ adds synthetic HID devices alongside raw devices — deduplicate carefully | **MEDIUM** (seam: `websearch --verified`; primary Apple Developer Docs + OSS HID notes) |
| **macOS AppKit / Spaces / Game Mode** | `LSUIElement = true`, `NSPanel` with `.canJoinAllSpaces`, `.fullScreenAuxiliary`, `.statusBar` / `.screenSaver` | Never leave non-auxiliary desktop windows open; validate z-order over Metal Exclusive Full-Screen & Game Mode on physical Mac mini (macOS 27) | **MEDIUM** for APIs; **LOW** for macOS 27 Game Mode quirks (hardware validation required) |
| **macOS ServiceManagement & TCC** | `SMAppService.mainApp.register()`, `AXIsProcessTrustedWithOptions`, `IOHIDCheckAccess` | App **must be non-sandboxed** (`app-sandbox = false`); unsigned/ad-hoc builds reset TCC grants when re-signed with a different CDHash — use a stable local dev signing identity or Developer ID | **MEDIUM** (seam: `websearch --verified`; primary Apple Developer Docs) |
| **Steam Local Client (macOS)** | Read `~/Library/Application Support/Steam/` VDF/ACF + `steam://open/bigpicture` + `steam://rungameid/<id>` | Handle multiple library volumes (`/Volumes/*`), filter non-game depots (`StateFlags`, Steamworks Redistributables), and attribute child processes asynchronously (including Wine/CrossOver/GPTK) | **MEDIUM** for native Steam; **LOW** for Wine/GPTK process matching (hardware validation required) |
| **Xbox Cloud Gaming & Remote Play** | Isolated Chromium/Edge `--app` (`xbox.com/play`, `xbox.com/remoteplay`) with dedicated `--user-data-dir` (or optional Greenlight `.app` runner) | Browser requires a gamepad button press inside the focused window to wake `navigator.getGamepads()`; ensure the runner window is frontmost & focused upon launch; support user-installed Better xCloud in isolated profile | **MEDIUM** (seam: `websearch --verified`; primary Microsoft Xbox Support Docs + Chromium kiosk/PWA docs) |

### Internal Boundaries

| Boundary | Communication | Notes |
|----------|---------------|-------|
| `MacGameBarMacOS` -> `MacGameBarCore` | AsyncStream / callback emitting immutable `GamepadSnapshot` & `SystemEvent` values | Zero AppKit/IOKit types cross into `MacGameBarCore`; enables headless `swift test` CI |
| `MacGameBarCore` -> `MacGameBarUI` | `@MainActor` observable `AppState` projection (including `focusedNodeID`) | UI never mutates domain state directly; sends `AppAction` back to `AppStateMachine` |
| `MacGameBarCore` -> `OverlayPanelController` | Explicit `OverlayCommand` effects (`showCompact`, `showFullScreen`, `hideAndRestore(pid)`) | Keeps focus-handoff & drain-guard sequencing deterministic and testable |
| `SessionOrchestrator` <-> `SessionRunner` | `async throws` protocol (`SteamSessionRunner`, `ChromiumAppRunner`, `GreenlightSidecarRunner`) | Adding a new launcher (e.g. Epic/Heroic, RetroArch, native xHome) requires zero changes to Core/UI |

---

## Suggested Build Order & Testability Boundaries

This vertical-slice order is structured so **every phase yields a runnable, verifiable vertical slice** and de-risks the two highest macOS architectural hazards (Guide/Input routing and Full-Screen `NSPanel` overlay without ghost inputs) **first**, before building library scanners or streaming runners.

### Recommended Phase / Vertical-Slice Build Order

1. **Slice 1 — Core Foundation & CI Test Harness (`MacGameBarCore` + `MacGameBarApp` Skeleton)**
   - *Build:* SPM multi-target workspace (`MacGameBarCore`, `MacGameBarMacOS`, `MacGameBarUI`, `MacGameBarApp`), `LSUIElement` menu-bar agent, `SMAppService.mainApp` Login Item toggle, `PermissionsService` (Input Monitoring + Accessibility status & onboarding prompt), `AppStateMachine` + `FocusNavigationEngine` + `GamepadInputPipeline` with 100% unit tests in CI.
   - *Why first:* Establishes the strict `Core` vs `MacOS` testability boundary immediately so every subsequent feature ships with hardware-free CI tests.

2. **Slice 2 — Controller Input Pipeline + Floating Translucent Overlay Spike (De-Risking Phase)**
   - *Build:* `GCControllerSource` (`shouldMonitorBackgroundEvents = true`), passive `IOHIDPassiveSource` (Guide fallback), `TriggerDetector` (Guide + `View+Menu` fallback chord), `GameOverlayPanel` (`.canJoinAllSpaces`, `.fullScreenAuxiliary`, `.statusBar`), Raycast/Spotlight activation & `previousFrontmostApp` restoration, drain guard, and minimal Compact Game Bar SwiftUI view navigable 100% with Xbox controller.
   - *Why second:* Proves the hardest macOS technical risks on the physical Apple Silicon Mac mini (macOS 27) early: summoning over native full-screen apps/Metal games without Space switching, zero ghost inputs, and reliable Guide/chord triggering alongside macOS & Steam.

3. **Slice 3 — Steam Library Discovery, Artwork & Launching**
   - *Build:* Pure Swift `VDFParser`, `SteamManifestParser` (`libraryfolders.vdf`, `appmanifest_*.acf`, `localconfig.vdf` `LastPlayed`), `SteamArtworkLocator` (hashed subfolder + legacy + CDN cache), `SteamGameProvider`, Steam Big Picture one-press launcher (`steam://open/bigpicture`), and installed/recent game direct launcher (`steam://rungameid/<id>`).
   - *Why third:* Pure Swift parsing/artwork logic is fast to verify on CI with captured real-world VDF fixtures, immediately giving the overlay real content to browse and launch.

4. **Slice 4 — Expandable Full-Screen Hub & 10-Foot Couch Navigation**
   - *Build:* `FullScreenHubView` inside full-frame translucent `NSPanel`, smooth Compact Bar <-> Full-Screen Hub expansion/collapse via controller, 2D spatial grid navigation across Recent Games, Installed Steam Library, Steam Big Picture, and Xbox Play tiles, with `CGImageSource` thumbnail downsampling.
   - *Why fourth:* Once real Steam library items exist (Slice 3), the Full-Screen Hub can be tuned with realistic grid sizes, scrolling, and focus-ring ergonomics.

5. **Slice 5 — Xbox Play Module (Cloud Gaming & Remote Play Runners)**
   - *Build:* `XboxPlayProvider` + `ChromiumAppModeSessionRunner` launching isolated `--user-data-dir` Edge/Chrome full-screen chromeless windows for `xbox.com/play` and `xbox.com/remoteplay`, `BrowserDetector`, first-time Microsoft sign-in flow, optional `GreenlightSidecarRunner` detection/integration, and verified gamepad handoff into the streaming window.
   - *Why fifth:* Cleanly plugs into the established `GameProvider` / `SessionRunner` boundary; benefits from having the overlay, focus-handoff, and session tracking patterns already proven.

6. **Slice 6 — Full Session Lifecycle Management & Polish (Zero-Keyboard/Mouse Loop)**
   - *Build:* 3-tier Steam game process attribution (`NSRunningApplication` bundle path -> activation delta -> `CGWindowListCopyWindowInfo`), `ActiveSessionBannerView` inside Compact Bar & Hub, mid-game session switching, graceful-quit (`terminate()`) -> timeout -> controller-confirmed `forceTerminate()` escalation, auto-return to Hub on game exit, and complete Onboarding Wizard (permissions + disable macOS/Steam Guide hijack guide).
   - *Why last:* Completes the end-to-end couch-gaming loop across *both* Steam games and Xbox streaming sessions using unified `SessionOrchestrator` rules.

### CI Testability Boundaries (Zero Hardware Required)

| Subsystem | Test Target | How Tested on CI Without Xbox Hardware / Steam / TCC |
|-----------|-------------|------------------------------------------------------|
| **Gamepad Normalizer & Chord Detector** | `MacGameBarCoreTests` | Inject `FakeClock` + synthetic `GamepadSnapshot` event sequences (press, hold 250ms, release, simultaneous `View+Menu`, stick drift inside deadzone, drain-guard window). |
| **Focus Navigation Engine** | `MacGameBarCoreTests` | Construct virtual 2D tile grids & zone layouts; assert deterministic focus traversal for `up/down/left/right/LB/RB/B` including edge wrapping and empty sections. |
| **Steam VDF/ACF & Artwork Resolver** | `MacGameBarCoreTests` | Run `VDFParser` & `SteamManifestParser` against checked-in fixture files (escaped quotes, multi-volume `libraryfolders.vdf`, `LastPlayed` merge, 2025 hashed `librarycache/<AppID>/` tree vs legacy flat tree). |
| **Session Orchestrator & State Machine** | `MacGameBarCoreTests` | Inject `MockSessionRunner` & `MockOverlayPresenter`; verify launch -> active -> summon overlay -> switch session -> graceful quit -> timeout -> force-quit -> auto-return-to-hub transitions. |
| **macOS Adapters (`NSPanel`, `BrowserDetector`)** | `MacGameBarMacOSTests` | Run on GitHub Actions `macos-15` / Apple Silicon runner; verify `GameOverlayPanel` masks/collection behaviors and browser discovery against temporary mock `.app` bundles. |
| **Physical Hardware & Game Mode Validation** | Manual UAT Checklist on Mac mini (macOS 27) | Explicit on-device test matrix: Xbox Series X\|S BT & USB Guide button, full-screen Metal game overlay z-order, zero ghost inputs in Steam game & `xbox.com/play`, Wine/CrossOver game quit. |

---

## Sources

- **Apple Developer Documentation (`developer.apple.com`)** — `GCController.shouldMonitorBackgroundEvents` (macOS 11.3+), `NSPanel`, `NSWindow.CollectionBehavior.fullScreenAuxiliary` / `.canJoinAllSpaces`, `SMAppService.mainApp`, `LSUIElement`, `IOHIDCheckAccess`/`IOHIDRequestAccess`, `AXIsProcessTrustedWithOptions`, `NSRunningApplication`, `CGWindowListCopyWindowInfo` *(Primary vendor docs; seam: `websearch --verified` = MEDIUM, elevated by primary-domain ownership)*
- **Microsoft Xbox Support (`xbox.com`)** — Official macOS browser support for Xbox Cloud Gaming (`xbox.com/play`) and Xbox Remote Play (`xbox.com/remoteplay`) on Safari, Chrome, and Microsoft Edge *(Primary vendor docs; seam: `websearch --verified` = MEDIUM)*
- **Greenlight (`github.com/unknownskl/greenlight`) & Better xCloud (`better-xcloud.github.io`)** — Open-source Xbox Cloud & Remote Play (xHome) client architectures and browser streaming enhancements for Apple Silicon macOS *(OSS repo / implementation evidence; seam: `websearch --verified` = MEDIUM)*
- **SDL / macOS GameController & IOKit Community Reports (`github.com/libsdl-org`, Stack Overflow, Apple Developer Forums)** — `kIOHIDOptionsTypeSeizeDevice` vs `GCController`/`gamecontrollerd` disconnect hazards, macOS 14+ synthetic HID emulation layer, and `LSUIElement` + `NSApp.activate` + `.fullScreenAuxiliary` non-Space-switching overlay pattern *(OSS & community synthesis; seam: `websearch --verified` = MEDIUM)*
- **Steam macOS Filesystem & Librarycache Community Documentation (`github.com`, Steam Community)** — `~/Library/Application Support/Steam/steamapps/libraryfolders.vdf`, `appmanifest_*.acf`, `userdata/<SteamID3>/config/localconfig.vdf`, and 2024/2025 `appcache/librarycache/<AppID>/<hash>` subfolder transition *(OSS & community synthesis; seam: `websearch --verified` = MEDIUM)*

---
*Architecture research for: MacGameBar (macOS Controller-Driven Game Bar Overlay & Multi-Platform Launcher)*
*Researched: 2026-12-03*
