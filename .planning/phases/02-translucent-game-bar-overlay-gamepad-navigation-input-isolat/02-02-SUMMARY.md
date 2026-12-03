---
phase: 02-translucent-game-bar-overlay-gamepad-navigation-input-isolat
plan: "02"
subsystem: macos-windowing-and-input
tags: [swift6, appkit, nspanel, corehaptics, gamecontroller, auxiliary-overlay, input-isolation]

requires:
  - phase: 02-translucent-game-bar-overlay-gamepad-navigation-input-isolat
    plan: "01"
    provides: NavigationModels, FocusNavigationEngine, AppStateMachine, extended AgentSettings, extended ControllerInputServing
provides:
  - Auxiliary activating GameOverlayPanel subclass (.borderless, .fullSizeContentView, .canJoinAllSpaces + .fullScreenAuxiliary + .stationary + .ignoresCycle, .statusBar / .screenSaver elevation, Escape cancel routing) without .nonactivatingPanel
  - MainActor OverlayPanelController capturing/restoring previousFrontmostApp, hiding non-auxiliary MacGameBar windows prior to summon, clamping active-screen overscan-safe frames on summon and display reconfiguration, activating via modern NSApp.activate(), and dismissing via panel.orderOut(nil)
  - Optional subtle NSSound and crash-safe CoreHaptics/GCController.haptics tactile FeedbackService with automatic disconnect/reset cleanup
  - Active-only gamepad navigation streaming (D-pad, Left Stick X/Y, A/B/X/Y, LB/RB) in GCControllerSource and DualGamepadAdapter gated to overlay visibility while preserving Phase 1 Guide and fallback chord triggers
  - Full AgentCoordinator integration wiring TriggerEngine, AppStateMachine, FocusNavigationEngine, OverlayPanelController, FeedbackService, UserDefaults settings persistence, and on-demand deadline Tasks
affects:
  - 02-03 (10-foot CompactOverlayView, TranslucentSurfaceView, persistent XboxGlyphPromptBar, Settings toggles wired to AgentCoordinator)
  - 03-steam-library-discovery-direct-game-launching
  - 04-xbox-play-integration-cloud-gaming-remote-play
  - 05-expandable-10-foot-hub-cross-ecosystem-session-management

actuals:
  tokens: 16854
  tasks: 2
  commits: 2
plan_head_before: f3062db594fca24ec4739b60bcaaf3f269991ad7
plan_head_after: 59f2acc03db0737b702bacbdae400e581b034030

tech-stack:
  added: [CoreHaptics]
  patterns:
    - "Raycast/Spotlight auxiliary activating NSPanel (borderless + fullSizeContentView + fullScreenAuxiliary, no .nonactivatingPanel, orderOut(nil) dismiss)"
    - "Modern cooperative macOS 14-15 activation via NSApp.activate() and previousFrontmostApp?.activate()"
    - "O(1) lock-gated active-only navigation forwarding in GCControllerSource with zero hidden-state allocations"
    - "Lazy per-controller CHHapticEngine cache with isAutoShutdownEnabled and stoppedHandler/resetHandler teardown"
    - "Event-driven AppEffect execution with single cancellable navigationDeadlineTask and zero idle polling"

key-files:
  created:
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Windowing/GameOverlayPanel.swift
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Windowing/OverlayPanelController.swift
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Feedback/FeedbackService.swift
  modified:
    - Packages/MacGameBar/Package.swift
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Input/GCControllerSource.swift
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Input/DualGamepadAdapter.swift
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift

key-decisions:
  - "Filtered status-bar and MenuBarExtra windows explicitly when ordering out non-auxiliary desktop windows before overlay summon so Settings never triggers Space-yanking while menu-bar chrome remains intact"
  - "Used nonisolated(unsafe) observer token cleanup in OverlayPanelController deinit alongside explicit stop() teardown for strict Swift 6.1.2 MainActor concurrency compliance"
  - "Routed pointer focus/modal confirmation interactions through AppStateMachine using effective post-drain timestamps so AppStateMachine remains the sole source of truth for focus and modal state"

patterns-established:
  - "MacGameBarMacOS links strictly first-party Apple SDK frameworks (AppKit, CoreHaptics, GameController, IOKit, ServiceManagement, OSLog) with zero SwiftUI imports"
  - "All overlay dismissals route through panel.orderOut(nil) and restore previousFrontmostApp cleanly without deprecated activation options or alphaValue hiding"
  - "Navigation inputs emit .resetAllInputs on forwarding disable, controller disconnect, and macOS sleep/wake so repeat timers never linger"

requirements-completed:
  - INPUT-03
  - INPUT-04
  - UI-01
  - UI-04

coverage:
  - id: D1
    description: "GameOverlayPanel and OverlayPanelController implement the Raycast/Spotlight auxiliary activation pattern with active-screen overscan clamping, modern NSApp.activate(), orderOut(nil) dismiss, and previousFrontmostApp restoration"
    requirement: UI-01
    verification:
      - kind: build
        ref: "ssh macmini: swift build --package-path Packages/MacGameBar --product MacGameBar"
        status: pass
    human_judgment: false
  - id: D2
    description: "GCControllerSource and DualGamepadAdapter gate D-pad, Left Stick, A/B/X/Y, and LB/RB navigation streaming strictly to active overlay visibility while preserving Phase 1 Guide and chord triggers"
    requirement: INPUT-03
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/AppStateMachineTests.swift#AppStateMachineTests"
        status: pass
      - kind: build
        ref: "ssh macmini: swift test --package-path Packages/MacGameBar (52/52 tests passed)"
        status: pass
    human_judgment: false
  - id: D3
    description: "AgentCoordinator executes AppStateMachine 120ms open/close drain guards, auxiliary focus isolation, and wake/disconnect resets end-to-end"
    requirement: INPUT-04
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/DrainGuardTests.swift#DrainGuardTests"
        status: pass
      - kind: build
        ref: "ssh macmini: swift build --package-path Packages/MacGameBar --product MacGameBar"
        status: pass
    human_judgment: false
  - id: D4
    description: "FeedbackService delivers subtle NSSound ticks and optional crash-safe CoreHaptics/GCController.haptics pulses controlled by UserDefaults-persisted AgentSettings toggles"
    requirement: UI-04
    verification:
      - kind: build
        ref: "ssh macmini: swift build --package-path Packages/MacGameBar --target MacGameBarMacOS"
        status: pass
    human_judgment: false

duration: 5min
completed: 2026-12-03
status: complete
---

# Phase 2 Plan 02: Auxiliary Overlay Panel, Active-Only Input Streaming, FeedbackService & AgentCoordinator Wiring Summary

**Raycast/Spotlight auxiliary activating `GameOverlayPanel` + `OverlayPanelController`, optional `NSSound` + `CoreHaptics` `FeedbackService`, O(1) active-only `GCController` navigation streaming, and full `AgentCoordinator` Phase 2 lifecycle orchestration verified cleanly on Apple Silicon**

## Performance

- **Duration:** 5 min
- **Started:** 2026-12-03T10:47:07Z
- **Completed:** 2026-12-03T10:51:43Z
- **Tasks:** 2
- **Files modified:** 7

## Accomplishments
- Linked Apple's first-party `CoreHaptics` framework into `MacGameBarMacOS` (`Package.swift`) and implemented `GameOverlayPanel` (`[.borderless, .fullSizeContentView]`, `canBecomeKey = true`, `canBecomeMain = false`, `[.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]`, `.statusBar`/`.screenSaver` elevation, Escape `cancelOperation` routing — zero `.nonactivatingPanel`).
- Implemented `OverlayPanelController` to capture and restore `previousFrontmostApp` (ignoring self), order out non-auxiliary regular MacGameBar windows prior to summon, clamp overscan-safe frames onto the active cursor/main screen (and re-clamp on display reconfiguration), activate via modern `NSApp.activate()`, and dismiss via `panel.orderOut(nil)` (preserving Metal Direct-to-Display scanout).
- Implemented `FeedbackService` delivering subtle volume-scaled `NSSound` UI cues and optional crash-safe `CHHapticEngine` transient pulses via `GCController.haptics` with `isAutoShutdownEnabled`, disconnect/reset handlers, and graceful `.debug`-logged no-ops on USB controllers or unsupported hardware.
- Extended `GCControllerSource` and `DualGamepadAdapter` with lock-gated active-only navigation streaming (D-pad, Left Stick X/Y, A/B/X/Y, LB/RB), `.resetAllInputs` emission on forwarding disable/disconnect/wake, and connected `GCController` lookup for haptics while preserving all Phase 1 Guide and chord triggers.
- Wired `AppStateMachine`, `OverlayPanelController`, `FeedbackService`, UserDefaults settings persistence (default-ON audio/haptics, default-OFF elevated overlay level), observable overlay UI state, pointer/modal helpers, and event-driven deadline Tasks inside `AgentCoordinator`.
- Verified zero warnings/errors across `swift test --package-path Packages/MacGameBar` (11 suites, 52/52 tests passed) and `swift build --package-path Packages/MacGameBar --product MacGameBar` live on `ssh macmini` (Swift 6.1.2 CLT, `MacOSX15.5.sdk`).

## Task Commits

Each task was committed atomically:

1. **Task 1: Implement GameOverlayPanel, OverlayPanelController & FeedbackService** - `001a563` (feat)
2. **Task 2: Add Active-Only Navigation Streaming to GCControllerSource & DualGamepadAdapter and Wire AgentCoordinator** - `59f2acc` (feat)

## Files Created/Modified
- `Packages/MacGameBar/Package.swift` - Added `.linkedFramework("CoreHaptics")` to `MacGameBarMacOS` target `linkerSettings`.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Windowing/GameOverlayPanel.swift` - Auxiliary activating `NSPanel` subclass with full-screen Space collection behaviors, optional `.screenSaver` elevation, and Escape dismiss hook.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Windowing/OverlayPanelController.swift` - `@MainActor` panel lifecycle manager with frontmost app capture/restore, non-auxiliary window hiding, active-screen overscan clamping, display reconfiguration observer, modern `NSApp.activate()`, and `orderOut(nil)` dismissal.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Feedback/FeedbackService.swift` - Optional subtle `NSSound` cue playback and crash-safe `CoreHaptics`/`GCController.haptics` tactile pulse service.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Input/GCControllerSource.swift` - Added lock-protected active-only navigation forwarding (D-pad, Left Stick, A/B/X/Y, LB/RB), `controllersByID` lookup for haptics, and clean handler teardown.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Input/DualGamepadAdapter.swift` - Implemented `ControllerInputServing` `navigationStream`, `setNavigationForwardingEnabled(_:)`, wake `.resetAllInputs`, and `activeGCController(for:)`.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift` - Integrated `AppStateMachine`, `OverlayPanelController`, `FeedbackService`, UserDefaults persistence, observable overlay state, pointer/modal actions, and zero-idle-polling deadline Tasks.

## Decisions Made
- Filtered `NSStatusBarWindow` and `MenuBarExtra` windows alongside `NSPanel` instances when ordering out non-auxiliary MacGameBar desktop windows prior to summon so opening Settings never causes Space-yanking while menu-bar chrome remains unaffected.
- Used `nonisolated(unsafe)` on `OverlayPanelController.screenObserverToken` with cleanup in both `stop()` and `deinit` to satisfy Swift 6.1.2 strict `@MainActor` deinit isolation without unsafe workarounds.
- Routed pointer focus and modal confirmation/cancel helpers in `AgentCoordinator` through `AppStateMachine` (using post-drain timestamps for explicit pointer clicks) so `AppStateMachine` stays the single authoritative state owner.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 3 - Blocking] Aligned focus graph registration call to Plan 02-01's actual `AppStateMachine.setRootGraph(_:preservingFocus:)` API**
- **Found during:** Task 2 (`AgentCoordinator.swift`)
- **Issue:** Plan 02-02 prose referenced `appStateMachine.setFocusGraph(graph, preservingFocus:)` whereas Wave 1 (`02-01`) implemented the method as `appStateMachine.setRootGraph(_:preservingFocus:)`.
- **Fix:** Wired `AgentCoordinator.registerFocusGraph(_:preservingFocus:)` to `appStateMachine.setRootGraph(graph, preservingFocus: preservingFocus)`.
- **Files modified:** `Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift`
- **Commit:** `59f2acc`

## Issues Encountered

None — both builds and all 52 Swift Testing tests compiled and passed cleanly on the first run on `ssh macmini`.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness
- `MacGameBarMacOS` now provides the complete auxiliary `NSPanel` windowing controller, active-only navigation streaming, audio/haptic feedback service, and `AgentCoordinator` observable overlay state & focus graph hooks required by Wave 3 (`02-03-PLAN.md`: `TranslucentSurfaceView`, `XboxGlyphPromptBar`, `CompactOverlayView`, and Settings/MenuBar wiring).

## Self-Check: PASSED

- All 7 created/modified files verified present on disk with LF line endings and zero forbidden patterns (`nonactivatingPanel`, `activateIgnoringOtherApps`, `alphaValue`, `toggleFullScreen`, `print(`, `import SwiftUI`, `TODO`, `FIXME`).
- Commits `001a563` and `59f2acc` verified as ancestors of `HEAD` (`59f2acc03db0737b702bacbdae400e581b034030`).
- Live verification on `ssh macmini`: 11 Swift Testing suites / 52 tests passed (0 failures) and `MacGameBar` product built cleanly with zero warnings under Swift 6.1.2 (`MacOSX15.5.sdk`).

---
*Phase: 02-translucent-game-bar-overlay-gamepad-navigation-input-isolat*
*Completed: 2026-12-03*
