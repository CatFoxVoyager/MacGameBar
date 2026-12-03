---
phase: 01-native-agent-foundation-dual-layer-controller-engine
plan: "03"
subsystem: trigger-engine
tags: [swift-6, pure-swift, clock-injected, trigger-engine, deduplication, fallback-chord, multi-controller, swift-testing]

# Dependency graph
requires:
  - phase: 01-native-agent-foundation-dual-layer-controller-engine
    provides: "Foundation-only DomainModels (ControllerID, ChordButton, FallbackChordPreset, InputSource, TriggerKind, TriggerEvent, RawInputSignal) and SwiftPM MacGameBarCore/MacGameBarCoreTests targets from 01-01"
provides:
  - "Deterministic clock abstraction (MonotonicClock, SystemMonotonicClock) for zero-sleep unit testing and systemUptime runtime injection"
  - "50ms cross-source GuideDeduplicator coalescing GCController and IOHIDManager Guide deliveries with gcController ID attribution hints"
  - "Pure-Swift clock-injected TriggerEngine with <500ms guideShortPress vs >=500ms single-fire guideLongPress, 250ms curated 5-preset fallback chord detection with per-controller isolation, multi-controller activeControllerID handoff, and disconnect/systemDidWake held-state flush"
  - "23 new Swift Testing unit tests across 5 suites (35/35 total tests across 8 suites passing in 0.001s on live Apple M2 Swift 6.1.2 CLT)"
affects: [01-04, 01-05, phase-2-overlay, phase-4-guide-arbitration]

# Actuals (#2632, #3968)
actuals:
  tokens: 14240
  tasks: 2
  commits: 2
plan_head_before: ba18d7f5bcc0ad06e8730f2e7708cf5261dddfce
plan_head_after: 07fafcf1a9fafdc979a7cdeb39dfdf94ca10f5fe

# Tech tracking
tech-stack:
  added: [MonotonicClock protocol, GuideDeduplicator 50ms coalescer, clock-injected TriggerEngine state machine]
  patterns:
    - "100% deterministic zero-timer pure-Swift reducer returning TriggerEngineOutput (.trigger, .scheduleTimer(deadline:), .cancelTimers)"
    - "1-microsecond IEEE 754 timing epsilon (1e-6s) preventing binary float drift at exact 50ms/250ms/500ms boundaries across arbitrary base timestamps"
    - "Global cross-source 50ms Guide deduplication with sourceControllerIDs set tracking so disconnect of either HID or GCController ID cleanly flushes held state"
    - "Strict per-ControllerID pressed button sets preventing cross-controller chord contamination (T-01-07) and deterministic sorted tie-breaking in tick(at:)"

key-files:
  created:
    - Packages/MacGameBar/Sources/MacGameBarCore/Engine/MonotonicClock.swift
    - Packages/MacGameBar/Sources/MacGameBarCore/Engine/GuideDeduplicator.swift
    - Packages/MacGameBar/Sources/MacGameBarCore/Engine/TriggerEngine.swift
    - Packages/MacGameBar/Tests/MacGameBarCoreTests/TriggerEngineTests.swift
    - Packages/MacGameBar/Tests/MacGameBarCoreTests/DualSourceDeduplicationTests.swift
    - Packages/MacGameBar/Tests/MacGameBarCoreTests/FallbackChordTests.swift
    - Packages/MacGameBar/Tests/MacGameBarCoreTests/MultiControllerTrackerTests.swift
    - Packages/MacGameBar/Tests/MacGameBarCoreTests/ReconnectResilienceTests.swift
  modified: []

key-decisions:
  - "Used a 1-microsecond timing epsilon (1e-6s) on 50ms/250ms/500ms comparisons so IEEE 754 fractional subtractions (e.g., 1.050 - 1.000 = 0.050000000000000044 and 0.600 - 0.100 = 0.49999999999999994) behave with exact millisecond determinism."
  - "Tracked sourceControllerIDs alongside attributed controllerID on GuideHoldState so dual-source Guide holds (ioHID + gcController controllerIDHint) flush cleanly regardless of which controller ID emits .controllerDisconnected."
  - "Cleared in-flight chord holds in both fallbackChordPreset.didSet and @discardableResult setFallbackChordPreset(_:) so mid-hold preset switches never emit spurious triggers."
  - "Classified un-ticked Guide releases at >= 500ms as .guideLongPress (when !longPressFired) while suppressing release completely when longPressFired is already true, guarding against delayed OS timer wakeups without ever double-firing."

patterns-established:
  - "MacGameBarCore remains strictly Foundation-only with zero AppKit/SwiftUI/GameController/IOKit/ServiceManagement imports and zero Task.sleep/DispatchQueue calls."
  - "All Swift Testing suites use throwing @Test functions with try #require and deterministic injected TimeInterval timestamps for sub-millisecond CI execution."

requirements-completed: [INPUT-01, INPUT-02, AGENT-03]

coverage:
  - id: D1
    description: "Guide short press (<500ms, e.g. 120ms & 499ms) vs single-fire long press (>=500ms) with release & 6-second hardware power-off suppression"
    requirement: INPUT-01
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/TriggerEngineTests.swift (5 tests)"
        status: pass
    human_judgment: false
  - id: D2
    description: "50ms dual-source (GCController vs IOHIDManager) Guide coalescing across 49ms/50ms/51ms boundaries, gcController ID preference, and single-source fallback"
    requirement: INPUT-01
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/DualSourceDeduplicationTests.swift (5 tests)"
        status: pass
    human_judgment: false
  - id: D3
    description: "All 5 curated FallbackChordPreset options (viewMenu, lbRbView, lbRbMenu, menuL3, disabled) requiring 250ms hold, rejecting 249ms/quick taps, single-fire until release, preset-switch reset, and cross-controller isolation"
    requirement: INPUT-02
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/FallbackChordTests.swift (6 tests, 4-preset parameterized)"
        status: pass
    human_judgment: false
  - id: D4
    description: "Multi-controller activeControllerID handoff across Guide and fallback chords without Player 1 lock, plus unmatched IOHID attribution"
    requirement: INPUT-01
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/MultiControllerTrackerTests.swift (3 tests)"
        status: pass
    human_judgment: false
  - id: D5
    description: "Controller disconnect and systemDidWake held-state flush (Guide, chords, deduplicator) emitting zero phantom triggers and allowing immediate post-reconnect/post-wake re-arm"
    requirement: AGENT-03
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/ReconnectResilienceTests.swift (4 tests)"
        status: pass
    human_judgment: false

# Metrics
duration: 8min
completed: 2026-12-03
status: complete
---

# Phase 01 Plan 03: Pure-Swift TriggerEngine & GuideDeduplicator Summary

**Clock-injected Foundation-only `TriggerEngine` and 50ms `GuideDeduplicator` implementing `<500ms`/`>=500ms` Guide classification, 250ms 5-preset fallback chords with cross-controller isolation, multi-controller handoff, and disconnect/wake flush — verified with 35/35 passing Swift Testing tests across 8 suites on Apple M2 Swift 6.1.2 CLT**

## Performance

- **Duration:** 8 min
- **Started:** 2026-12-03T08:43:39Z
- **Completed:** 2026-12-03T08:52:07Z
- **Tasks:** 2 (strict TDD RED → GREEN per task)
- **Files created:** 8

## Accomplishments

- Implemented `MonotonicClock` and `SystemMonotonicClock` (`ProcessInfo.processInfo.systemUptime` + `Date()`) in `MacGameBarCore/Engine/MonotonicClock.swift`.
- Implemented 50ms dual-source `GuideDeduplicator` in `MacGameBarCore/Engine/GuideDeduplicator.swift` coalescing `InputSource.gcController` and `InputSource.ioHID` deliveries globally across both press-down and release-up events, emitting `.controllerIDHint` when `gcController` arrives after `ioHID`, and handling IEEE 754 boundary precision cleanly at 49ms / 50ms / 51ms.
- Implemented deterministic pure-Swift `TriggerEngine` in `MacGameBarCore/Engine/TriggerEngine.swift` with zero internal timers (`Task.sleep` / `DispatchQueue`):
  - Guide short press (`<500ms`, including exact `499ms`) vs single-fire long press (`>=500ms`, suppressing subsequent ticks through 6s hardware power-off hold and release).
  - Per-controller 250ms simultaneous hold fallback chord detector across all 5 curated `FallbackChordPreset` options (`viewMenu`, `lbRbView`, `lbRbMenu`, `menuL3`, `disabled`), rejecting quick taps (`249ms`), requiring release before re-arm, resetting on mid-hold preset change, and enforcing strict per-controller isolation (`T-01-07`).
  - Seamless multi-controller `activeControllerID` handoff across Guide and chord triggers with no Player 1 lock (`D-07`).
  - Full held-state and deduplicator flush on `.controllerDisconnected` and `.systemDidWake` (`AGENT-03`, `T-01-06`), rescheduling any remaining deadline on other connected controllers when an unrelated controller disconnects.
- Authored 5 comprehensive Swift Testing suites (23 new tests; 35 total across all 8 suites) following genuine TDD RED → GREEN verification live on `ssh macmini`.

## Verification Evidence (Live `ssh macmini`)

- **Task 1 TDD RED:** `swift test --package-path Packages/MacGameBar --filter "TriggerEngineTests|DualSourceDeduplicationTests"` -> Exit code `1` (`Test run with 10 tests failed after 0.002 seconds with 46 issues`).
- **Task 1 TDD GREEN:** `swift test --package-path Packages/MacGameBar --filter "TriggerEngineTests|DualSourceDeduplicationTests"` -> Exit code `0` (`Test run with 10 tests passed after 0.001 seconds`, 0 compiler warnings).
- **Task 2 TDD RED:** `swift test --package-path Packages/MacGameBar --filter "FallbackChordTests|MultiControllerTrackerTests|ReconnectResilienceTests"` -> Exit code `1` (`Test run with 13 tests failed after 0.005 seconds with 57 issues`).
- **Task 2 Full Suite TDD GREEN:** `swift test --package-path Packages/MacGameBar`
  - **Exit code:** `0`
  - **Observed result:** `Build complete! (0.86s)` and `Test run with 35 tests passed after 0.001 seconds.` (`Testing Library Version: 124.4`, `arm64e-apple-macos14.0`, zero compiler warnings):
    - `Agent State & Core Domain Smoke Tests`: 4/4 passed
    - `Diagnostic Log & Settings Persistence Tests`: 4/4 passed
    - `Login Item Coordinator Tests`: 4/4 passed
    - `TriggerEngine Guide Short & Long Press Tests`: 5/5 passed
    - `Dual-Source Guide Deduplication Tests`: 5/5 passed
    - `Curated Fallback Chord Tests`: 6/6 passed (including 4-preset parameterized boundary test)
    - `Multi-Controller Active Routing Tests`: 3/3 passed
    - `Disconnect & Sleep-Wake Resilience Tests`: 4/4 passed
- **Product Build Verification:** `swift build --package-path Packages/MacGameBar --product MacGameBar` -> Exit code `0` (`Build of product 'MacGameBar' complete! (0.16s)`).
- **Static Invariant Checks:**
  - Every file under `Packages/MacGameBar/Sources/MacGameBarCore/` imports exclusively `Foundation` (zero `AppKit`, `SwiftUI`, `GameController`, `IOKit`, `ServiceManagement`, `Task.sleep`, or `DispatchQueue`).
  - Zero stub/TODO/FIXME markers across all 8 created files.
  - All 8 `.swift` files verified LF (`\n`) line endings.

## Task Commits

Each task was committed atomically:

1. **Task 1: Implement MonotonicClock, GuideDeduplicator (50ms) & Guide Short/Long Press Engine with Tests** - `84d7e6b` (feat)
2. **Task 2: Complete Curated 250ms Fallback Chord, Multi-Controller Routing & Disconnect/Wake Resilience with Tests** - `07fafcf` (feat)

## Files Created/Modified

- `Packages/MacGameBar/Sources/MacGameBarCore/Engine/MonotonicClock.swift` — `MonotonicClock` protocol and `SystemMonotonicClock` backed by `ProcessInfo.processInfo.systemUptime`.
- `Packages/MacGameBar/Sources/MacGameBarCore/Engine/GuideDeduplicator.swift` — 50ms cross-source Guide press/release coalescer (`GuideDeduplicationDecision`, `GuideDeduplicator`).
- `Packages/MacGameBar/Sources/MacGameBarCore/Engine/TriggerEngine.swift` — Clock-injected `TriggerEngine` and `TriggerEngineOutput` handling Guide short/long classification, 250ms 5-preset fallback chords, multi-controller active handoff, and disconnect/wake flush.
- `Packages/MacGameBar/Tests/MacGameBarCoreTests/TriggerEngineTests.swift` — 5 tests covering 120ms/499ms short press, 500ms single-fire long press, 6s hardware power-off suppression, fractional IEEE 754 timestamps, and `SystemMonotonicClock`.
- `Packages/MacGameBar/Tests/MacGameBarCoreTests/DualSourceDeduplicationTests.swift` — 5 tests covering `ioHID`->`gcController` and `gcController`->`ioHID` coalescing, exact 49ms/50ms/51ms boundaries, `ioHID`-only fallback, and `gcController`-only fallback.
- `Packages/MacGameBar/Tests/MacGameBarCoreTests/FallbackChordTests.swift` — 6 tests covering all 4 active presets (parameterized 249ms vs 250ms hold), quick tap rejection, single-fire until release & re-arm, `.disabled` preset suppression, mid-hold preset switch reset, and cross-controller isolation.
- `Packages/MacGameBar/Tests/MacGameBarCoreTests/MultiControllerTrackerTests.swift` — 3 tests covering Guide/chord `activeControllerID` handoff without Player 1 lock, inactive controller disconnect isolation, and unmatched `ioHID` attribution.
- `Packages/MacGameBar/Tests/MacGameBarCoreTests/ReconnectResilienceTests.swift` — 4 tests covering mid-Guide disconnect, mid-chord disconnect, multi-controller `systemDidWake` full flush + deduplicator reset, and remaining-controller deadline rescheduling.

## Decisions Made

- Introduced a `1e-6` (1-microsecond) timing epsilon on 50ms/250ms/500ms threshold checks to eliminate IEEE 754 `Double` representation drift (e.g., `1.050 - 1.000` exceeding `0.050` by `4.16e-17` and `0.600 - 0.100` falling short of `0.500` by `5.55e-17`) while preserving exact millisecond discrimination.
- Stored `sourceControllerIDs: Set<ControllerID>` on `GuideHoldState` alongside the attributed `controllerID` so a dual-source press where `gcController` updates attribution via `.controllerIDHint` still flushes cleanly if either the HID or GCController ID disconnects mid-hold.
- Sorted simultaneously expiring chord holds by `(holdStart, controllerID.rawValue)` inside `tick(at:)` to guarantee deterministic event ordering independent of Swift `Dictionary` hash randomization.

## Deviations from Plan

None - plan executed exactly as written.

## Known Stubs

None.

## Issues Encountered

None.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- Wave 2 is now 100% complete (`01-02` and `01-03` both verified and committed).
- Pure-Swift `MonotonicClock`, `GuideDeduplicator`, and `TriggerEngine` are ready for Wave 3 (`01-04`) live `GCControllerSource`, `IOHIDPassiveSource`, `DualGamepadAdapter`, and `AgentCoordinator` integration.

---
*Phase: 01-native-agent-foundation-dual-layer-controller-engine*
*Completed: 2026-12-03*

## Self-Check: PASSED

- Verified all 8 source/test files plus `01-03-SUMMARY.md` exist on disk.
- Verified task commits `84d7e6b` and `07fafcf` exist in git history (`HEAD`).
- Verified live `ssh macmini` `swift test --package-path Packages/MacGameBar` (35/35 tests across 8 suites passed in 0.001s) and `swift build --package-path Packages/MacGameBar --product MacGameBar` (exit 0, zero warnings).
