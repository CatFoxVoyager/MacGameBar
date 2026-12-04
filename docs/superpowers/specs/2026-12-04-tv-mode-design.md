# MacGameBar TV Mode — Design Spec

**Date:** 2026-12-04  
**Status:** Proposed (awaiting user approval before planning/implementation)  
**Scope:** Medium feature across `MacGameBarCore`, `MacGameBarMacOS`, and `MacGameBarUI`

---

## 1. Intent & Why

When running MacGameBar on a Mac mini connected to a living-room TV (viewed from 2–3 meters away), two friction points still force the player to reach for a mouse:

1. **Desktop-sized typography and density** (`11–13 pt` labels, 5-column cover grids, `114 pt` top strip) become hard to scan comfortably from the couch.
2. **Everyday settings and system actions** (switching Xbox backend, toggling overlay style, adjusting macOS volume, rescanning Steam, quitting MacGameBar) currently live only in the macOS menu bar popover and desktop `SettingsView`.

**Goal:** Deliver a **gaming-focused TV Mode** that scales all existing MacGameBar surfaces to true 10-foot readability and brings everyday settings + volume control directly into the controller-driven overlay — **zero mouse required**.

---

## 2. Goals, Non-Goals & Anti-Goals

### Goals
- **One-toggle TV Mode (`tvModeEnabled`):** Instant switching between standard Desktop density and 10-foot TV density across `UltraCompactBarView`, `CompactOverlayView`, and `FullScreenHubView`.
- **True 10-foot legibility (`~1.35×` scale):** No text smaller than `15–16 pt` in TV Mode, larger hit/focus tiles, generous TV overscan safe margins (`56 pt`), and fewer/larger cover cards (`4` columns in `FullScreenHubView` at `~224×312 pt`, larger cards in `CompactOverlayView`).
- **Controller-first in-overlay `Settings` tab:** Add a `.settings` tab to `FullScreenHubView` (accessible via `LB`/`RB` or a quick gear tile) so users can control:
  - **TV Mode** (On / Off)
  - **macOS Audio Controls** via native CoreAudio (zero third-party deps):
    - **Output Device Switcher** (cycle default macOS audio output — e.g., HDMI TV, Bluetooth headset/AirPods, USB DAC, Mac mini speakers — with one `A` press)
    - **Volume & Mute** (`-5%`, `Mute`, `+5%` on the active output device)
  - **Default Overlay Mode** (`Ultra-Compact Bar` / `Compact Dashboard`)
  - **Xbox Streaming Backend** (`Built-in WebKit`, `Auto`, `Chromium App Mode`, `Greenlight`)
  - **Audio & Haptic Cues** (`UI Focus Sound`, `Controller Haptics`)
  - **Elevated Overlay Level** (`.statusBar` / `.screenSaver`)
  - **Quick Utilities** (`Rescan Steam Library`, `Check Local Network`, `Quit MacGameBar` with Cancel-default confirmation modal)
- **Preserve Obsidian Console visual identity** and all existing invariants (zero `@FocusState`, zero macOS 26-only SDK APIs, 100 % `FocusNavigationEngine`, Unix LF, zero third-party SwiftPM dependencies).

### Non-Goals
- Turning MacGameBar into a general-purpose media/TV launcher (Plex, Netflix, Apple TV apps) — **strictly gaming-focused**.
- Replacing the menu bar `SettingsView` or first-run `OnboardingWizardView` (desktop setup remains intact for initial macOS TCC permissions).

### Anti-Goals (What Would Make This Fail)
- Requiring a mouse to toggle TV Mode or change common gaming settings.
- Clipping or truncating tiles in TV Mode on 1080p/1440p/4K scaled TV displays.
- Breaking any of the 106 existing Swift Testing unit tests or introducing focus dead-ends in the new `Settings` tab.

---

## 3. Approaches Considered

| Approach | Summary | Trade-off | Decision |
|---|---|---|---|
| **1. Adaptive TV Scale + In-Overlay Controller Settings** | Single `DesignMetrics(isTVMode:)` scaling all 3 existing views (`~1.35×`, 4-col grid, larger top strip) + controller-navigable `Settings` tab with CoreAudio volume & toggles. | Requires responsive metrics across existing views, zero view duplication, keeps Ultra-Compact + Dashboard + Hub intact. | **Selected** |
| **2. Dedicated 4th "TV Console Home" Screen** | Separate full-screen console UI replacing the 3-tier overlay when TV Mode is active. | Drops or duplicates the floating Ultra-Compact bar; higher maintenance surface. | Rejected |
| **3. Pure TV Scaling Only (No In-Overlay Settings)** | Only enlarge fonts/icons/cards, keeping all settings in macOS menu bar. | Fails the core goal ("use the mouse as little as possible"). | Rejected |

---

## 4. Visual & Interaction Design

### A. Adaptive TV Metrics (`DesignMetrics(isTVMode:)`)
| Surface / Element | Desktop (`isTVMode == false`) | TV Mode (`isTVMode == true`) |
|---|---|---|
| **Ultra-Compact Strip frame** | `1060 × 114 pt` (`24 pt` top margin) | `min(1280, safeW) × 148 pt` (`36 pt` top margin) |
| **Compact Dashboard frame** | `1020 × 660 pt` (`48 pt` overscan) | `min(1260, safeW) × min(780, safeH)` (`56 pt` overscan) |
| **Full-Screen Hub grid** | `5` columns (`168 × 234 pt` covers) | `4` columns (`224 × 312 pt` covers, `28 pt` gaps) |
| **Body / Caption / Micro type** | `13 / 12 / 11 pt` | `17 / 16 / 14 pt` |
| **Heading / Title / Display** | `16 / 20 / 24 pt` | `21 / 26 / 32 pt` |
| **Xbox Glyph Badges** | `20–24 pt` | `26–30 pt` |
| **Focus Ring (`CouchFocusRingModifier`)** | `2.0 pt` Emerald Specular Bezel | `3.0 pt` Emerald Specular Bezel + stronger elevation shadow |

### B. Text Sketch — TV Mode Ultra-Compact Strip (`~1280 × 148 pt`)
```
+----------------------------------------------------------------------------------+
| [Logo 44] | [● Live Xbox] [ Cloud ] [ Remote ] [ Steam ] [ Dashboard ] [ ⚙ ] [×] | [🔊 70% · 🔋 86% · 18:10] |
|----------------------------------------------------------------------------------|
|  [D-Pad] Navigate  |  (A) Launch Cloud   (X) Runtime Info   (Y) Dashboard   (B) Close |
+----------------------------------------------------------------------------------+
```

### C. Text Sketch — Full-Screen Hub `Settings` Tab (`LB` / `RB` 100% Controller)
```
[LB]  Continue Playing (8)   Steam (6)   Xbox Play (2)   Active (1)  [ ⚙ Settings ]  [RB]

  DISPLAY & TV MODE                          AUDIO & OUTPUT
  +-----------------------------------+      +-----------------------------------+
  | [TV Mode]                   [ON]  |      | [Audio Output]     HDMI TV (4K)   |
  | 10-foot UI scale for large TVs    |      | Press A to switch output device   |
  +-----------------------------------+      +-----------------------------------+
  | [Default Overlay]  Ultra-Compact  |      | [Volume -]   70%   [Mute] [Vol +] |
  | Press A to cycle style            |      | [UI Focus Sound]             [ON] |
  +-----------------------------------+      | [Controller Haptics]         [ON] |
                                             +-----------------------------------+

  XBOX & STEAM                               APP ACTIONS
  +-----------------------------------+      +-----------------------------------+
  | [Xbox Backend]   Built-in WebKit  |      | [Rescan Steam Library]            |
  | Press A to cycle runtime          |      | [Check Local Network]             |
  +-----------------------------------+      +-----------------------------------+
  | [Elevated Overlay (.screenSaver)] |      | [Quit MacGameBar]  (Confirm modal)|
  +-----------------------------------+      +-----------------------------------+
```

---

## 5. Architecture & Technical Decisions (Builder Calls)

- **`MacGameBarCore` (Foundation-only):**
  - Add `tvModeEnabled: Bool = false` to `AgentSettings` (persisted under `com.macgamebar.settings.tvModeEnabled`).
  - Add `.settings` case to `HubFilterTab` (`displayName: "Settings"`, `symbolName: "gearshape.fill"`).
  - Add `AudioOutputDevice` (`id: UInt32`, `name: String`, `isDefault: Bool`), `SystemAudioState` (`volumePercent: Int`, `isMuted: Bool`, `isVolumeAvailable: Bool`, `outputDevices: [AudioOutputDevice]`, `activeOutputDeviceName: String?`), and `SystemAudioControlling` protocol (`currentState()`, `setVolumePercent(_:)`, `adjustVolume(by:)`, `toggleMute()`, `selectOutputDevice(id:)`, `cycleOutputDevice()`).
- **`MacGameBarMacOS`:**
  - Add `SystemAudioService` using Apple's built-in `CoreAudio` (`kAudioHardwarePropertyDevices` filtered to output streams, `kAudioHardwarePropertyDefaultOutputDevice` get/set, `kAudioHardwareServiceDeviceProperty_VirtualMainVolume`, `kAudioDevicePropertyMute`), degrading gracefully if the current output device (e.g., some HDMI TVs with CEC-only audio) does not expose software volume control (`isVolumeAvailable = false`).
  - Update `OverlayPanelController` with `setTVModeEnabled(_:)` adjusting frame targets and overscan margins cleanly, animating live when toggled while visible!
  - Wire `AgentCoordinator` actions for TV Mode, volume/mute, cycling `defaultOverlayStyle` / `xboxBackendKind`, and `requestQuitMacGameBar()` (through the existing Cancel-default confirmation modal).
- **`MacGameBarUI`:**
  - Introduce `DesignMetrics` struct (derived from `isTVMode: Bool`) inside `DesignTokens.swift`, propagated cleanly to `UltraCompactBarView`, `CompactOverlayView`, `FullScreenHubView`, `GameCoverCardView`, `ActiveSessionStripView`, `XboxGlyphPromptBar`, and `CouchFocusRingModifier`.
  - Add `OverlaySettingsView.swift` rendered when `selectedHubTab == .settings`, with a deterministic 2-column `FocusGraph` built for D-Pad / Left Stick navigation (`A` toggles/cycles/triggers every control).
  - Sync `TV Mode` toggle into desktop `SettingsView.swift` as well.

---

## 6. Verification Plan

- Unit tests in `MacGameBarCoreTests`: `AgentSettings.tvModeEnabled` persistence/defaults, `HubFilterTab.settings` cycling with `LB`/`RB`, `SystemAudioState` clamping (`0...100`), and `OverlaySettings` focus graph navigation.
- Live compilation & `swift test` on `macmini`, plus visual Retina `@2x` screenshots comparing TV Mode (`UltraCompactBarView`, `FullScreenHubView`, and the new `Settings` tab) on the temporary web preview server before final deployment to `/Applications/MacGameBar.app`.
