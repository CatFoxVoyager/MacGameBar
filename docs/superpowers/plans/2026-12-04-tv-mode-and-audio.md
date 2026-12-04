# TV Mode & Controller Audio Controls Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Deliver a gaming-focused 10-foot **TV Mode** scaling all three MacGameBar overlay presentations (`~1.35×`) plus an in-overlay, 100% controller-navigable **Settings & Audio** hub tab (macOS output device switcher, volume `-5%`/mute/`+5%`, TV Mode, overlay mode, Xbox backend, feedback toggles, Steam rescan, and safe Quit).

**Architecture:** Extend `MacGameBarCore` with `tvModeEnabled`, `HubFilterTab.settings`, `AudioOutputDevice`/`SystemAudioState`, and `SystemAudioControlling` (100% Foundation-only). Add a native CoreAudio `SystemAudioService` and TV-aware frame sizing in `MacGameBarMacOS`. Add `DesignMetrics(isTVMode:)` across `MacGameBarUI` plus `OverlaySettingsView` driven deterministically by `FocusNavigationEngine`.

**Tech Stack:** Swift 6.0 (`MacOSX15.5.sdk`), SwiftUI (`@Observable`), AppKit (`NSPanel`), CoreAudio (`AudioToolbox` / `CoreAudio`), Swift Testing (`Testing`).

**Spec:** `docs/superpowers/specs/2026-12-04-tv-mode-design.md`

## Global Constraints

- `swift-tools-version: 6.0`, `platforms: [.macOS(.v15)]`, zero third-party SwiftPM dependencies in `Packages/MacGameBar/Package.swift`.
- `MacGameBarCore` remains strictly Foundation-only (`Sendable` value types, zero AppKit/SwiftUI/CoreAudio imports).
- Zero `@FocusState`, zero macOS 26-only SDK APIs (`NSGlassEffectView`, `.glassEffect()`), zero `activateIgnoringOtherApps`, zero `print()`.
- English-only UI copy using standard SwiftUI `LocalizedStringKey` literals; Unix LF (`\n`) without BOM on all Swift files.
- All 106 existing Swift Testing tests plus new TV Mode / Audio tests must pass live on `macmini` with 0 warnings; final `.app` must pass `codesign --verify --deep --strict`.

## Review Focus

- **HDMI / CEC-only output device with no software volume control:** `SystemAudioService` must set `isVolumeAvailable = false` without crashing or muting permanently, while keeping output-device switching enabled.
- **Volume clamping & mute consistency:** Adjusting volume below `0%` or above `100%` must clamp cleanly to `0...100`; increasing volume while muted should unmute cleanly.
- **Zero-output or single-output macOS device list:** Cycling output devices when `0` or `1` output device exists must be a safe no-op returning the current state.
- **Live TV Mode toggle while overlay is visible:** Toggling `tvModeEnabled` inside the Hub or Settings must immediately re-frame `OverlayPanelController` (animated) and rebuild the `FullScreenHubView` focus graph (`5` ↔ `4` columns) without losing focus.
- **Safe Quit MacGameBar confirmation:** Activating `Quit MacGameBar` in `OverlaySettingsView` must present the Cancel-default confirmation modal (never terminating immediately on accidental `A` press).

---

### Task 1: Core TV Mode Settings, Hub Settings Tab & System Audio Models

**Files:**
- Create: `Packages/MacGameBar/Sources/MacGameBarCore/Models/SystemAudioModels.swift`
- Modify: `Packages/MacGameBar/Sources/MacGameBarCore/Models/AgentDiagnostics.swift`
- Modify: `Packages/MacGameBar/Sources/MacGameBarCore/Models/SessionLifecycleModels.swift`
- Test: `Packages/MacGameBar/Tests/MacGameBarCoreTests/TVModeAndAudioTests.swift`

**Interfaces:**
- Consumes: `AgentSettings`, `HubFilterTab`
- Produces:
  - `AudioOutputDevice(id: UInt32, name: String, isDefault: Bool)`
  - `SystemAudioState(volumePercent: Int, isMuted: Bool, isVolumeAvailable: Bool, outputDevices: [AudioOutputDevice])` with computed `activeOutputDeviceName: String?` and `static func clampedVolume(_ value: Int) -> Int`
  - `protocol SystemAudioControlling: Sendable` with `currentState() -> SystemAudioState`, `setVolumePercent(_ percent: Int) -> SystemAudioState`, `adjustVolume(by delta: Int) -> SystemAudioState`, `toggleMute() -> SystemAudioState`, `selectOutputDevice(id: UInt32) -> SystemAudioState`, `cycleOutputDevice() -> SystemAudioState`
  - `AgentSettings.tvModeEnabled: Bool` (default `false`)
  - `HubFilterTab.settings` (`displayName == "Settings"`, `symbolName == "gearshape.fill"`)

- [ ] **Step 1: Write failing Swift Testing suite `TVModeAndAudioTests.swift`**

Tests to include:
- `AgentSettings.default.tvModeEnabled == false` and explicit `AgentSettings(tvModeEnabled: true)` preserves value.
- `HubFilterTab.allCases` ends with `.settings`, `displayName == "Settings"`, `symbolName == "gearshape.fill"`, and `stepped(by:)` wraps cleanly through `.settings`.
- `SystemAudioState.clampedVolume` clamps `-15 -> 0`, `0 -> 0`, `65 -> 65`, `140 -> 100`, and `activeOutputDeviceName` resolves the default device name or `nil` when empty.
- `SystemAudioState.nextOutputDeviceID(after:)` handles `0` devices (`nil`), `1` device (same ID), and wraps around `2+` devices deterministically.
- Verify `UnifiedLibraryService.hubCatalogItems(for: .settings, ...)` returns `[]` cleanly.

- [ ] **Step 2: Implement `SystemAudioModels.swift`, extend `AgentSettings` and `HubFilterTab`, update switch in `UnifiedLibraryService.swift`**

Keep strictly Foundation-only and `Sendable`.

- [ ] **Step 3: Sync & run `swift test --package-path Packages/MacGameBar` on `macmini`**

Expected: All 106 existing tests + new `TVModeAndAudioTests` pass (0 warnings).

- [ ] **Step 4: Commit Task 1**

```bash
git add Packages/MacGameBar/Sources/MacGameBarCore/ Packages/MacGameBar/Tests/MacGameBarCoreTests/TVModeAndAudioTests.swift
git commit -m "feat(core): add TV Mode setting, HubFilterTab.settings, and SystemAudioModels"
```

---

### Task 2: Native CoreAudio `SystemAudioService`, TV Frame Geometry & `AgentCoordinator` Wiring

**Files:**
- Create: `Packages/MacGameBar/Sources/MacGameBarMacOS/System/SystemAudioService.swift`
- Modify: `Packages/MacGameBar/Package.swift` (link `CoreAudio` & `AudioToolbox` on `MacGameBarMacOS`)
- Modify: `Packages/MacGameBar/Sources/MacGameBarMacOS/Windowing/OverlayPanelController.swift`
- Modify: `Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift`

**Interfaces:**
- Consumes: `SystemAudioModels`, `AgentSettings.tvModeEnabled`, `HubFilterTab.settings`
- Produces:
  - `public final class SystemAudioService: SystemAudioControlling, Sendable`
  - `OverlayPanelController.setTVModeEnabled(_ enabled: Bool, animated: Bool = true)`
  - `AgentCoordinator` observable `public private(set) var systemAudioState: SystemAudioState`
  - `AgentCoordinator` methods: `setTVModeEnabled(_:)`, `toggleTVMode()`, `refreshSystemAudioState()`, `adjustSystemVolume(by:)`, `toggleSystemMute()`, `cycleAudioOutputDevice()`, `cycleDefaultOverlayStyle()`, `cycleXboxBackendKind()`, `openSettingsTabInHub()`, `requestQuitMacGameBar()`
  - Node activations in `AgentCoordinator.handleActivatedNode`: `"action.open-settings"`, `"settings.tv-mode"`, `"settings.overlay-style"`, `"settings.xbox-backend"`, `"settings.audio-output"`, `"settings.volume-down"`, `"settings.volume-mute"`, `"settings.volume-up"`, `"settings.ui-sound"`, `"settings.haptics"`, `"settings.elevated-overlay"`, `"settings.rescan-steam"`, `"settings.check-lan"`, `"settings.quit-app"`.

- [ ] **Step 1: Link `CoreAudio` and `AudioToolbox` in `Packages/MacGameBar/Package.swift` (still `dependencies: []`)**
- [ ] **Step 2: Implement `SystemAudioService.swift`**

Uses CoreAudio (`kAudioHardwarePropertyDevices`, `kAudioDevicePropertyStreams` on `kAudioDevicePropertyScopeOutput`, `kAudioHardwarePropertyDefaultOutputDevice`, `kAudioHardwareServiceDeviceProperty_VirtualMainVolume`, `kAudioDevicePropertyMute`). Handles HDMI/CEC devices without software volume (`isVolumeAvailable = false`) gracefully and unmutes when raising volume.

- [ ] **Step 3: Add TV Mode frame sizing in `OverlayPanelController.swift`**

Desktop vs TV Mode targets:
- `.ultraCompactStrip`: `1060×114` (`24pt` top margin) vs `min(1280, safeW)×148` (`36pt` top margin)
- `.compactBar`: `1020×660` (`48pt` overscan) vs `min(1260, safeW)×min(780, safeH)` (`56pt` overscan)
- `.fullScreenHub`: `24pt` overscan vs `36pt` TV overscan
Re-frames smoothly when `setTVModeEnabled(_:animated:)` is called while visible.

- [ ] **Step 4: Wire `SystemAudioService`, `tvModeEnabled` persistence (`com.macgamebar.settings.tvModeEnabled`), settings node activations, and Cancel-default `"quit-app"` modal confirmation in `AgentCoordinator.swift`**

Refresh `systemAudioState` whenever the overlay is summoned or the Settings tab is selected.

- [ ] **Step 5: Verify `swift test` and `swift build --product MacGameBar` on `macmini` (0 warnings)**
- [ ] **Step 6: Commit Task 2**

```bash
git add Packages/MacGameBar/Package.swift Packages/MacGameBar/Sources/MacGameBarMacOS/
git commit -m "feat(macos): add CoreAudio SystemAudioService, TV frame geometry, and coordinator actions"
```

---

### Task 3: Adaptive `DesignMetrics` (10-Foot TV Scale) & Controller `OverlaySettingsView`

**Files:**
- Modify: `Packages/MacGameBar/Sources/MacGameBarUI/DesignSystem/DesignTokens.swift`
- Modify: `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/FocusRingModifier.swift`
- Modify: `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/XboxGlyphPromptBar.swift`
- Create: `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/OverlaySettingsView.swift`
- Modify: `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/UltraCompactBarView.swift`
- Modify: `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/CompactOverlayView.swift`
- Modify: `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/FullScreenHubView.swift`
- Modify: `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/GameCoverCardView.swift`
- Modify: `Packages/MacGameBar/Sources/MacGameBarUI/SettingsView.swift`

**Interfaces:**
- Consumes: `coordinator.settings.tvModeEnabled`, `coordinator.systemAudioState`, Task 2 node IDs and methods.
- Produces:
  - `public struct DesignMetrics: Equatable, Sendable` (`init(isTVMode: Bool)`) scaling typography, icons, badges, card dimensions, hub grid column count (`5` vs `4`), and focus ring thickness (`2.0pt` vs `3.0pt`).
  - `public struct OverlaySettingsView: View` with `static func focusGraph(systemAudio: SystemAudioState) -> FocusGraph` (2-column deterministic grid, zero `@FocusState`, full D-Pad/stick navigation).

- [ ] **Step 1: Add `DesignMetrics(isTVMode:)` to `DesignTokens.swift`, add optional `isTVMode` / `lineWidth` scaling to `CouchFocusRingModifier` and `XboxGlyphBadge` / `XboxGlyphPromptBar`**
- [ ] **Step 2: Create `OverlaySettingsView.swift`**

Clean 2-column Obsidian Console grid covering:
1. **TV Mode** (On/Off toggle)
2. **Audio Output** (shows active macOS output device name; `A` cycles devices)
3. **Volume Down (`-5%`) / Mute / Volume Up (`+5%`)** strip with live percentage readout & disabled-state notice if HDMI device has no software volume
4. **Default Overlay Mode** (`A` cycles Ultra-Compact / Compact Dashboard)
5. **Xbox Backend** (`A` cycles WebKit / Auto / Chromium / Greenlight)
6. **UI Focus Sound** & **Controller Haptics** toggles
7. **Elevated Overlay Level** toggle
8. **Rescan Steam Library**, **Check Local Network**, **Quit MacGameBar** (triggers Cancel-default modal)

- [ ] **Step 3: Apply `DesignMetrics(isTVMode: coordinator.settings.tvModeEnabled)` to `UltraCompactBarView` (adding compact audio indicator + `⚙` Settings shortcut), `CompactOverlayView`, `FullScreenHubView` (wiring `.settings` tab + `4`-column TV grid at `224×312` covers), `GameCoverCardView`, and add `TV Mode` toggle in desktop `SettingsView.swift`**
- [ ] **Step 4: Sync & verify `swift test`, `swift build --product MacGameBar`, and static invariants (0 `@FocusState`, 0 `print()`, 0 macOS 26 APIs, 0 warnings) on `macmini`**
- [ ] **Step 5: Commit Task 3**

```bash
git add Packages/MacGameBar/Sources/MacGameBarUI/
git commit -m "feat(ui): add 10-foot TV Mode DesignMetrics and controller-driven OverlaySettingsView"
```

---

### Task 4: Live Mac mini Release Build, `/Applications` Deployment, Retina Visual Verification & Push

**Files:**
- Update: `README.md` (briefly note TV Mode & in-overlay Audio/Settings)

- [ ] **Step 1: Run full Mac mini verification (`plutil -lint`, `swift test`, `./scripts/release-dmg.sh --version 0.1.0 --adhoc --skip-notarize`, `codesign --verify --deep --strict`, `hdiutil verify`)**
- [ ] **Step 2: Deploy updated `dist/MacGameBar.app` to `/Applications/MacGameBar.app` on `macmini` (`ditto` + `xattr -cr` + `codesign --verify`)**
- [ ] **Step 3: Render TV Mode Retina `@2x` screenshots (`UltraCompactBarView` TV Mode, `FullScreenHubView` TV Mode 4-col, and `OverlaySettingsView` with Audio Controls), inspect via `read_file` to verify zero truncation/clipping, and publish on the temporary HTTP preview server (`http://192.168.31.250:8765`)**
- [ ] **Step 4: Commit `README.md` update and push `main` to `CatFoxVoyager/MacGameBar`**
