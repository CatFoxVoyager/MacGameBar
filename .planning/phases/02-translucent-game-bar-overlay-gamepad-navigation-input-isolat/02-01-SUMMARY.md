---
phase: 02-translucent-game-bar-overlay-gamepad-navigation-input-isolat
plan: "01"
subsystem: navigation-core
tags: [swift6, foundation, gamepad-navigation, state-machine, drain-guard, swift-testing]

requires:
  - phase: 01-native-agent-foundation-dual-layer-controller-engine
    provides: ControllerID, TriggerEvent, MonotonicClock, TriggerEngine, AgentSettings, ControllerInputServing
provides:
  - Pure-Swift Foundation-only NavigationModels (NavigationInputSignal, FocusGraph, FocusZone, FocusNode, XboxGlyphPrompt, OverlayPresentation, OverlayModal, FeedbackCue, AppEffect)
  - Backward-compatible AgentSettings additions (default-ON uiAudioFeedbackEnabled & hapticFeedbackEnabled, default-OFF elevatedOverlayLevel)
  - Extended ControllerInputServing protocol with default-implemented navigationStream and active-only setNavigationForwardingEnabled(_:)
  - Deterministic clock-injected FocusNavigationEngine with 18% radial deadzone, 14% release hysteresis, 32-degree cardinal angle lock, 400ms/100ms delta-time key repeat, 2D spatial/zone traversal, modal focus trap/restore, and contextual Xbox glyph prompts
  - Pure-Swift orthogonal AppStateMachine (OverlayPresentation x OverlayModal) with deterministic 120ms open/close input drain guards
  - Three Swift Testing suites (FocusNavigationEngineTests, AppStateMachineTests, DrainGuardTests) verified live on Apple Silicon Mac mini
affects:
  - 02-02 (AppKit auxiliary NSPanel, live GCController navigation forwarding, FeedbackService, AgentCoordinator wiring)
  - 02-03 (10-foot CompactOverlayView & persistent XboxGlyphPromptBar)
  - 03-steam-library-discovery-direct-game-launching
  - 04-xbox-play-integration-cloud-gaming-remote-play
  - 05-expandable-10-foot-hub-cross-ecosystem-session-management

actuals:
  tokens: 23955
  tasks: 2
  commits: 2
plan_head_before: 0f0836137aa53a0c50a9479f5435aa0222e17e94
plan_head_after: ad790a48dfd54e9df32c6e612697e27f9d8c5361

tech-stack:
  added: []
  patterns:
    - "Clock-injected value-type navigation reducer (handle(_:at:) + tick(at:) + nextDeadline)"
    - "Schmitt-trigger radial deadzone (0.18 engage / 0.14 release) with 32-degree cardinal sector lock"
    - "Orthogonal OverlayPresentation x OverlayModal state machine with symmetric 120ms open/close input drain guard"
    - "Default-implemented protocol extension on ControllerInputServing for staged multi-wave evolution"

key-files:
  created:
    - Packages/MacGameBar/Sources/MacGameBarCore/Models/NavigationModels.swift
    - Packages/MacGameBar/Sources/MacGameBarCore/Navigation/FocusNavigationEngine.swift
    - Packages/MacGameBar/Sources/MacGameBarCore/State/AppStateMachine.swift
    - Packages/MacGameBar/Tests/MacGameBarCoreTests/FocusNavigationEngineTests.swift
    - Packages/MacGameBar/Tests/MacGameBarCoreTests/AppStateMachineTests.swift
    - Packages/MacGameBar/Tests/MacGameBarCoreTests/DrainGuardTests.swift
  modified:
    - Packages/MacGameBar/Sources/MacGameBarCore/Models/AgentDiagnostics.swift
    - Packages/MacGameBar/Sources/MacGameBarCore/Protocols/AgentServiceProtocols.swift

key-decisions:
  - "Used Schmitt-trigger radial deadzone (0.18 activation, 0.14 release) paired with 32-degree cardinal half-angle sectors to eliminate diagonal drift and threshold chatter"
  - "Preserved preferredGridColumn across vertical rows and partial bottom rows so console-style 2D grid navigation restores original column cleanly"
  - "Added configurable longPressOpensFullScreenHub (default false) on AppStateMachine so Phase 2 defaults Guide long-press to compactBar while Phase 5 can opt into direct fullScreenHub"
  - "Used binary-safe cmd /c tar-over-SSH sync from Windows PowerShell 5.1 host to prevent PowerShell text-pipeline corruption of binary tar streams"

patterns-established:
  - "MacGameBarCore remains strictly Foundation-only with zero AppKit/SwiftUI/IOKit/GameController imports and zero wall-clock timers"
  - "Confirmation modals always focus Cancel by default, trap D-pad/stick/LB/RB inside modal bounds, and restore exact saved FocusNodeID on pop"
  - "Every overlay open and dismiss transition engages a 120ms drainUntil window using 1e-6 IEEE 754 timing epsilon"

requirements-completed:
  - INPUT-03
  - INPUT-04
  - UI-04

coverage:
  - id: D1
    description: "FocusNavigationEngine handles 18% radial deadzone, release hysteresis, cardinal angle lock, 400ms/100ms delta-time key repeat, 2D spatial/zone traversal, LB/RB zone cycling, and strict modal focus trapping with exact prior-focus restoration"
    requirement: INPUT-03
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/FocusNavigationEngineTests.swift#FocusNavigationEngineTests"
        status: pass
    human_judgment: false
  - id: D2
    description: "AppStateMachine enforces orthogonal OverlayPresentation x OverlayModal transitions, active-only navigation forwarding gating, and strict 120ms open/close input drain guards rejecting ghost inputs before 120ms"
    requirement: INPUT-04
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/AppStateMachineTests.swift#AppStateMachineTests"
        status: pass
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/DrainGuardTests.swift#DrainGuardTests"
        status: pass
    human_judgment: false
  - id: D3
    description: "Contextual XboxGlyphPrompt resolution adapts button prompts for active focus nodes, presentation modes, and confirmation modals, with default-ON audio/haptic feedback settings in AgentSettings"
    requirement: UI-04
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/FocusNavigationEngineTests.swift#contextualXboxGlyphPrompts"
        status: pass
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/AppStateMachineTests.swift#agentSettingsDefaultsAndBackwardCompatibility"
        status: pass
    human_judgment: false

duration: 6min
completed: 2026-12-03
status: complete
---

# Phase 2 Plan 01: Core Navigation Engine, Orthogonal AppStateMachine & 120ms Drain Guard Summary

**Pure-Swift Foundation-only `FocusNavigationEngine`, orthogonal `AppStateMachine` with 120ms open/close input drain guards, contextual `XboxGlyphPrompt` resolution, and 17 new Swift Testing cases passing alongside all 35 Phase 1 tests on Apple Silicon**

## Performance

- **Duration:** 6 min
- **Started:** 2026-12-03T10:38:57Z
- **Completed:** 2026-12-03T10:45:11Z
- **Tasks:** 2
- **Files modified:** 8

## Accomplishments
- Implemented pure-Swift, Foundation-only navigation & overlay domain contracts (`NavigationModels.swift`), backward-compatible Phase 2 `AgentSettings` toggles (`uiAudioFeedbackEnabled`, `hapticFeedbackEnabled`, `elevatedOverlayLevel`), and active-only `ControllerInputServing` navigation stream contract with safe default extensions.
- Built deterministic clock-injected `FocusNavigationEngine` supporting 18% radial deadzone with 14% release hysteresis, 32-degree cardinal angle lock, 400ms initial / 100ms repeat delta-time cadence, spatial traversal across horizontal strips, vertical lists, and multi-row 2D grids (preserving preferred columns across partial bottom rows), `LB`/`RB` zone cycling, strict modal focus trapping with exact prior-focus restoration, and contextual `XboxGlyphPrompt` resolution.
- Built pure-Swift orthogonal `AppStateMachine` (`OverlayPresentation` x `OverlayModal`) emitting `setNavigationForwarding`, `presentOverlay`, `dismissOverlay`, feedback cues, and deterministic timer deadlines while enforcing a strict 120ms input drain guard on both overlay open and overlay close transitions.
- Verified 11 Swift Testing suites (52 total tests: 35 Phase 1 + 17 new Phase 2) and full `MacGameBar` product build live on `ssh macmini` (Apple Silicon Swift 6.1.2 CLT, `MacOSX15.5.sdk`) with zero warnings and zero regressions.

## Task Commits

Each task was committed atomically:

1. **Task 1: Implement Core Navigation Contracts, FocusNavigationEngine & Orthogonal AppStateMachine** - `12699c7` (feat)
2. **Task 2: Add Comprehensive Swift Testing Suites for FocusNavigationEngine, AppStateMachine & 120ms Drain Guards** - `ad790a4` (test)

## Files Created/Modified
- `Packages/MacGameBar/Sources/MacGameBarCore/Models/NavigationModels.swift` - Foundation-only Sendable navigation signals, commands, focus graph geometry, `XboxGlyphPrompt`, `OverlayPresentation`, `OverlayModal`, `FeedbackCue`, and `AppEffect` contracts.
- `Packages/MacGameBar/Sources/MacGameBarCore/Models/AgentDiagnostics.swift` - Extended `AgentSettings` with backward-compatible default-ON `uiAudioFeedbackEnabled` & `hapticFeedbackEnabled` plus default-OFF `elevatedOverlayLevel`.
- `Packages/MacGameBar/Sources/MacGameBarCore/Protocols/AgentServiceProtocols.swift` - Added `navigationStream` and `setNavigationForwardingEnabled(_:)` to `ControllerInputServing` with default no-op protocol extension.
- `Packages/MacGameBar/Sources/MacGameBarCore/Navigation/FocusNavigationEngine.swift` - Deterministic spatial focus navigation engine with 18% radial deadzone, release hysteresis, cardinal angle lock, 400ms/100ms delta-time key repeat, modal focus trap/restore, and contextual glyph prompt resolver.
- `Packages/MacGameBar/Sources/MacGameBarCore/State/AppStateMachine.swift` - Orthogonal `OverlayPresentation` x `OverlayModal` reducer with symmetric 120ms open/close input drain guards and active-only forwarding gating.
- `Packages/MacGameBar/Tests/MacGameBarCoreTests/FocusNavigationEngineTests.swift` - 7 Swift Testing cases verifying deadzone, hysteresis, cardinal lock, repeat cadence, 2D spatial/zone traversal, modal trap/restore, and contextual glyph prompts.
- `Packages/MacGameBar/Tests/MacGameBarCoreTests/AppStateMachineTests.swift` - 5 Swift Testing cases verifying TriggerEvent toggling, forwarding gating, `Y`/`B` presentation hierarchy, confirmation modal lifecycle, `AgentSettings` defaults, and wake/disconnect resilience.
- `Packages/MacGameBar/Tests/MacGameBarCoreTests/DrainGuardTests.swift` - 5 Swift Testing cases verifying 120ms open/close ghost-input drain guards, exact boundary unlock across IEEE 754 timestamps, anti-accidental-dismissal, and rapid reopen deadline resets.

## Decisions Made
- Added Schmitt-trigger release hysteresis (`0.14`) alongside the `0.18` radial activation deadzone and `32°` cardinal half-angle sectors to eliminate diagonal hops and boundary noise chatter.
- Added `longPressOpensFullScreenHub: Bool = false` on `AppStateMachine` so Phase 2 opens `.compactBar` by default while remaining ready for Phase 5 full-screen hub shortcuts without breaking callers.

## Deviations from Plan

None - plan executed exactly as written.

## Issues Encountered
- Initial `tar ... | ssh ...` invocation directly inside Windows PowerShell 5.1 corrupted the binary tar pipe (`tar: Damaged tar archive`) because PowerShell 5.1 converts native pipeline stdout through text encoding. Switched to `cmd /c 'tar ... -czf - . | ssh ... "tar -xzf - -C ..."'` and verified remote file presence before compiling and running `swift test` on `macmini`.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness
- `MacGameBarCore` navigation contracts, `FocusNavigationEngine`, `AppStateMachine`, and `ControllerInputServing` extensions are complete, tested, and ready for Wave 2 (`02-02-PLAN.md`: `GameOverlayPanel`, `OverlayPanelController`, live `GCControllerSource` navigation forwarding, `FeedbackService`, and `AgentCoordinator` integration).

## Self-Check: PASSED

- All 8 created/modified files exist on disk with LF line endings and zero forbidden imports or stubs.
- Commits `12699c7` and `ad790a4` verified as ancestors of `HEAD` (`ad790a48dfd54e9df32c6e612697e27f9d8c5361`).
- Live verification on `ssh macmini`: 11 Swift Testing suites / 52 tests passed (0 failures) and `MacGameBar` executable product built cleanly under Swift 6.1.2 (`MacOSX15.5.sdk`).

---
*Phase: 02-translucent-game-bar-overlay-gamepad-navigation-input-isolat*
*Completed: 2026-12-03*
