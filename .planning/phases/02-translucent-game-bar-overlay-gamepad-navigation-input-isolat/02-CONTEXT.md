# Phase 2: Translucent Game Bar Overlay, Gamepad Navigation & Input Isolation - Context

**Gathered:** 2026-12-03
**Status:** Ready for planning (autonomous smart-discuss)

<domain>
## Phase Boundary

Deliver the floating translucent Game Bar overlay (`NSPanel`) above desktop, native macOS Full-Screen Spaces, and borderless games without triggering Space switches or degrading Metal scanout when hidden; a deterministic 100% gamepad focus navigation engine (`FocusNavigationEngine`) with ~120ms input drain guards and zero ghost inputs; and a 10-foot TV-readable Compact Game Bar shell with persistent context-sensitive Xbox button glyph prompts and optional audio/haptic focus feedback (`INPUT-03`, `INPUT-04`, `UI-01`, `UI-04`).

Out of scope for Phase 2: real Steam VDF/ACF library discovery (Phase 3), Xbox Cloud/Remote Play streaming runners (Phase 4), full Expandable 10-foot Library Hub & cross-ecosystem session lifecycle switcher/force-quit (Phase 5), and First-Run Onboarding Wizard / Sparkle / DMG release pipeline (Phase 6).

</domain>

<decisions>
## Implementation Decisions

### Auxiliary Overlay Windowing & Ghost-Input Isolation (`UI-01`, `INPUT-04`)
- **D-01:** Implement `GameOverlayPanel` (`NSPanel`) using the reconciled **Raycast/Spotlight Auxiliary Activation Pattern** (`styleMask: [.borderless, .fullSizeContentView]`, `isFloatingPanel = true`, `canBecomeKey = true`, `canBecomeMain = false`, `hidesOnDeactivate = false`, `collectionBehavior: [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]`, `level = .statusBar` with optional escalation to `.screenSaver`) inside the existing `LSUIElement = true` (`.accessory`) agent, enforcing zero open desktop windows when hidden. Never use `.nonactivatingPanel` for the interactive overlay (reserve `.nonactivatingPanel` strictly for passive HUD toasts like `DiagnosticFeedbackService`).
- **D-02:** On overlay summon, capture `NSWorkspace.shared.frontmostApplication` (`previousFrontmostApp`, ignoring self), activate MacGameBar cooperatively using modern `NSApp.activate()` (NEVER deprecated `activateIgnoringOtherApps`), position centered on the active screen (`NSScreen.main` / cursor screen fallback) with overscan-safe padding, call `makeKeyAndOrderFront(nil)`, and engage a **120ms input drain guard** before accepting navigation inputs.
- **D-03:** On overlay dismiss (`B` at root, Guide/chord toggle, or Escape), engage a **120ms close drain guard**, call `panel.orderOut(nil)` (NEVER `alphaValue = 0`, preserving Direct-to-Display Metal frame pacing), and restore focus to `previousFrontmostApp?.activate()` cleanly.
- **D-04:** Render the translucent dark 10-foot surface using `NSVisualEffectView(material: .hudWindow, blendingMode: .behindWindow, state: .active)` wrapped cleanly inside the panel's rounded borderless container (guaranteed on `MacOSX15.5.sdk` / Swift 6.1.2 CLT), structured behind a thin `TranslucentSurfaceView` helper so `#if compiler(>=6.2)` / `#available(macOS 26, *)` `NSGlassEffectView` upgrades slot in cleanly later without refactoring.

### Deterministic 100% Gamepad Focus Navigation Engine (`INPUT-03`, `INPUT-04`)
- **D-05:** Build `FocusNavigationEngine` and `AppStateMachine` inside pure-Swift `MacGameBarCore` (Foundation-only, clock-injected, zero AppKit/SwiftUI imports):
  - Left Stick + D-pad input processing with **18% radial deadzone** (within 15–20% spec), **cardinal angle lock** (preventing accidental diagonals), and **delta-time key repeat** (`400ms` initial delay, `100ms` repeat rate).
  - Universal button bindings: `A` confirm, `B` back/dismiss, `LB`/`RB` section/tab cycling, `X`/`Y` contextual actions.
  - Deterministic spatial/zone navigation across horizontal strips, vertical lists, 2D grids, and **strict modal focus trapping** (pushing a confirmation modal saves previous focus ID and traps D-pad/stick inside the modal; closing restores exact prior focus).
  - Orthogonal `OverlayPresentation` (`.hidden`, `.compactBar`, `.fullScreenHub` ready for Phase 5) × `ModalState` state machine so `TriggerEngine` summon/dismiss toggles cleanly without corrupting focus state.
- **D-06:** Extend `GCControllerSource` and `DualGamepadAdapter` in `MacGameBarMacOS` to stream normalized navigation inputs (D-pad, Left Stick X/Y, `A`, `B`, `X`, `Y`, `LB`, `RB`) ONLY when MacGameBar's overlay is active (gating navigation forwarding when hidden so 0% extra overhead runs during gameplay and Phase 1's Guide/chord triggers stay untouched).

### 10-Foot UI, Persistent Xbox Glyphs & Feedback (`UI-04`)
- **D-07:** Build a persistent bottom **Xbox Button Glyph Bar** (`XboxGlyphPromptBar`) showing context-sensitive high-contrast pill badges (`[A] Select`, `[B] Close`, `[X] Action`, `[Y] Expand Hub` / contextual labels driven by the focused item & active modal), using unmistakable 10-foot focus rings (105–108% scale + bright accent border/glow, dark translucent surface, English-only `LocalizedStringKey` strings).
- **D-08:** Add optional subtle **UI Audio & Controller Haptic Focus Feedback** (`FeedbackService` using lightweight `NSSound` ticks and `CHHapticEngine` / `GCController.haptics` when supported, gracefully no-oping when unsupported or toggled off in Settings; both toggles default ON and persist in `UserDefaults`).

</decisions>

<canonical_refs>
## Canonical References

- `.planning/PROJECT.md` — Core value, Apple Silicon macOS 15–27+, English-only v1, zero keyboard/mouse invariant.
- `.planning/REQUIREMENTS.md` — Phase 2 requirements (`INPUT-03`, `INPUT-04`, `UI-01`, `UI-04`).
- `.planning/ROADMAP.md` — Phase 2 goal, `Mode: mvp`, and 4 observable success criteria.
- `.planning/research/SUMMARY.md` — Reconciled Raycast/Spotlight auxiliary `NSPanel` decision (Tension #1).
- `.planning/research/ARCHITECTURE.md` — `FocusNavigationEngine`, `AppStateMachine`, `OverlayPanelController`, `NSHostingView(sizingOptions: [])`.
- `.planning/research/PITFALLS.md` — Pitfall 3 (ghost input leakage) & Pitfall 4 (Space-yanking, `orderOut(nil)` Metal scanout).
- `.planning/phases/01-native-agent-foundation-dual-layer-controller-engine/01-RESEARCH.md` — Live Apple M2 `ssh macmini` Swift 6.1.2 CLT + `MacOSX15.5.sdk` constraints.
- `GEMINI.md` — Strict Swift 6, no deprecated `activateIgnoringOtherApps`, no `print()`, Swift Testing (`import Testing`), LF line endings.

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets (Verified from Phase 1)
- `Packages/MacGameBar/Sources/MacGameBarCore/Models/DomainModels.swift` — `ControllerID`, `ControllerSnapshot`, `TriggerEvent`, `RawInputSignal`, `GamepadButton`.
- `Packages/MacGameBar/Sources/MacGameBarCore/Engine/MonotonicClock.swift` & `TriggerEngine.swift` — Clock-injected reducer pattern (`handle(_:at:)` + `tick(at:)` + `.scheduleTimer(deadline:)`).
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Input/GCControllerSource.swift` & `DualGamepadAdapter.swift` — Background `GCController` serial `handlerQueue` + passive `IOHIDPassiveSource`.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift` — `@MainActor @Observable` coordinator eagerly started in `MacGameBarAppDelegate.applicationDidFinishLaunching`.
- `Packages/MacGameBar/Sources/MacGameBarUI/MacGameBarAppShell.swift`, `MenuBarPopoverView.swift`, `SettingsView.swift` — Existing menu-bar agent and settings UI.

### Integration Points
- `AgentCoordinator` connects `TriggerEngine` summon/dismiss events directly to `OverlayPanelController` (show/hide auxiliary `NSPanel`) and routes `DualGamepadAdapter` navigation signals into `FocusNavigationEngine` while overlay is visible.
- Phase 2's `CompactOverlayView` provides clean placeholder/status sections (Active Session, Quick Launchers, Diagnostics/Settings modal) that Phases 3, 4, and 5 populate with live Steam, Xbox Play, and Session Switching providers without rewriting navigation or panel code.

</code_context>

<specifics>
## Specific Ideas

- Keep all Phase 2 Swift code 100% compatible with **Apple Swift 6.1.2 CLT + `MacOSX15.5.sdk`** on `ssh macmini` (zero unguarded Swift 6.2 or macOS 26 APIs).
- Include a "Show Overlay" quick action in `MenuBarPopoverView` as well as triggering via Xbox Guide / fallback chord so both desktop testing and couch gamepad testing work effortlessly.

</specifics>

<deferred>
## Deferred Ideas

None — discussion stayed within Phase 2 scope.

</deferred>

---

*Phase: 02-translucent-game-bar-overlay-gamepad-navigation-input-isolation*
*Context gathered: 2026-12-03*
