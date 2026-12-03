---
phase: 01-native-agent-foundation-dual-layer-controller-engine
plan: "04"
subsystem: macos-adapters
tags: [swift-6, gccontroller, iohidmanager, smappservice, tcc-input-monitoring, appkit-nspanel, agent-coordinator]

# Dependency graph
requires:
  - phase: 01-native-agent-foundation-dual-layer-controller-engine
    provides: "Immutable AgentServiceProtocols (ControllerInputServing, PermissionsChecking, LoginItemManaging), DomainModels, AgentDiagnostics, and walking-skeleton AgentCoordinator from 01-01"
  - phase: 01-native-agent-foundation-dual-layer-controller-engine
    provides: "Pure-Swift MonotonicClock, GuideDeduplicator, and TriggerEngine state machine from 01-03"
provides:
  - "Background GCControllerSource setting shouldMonitorBackgroundEvents=true, dedicated serial handlerQueue, buttonHome gesture opt-out, 5 curated chord button bindings, battery telemetry, and wake rescan"
  - "Strictly passive IOHIDPassiveSource (kIOHIDOptionsTypeNone, GCD dispatch queue + cancel-handler safe context teardown, Consumer 0x0C/0x0223 Xbox/gamepad filter, Vendor 0x045E .debug telemetry, HID transport hints)"
  - "DualGamepadAdapter conforming verbatim to ControllerInputServing with HID/GCController transport correlation and silent NSWorkspace.didWakeNotification reconnect"
  - "LoginItemService (SMAppService.mainApp verbatim to LoginItemManaging), PermissionsService (IOHIDCheckAccess/IOHIDRequestAccess + System Settings deep-links verbatim to PermissionsChecking), and AppKit DiagnosticFeedbackService (Tink/Pop NSSound + non-activating 1.5s HUD test banner)"
  - "Full AgentCoordinator wiring DualGamepadAdapter -> TriggerEngine -> single on-demand cancellable deadline Task (zero idle polling), Pitfall 5 HID-only controller attribution, UserDefaults persistence, and live TCC refresh"
affects: [01-05, phase-2-overlay, phase-4-guide-arbitration]

# Actuals (#2632, #3968)
actuals:
  tokens: 14430
  tasks: 2
  commits: 2
plan_head_before: e2c11c90c7250709727e218481e98981d6c9ba14
plan_head_after: b34f475013d7d69b4f082f765fbd54823936983f

# Tech tracking
tech-stack:
  added: [GameController background monitoring, IOKit.hid + IOKit.hidsystem passive GCD IOHIDManager, ServiceManagement SMAppService.mainApp, AppKit NSPanel + NSVisualEffectView non-activating test banner]
  patterns:
    - "Swift 6.1.2 strict-concurrency HID C-callback bridge using Unmanaged.passRetained(HIDCallbackBox) released strictly inside IOHIDManagerSetCancelHandler (via @unchecked Sendable HIDCancelContext)"
    - "Single on-demand cancellable deadline Task in AgentCoordinator sleeping until TriggerEngine.nextDeadline (0% idle polling when no trigger button is held)"
    - "Pitfall 5 HID-only trigger attribution resolving raw hid:045e:* IDs cleanly to the sole or most-recent connected GCController snapshot"
    - "AppKit-pure MacGameBarMacOS adapter tier (zero SwiftUI imports, zero third-party packages, zero UNUserNotificationCenter calls)"

key-files:
  created:
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Input/GCControllerSource.swift
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Input/IOHIDPassiveSource.swift
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Input/DualGamepadAdapter.swift
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/LoginItemService.swift
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/PermissionsService.swift
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/DiagnosticFeedbackService.swift
  modified:
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift

key-decisions:
  - "Built DiagnosticFeedbackService with pure AppKit (NSPanel + NSVisualEffectView .hudWindow + NSStackView) instead of importing SwiftUI into MacGameBarMacOS, keeping the OS adapter library cleanly decoupled from MacGameBarUI while guaranteeing zero focus stealing (.nonactivatingPanel, orderFrontRegardless, ignoresMouseEvents)."
  - "Wrapped the IOHIDManager and raw context pointer in a private @unchecked Sendable HIDCancelContext passed to IOHIDManagerSetCancelHandler so Swift 6.1.2 strict concurrency compiles cleanly with zero warnings while closing and releasing strictly after GCD drain."
  - "Added a remaining-time loop guard inside AgentCoordinator.scheduleDeadlineTask(for:) so OS timer wakeup jitter slightly before clock.now >= deadline never stalls a pending Guide long-press or 250ms chord tick."
  - "Filtered Microsoft Vendor ID 0x045E .debug HID telemetry in IOHIDPassiveSource to button/consumer/vendor-page elements so USB-C Guide diagnosis captures any alternate usage without analog joystick axis noise."

patterns-established:
  - "AgentServiceProtocols.swift remains untouched; all live OS adapters conform verbatim to ControllerInputServing, PermissionsChecking, and LoginItemManaging."
  - "NoOp walking-skeleton providers removed from AgentCoordinator.swift; default AgentCoordinator() wires live DualGamepadAdapter, PermissionsService, LoginItemService, DiagnosticFeedbackService, and SystemMonotonicClock while keeping optional protocol injection for tests."
  - "All 7 MacGameBarMacOS files use OSLog exclusively (zero print()), zero deprecated macOS APIs, zero exclusive HID device seizure, and LF line endings."

requirements-completed: [AGENT-01, AGENT-02, AGENT-03, INPUT-01, INPUT-02]

coverage:
  - id: D1
    description: "Dual-layer macOS controller capture (GCControllerSource + passive IOHIDPassiveSource + DualGamepadAdapter) compiling cleanly on Swift 6.1.2 MacOSX15.5.sdk and conforming verbatim to ControllerInputServing"
    requirement: INPUT-01
    verification:
      - kind: integration
        ref: "ssh macmini: swift build --package-path Packages/MacGameBar --target MacGameBarMacOS"
        status: pass
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests (35/35 tests across 8 suites)"
        status: pass
    human_judgment: false
  - id: D2
    description: "Fallback chord GCController bindings (all 5 curated preset buttons) wired into TriggerEngine via AgentCoordinator with single on-demand deadline Task"
    requirement: INPUT-02
    verification:
      - kind: integration
        ref: "ssh macmini: swift build --package-path Packages/MacGameBar --product MacGameBar"
        status: pass
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/FallbackChordTests.swift (6 tests)"
        status: pass
    human_judgment: false
  - id: D3
    description: "Silent sleep/wake reconnect via NSWorkspace.didWakeNotification flushing TriggerEngine holds, re-arming passive IOHIDManager, and rescanning GCController without UNUserNotificationCenter"
    requirement: AGENT-03
    verification:
      - kind: integration
        ref: "ssh macmini: swift build --package-path Packages/MacGameBar --target MacGameBarMacOS"
        status: pass
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/ReconnectResilienceTests.swift (4 tests)"
        status: pass
    human_judgment: false
  - id: D4
    description: "LoginItemService (SMAppService.mainApp), PermissionsService (IOHIDCheckAccess/RequestAccess + System Settings deep-links), and DiagnosticFeedbackService (NSSound + non-activating HUD banner)"
    requirement: AGENT-02
    verification:
      - kind: integration
        ref: "ssh macmini: swift build --package-path Packages/MacGameBar --product MacGameBar"
        status: pass
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/LoginItemCoordinatorTests.swift (4 tests)"
        status: pass
    human_judgment: false
  - id: D5
    description: "Live physical Xbox controller BLE 5.x / USB-C Guide capture, 250ms chord contention, sleep/wake hardware reconnect, and SMAppService reboot behavior on Apple Silicon Mac mini"
    requirement: AGENT-01
    verification: []
    human_judgment: true
    rationale: "Live physical Xbox hardware trigger delivery, macOS 27.2.1 Guide interception timing, USB-C HID usage inspection, and real sleep/wake + reboot behavior require interactive on-device UAT (scheduled in Plan 01-05 Task 2)."

# Metrics
duration: 5min
completed: 2026-12-03
status: complete
---

# Phase 01 Plan 04: Live macOS Dual-Layer Input Adapters, Lifecycle Services & Full AgentCoordinator Wiring Summary

**Complete `MacGameBarMacOS` OS adapter tier (`GCControllerSource`, passive GCD `IOHIDPassiveSource`, wake-resilient `DualGamepadAdapter`, `LoginItemService`, `PermissionsService`, AppKit `DiagnosticFeedbackService`) and full `AgentCoordinator` -> `TriggerEngine` wiring compiling with zero warnings on Swift 6.1.2 (`MacOSX15.5.sdk`) and passing all 35/35 Swift Testing tests on live `ssh macmini`**

## Performance

- **Duration:** 5 min
- **Started:** 2026-12-03T08:55:12Z
- **Completed:** 2026-12-03T09:00:27Z
- **Tasks:** 2
- **Files created:** 6
- **Files modified:** 1

## Accomplishments

- Implemented `GCControllerSource` (`Packages/MacGameBar/Sources/MacGameBarMacOS/Input/GCControllerSource.swift`): enables `GCController.shouldMonitorBackgroundEvents = true` before scanning or observing connect/disconnect notifications, assigns a dedicated serial `DispatchQueue(label: "com.macgamebar.gccontroller", qos: .userInteractive)` on connect and wake rescan, disables `buttonHome?.preferredSystemGestureState` where permitted, binds all 5 buttons referenced by curated `FallbackChordPreset` options (`view`, `menu`, `leftShoulder`, `rightShoulder`, `leftThumbstickButton`), tracks stable per-controller IDs, and publishes battery & transport-correlated `ControllerSnapshot` arrays.
- Implemented `IOHIDPassiveSource` (`Packages/MacGameBar/Sources/MacGameBarMacOS/Input/IOHIDPassiveSource.swift`): imports `IOKit.hid` and `IOKit.hidsystem`, passively checks `IOHIDCheckAccess(kIOHIDRequestTypeListenEvent)` without forcing a launch modal, creates a strictly passive `IOHIDManager` with `IOOptionBits(kIOHIDOptionsTypeNone)` (never exclusive seizure), matches only Generic Desktop Gamepad/Multi-Axis and Consumer `0x0C` (`0x0223` / Microsoft VID `0x045E`, never keyboards), closes and releases `Unmanaged.passRetained(HIDCallbackBox)` strictly inside `IOHIDManagerSetCancelHandler`, emits `.guideButtonChanged` for `0x0C`/`0x0223` filtered to Xbox/gamepad devices, records `.debug` `OSLog` telemetry for Microsoft `0x045E` non-zero button/consumer/vendor presses (Research Open Question #1), and tracks live HID transport hints (`BLE` / `BT` / `USB`).
- Implemented `DualGamepadAdapter` (`Packages/MacGameBar/Sources/MacGameBarMacOS/Input/DualGamepadAdapter.swift`): conforms verbatim to `ControllerInputServing`, merges `GCControllerSource` and `IOHIDPassiveSource` streams, correlates HID transport hints with `GCController` inventory snapshots, refreshes passive HID monitoring on demand without app restart, and observes `NSWorkspace.didWakeNotification` to silently emit `.systemDidWake`, re-arm `IOHIDPassiveSource`, and rescan `GCController.controllers()` with zero `UNUserNotificationCenter` usage.
- Implemented macOS lifecycle services:
  - `LoginItemService` (`SMAppService.mainApp` verbatim to `LoginItemManaging` with live non-cached status reads and `openSystemSettingsLoginItems()`).
  - `PermissionsService` (`IOHIDCheckAccess`/`IOHIDRequestAccess` verbatim to `PermissionsChecking` plus Input Monitoring primary/fallback and Game Controllers System Settings deep-links).
  - `DiagnosticFeedbackService` (optional subtle `Tink`/`Pop` `NSSound` cues and auto-dismissing 1.5s `.nonactivatingPanel` AppKit HUD test banner at top-right of `NSScreen.main`).
- Replaced walking-skeleton no-op defaults in `AgentCoordinator.swift` with live `DualGamepadAdapter`, `PermissionsService`, `LoginItemService`, `DiagnosticFeedbackService`, and `SystemMonotonicClock`, wiring `inputService.signalStream` into `TriggerEngine` with a single on-demand cancellable deadline `Task` (zero idle timers), Pitfall 5 HID-to-`GCController` attribution, live `isActive` snapshot marking, 50-entry trigger log, 400ms icon pulse, and automatic `refreshHIDMonitoring()` when Input Monitoring transitions to `.granted`.

## Verification Evidence (Live `ssh macmini`)

- **Task 1 (`MacGameBarMacOS` + full test suite):**
  - `swift build --package-path Packages/MacGameBar --target MacGameBarMacOS` -> Exit code `0`, `Build of target: 'MacGameBarMacOS' complete! (1.74s)`, zero warnings.
  - `swift test --package-path Packages/MacGameBar` -> Exit code `0`, `Test run with 35 tests passed after 0.001 seconds.` (`Testing Library Version: 124.4`).
- **Task 2 (Full `MacGameBarMacOS` + test suite + arm64 `MacGameBar` product):**
  - `swift build --package-path Packages/MacGameBar --target MacGameBarMacOS` -> Exit code `0`, `Build of target: 'MacGameBarMacOS' complete! (1.17s)`, zero warnings.
  - `swift test --package-path Packages/MacGameBar` -> Exit code `0`, `Build complete! (1.19s)`, `Test run with 35 tests passed after 0.001 seconds.` across all 8 suites (zero warnings).
  - `swift build --package-path Packages/MacGameBar --product MacGameBar` -> Exit code `0`, `Build of product 'MacGameBar' complete! (0.15s)` (arm64 executable built cleanly).
- **Static Invariant Audit:**
  - `AgentServiceProtocols.swift` unmodified (`git diff` empty).
  - Zero occurrences of `kIOHIDOptionsTypeSeizeDevice`, `kHIDUsage_GD_Keyboard`, `SMLoginItemSetEnabled`, `activateIgnoringOtherApps`, `UNUserNotificationCenter`, `MainActor.assumeIsolated`, `print(`, `TODO`, `FIXME`, or `NoOpControllerInputService`.
  - All 7 Swift files verified LF (`\n`) line endings.

## Task Commits

Each task was committed atomically:

1. **Task 1: Implement Dual-Layer macOS Controller Input Adapters (GCControllerSource, IOHIDPassiveSource, DualGamepadAdapter)** - `29dd152` (feat)
2. **Task 2: Implement macOS Lifecycle Services (LoginItem, Permissions, DiagnosticFeedback) & Full AgentCoordinator Wiring** - `b34f475` (feat)

## Files Created/Modified

- `Packages/MacGameBar/Sources/MacGameBarMacOS/Input/GCControllerSource.swift` — Background `GCController` monitor with serial `handlerQueue`, `buttonHome` gesture opt-out, 5 chord button handlers, stable IDs, battery/transport snapshots, and wake rescan.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Input/IOHIDPassiveSource.swift` — Passive GCD-scheduled `IOHIDManager` capturing Xbox Consumer `0x0C`/`0x0223` AC Home with cancel-handler-safe context release, HID transport registry, and Microsoft `0x045E` `.debug` telemetry.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Input/DualGamepadAdapter.swift` — `ControllerInputServing` adapter uniting `GCControllerSource`, `IOHIDPassiveSource`, transport hint correlation, and silent `NSWorkspace.didWakeNotification` reconnect.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/LoginItemService.swift` — `LoginItemManaging` adapter wrapping `SMAppService.mainApp` live status, register/unregister, and Login Items Settings deep-link.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/PermissionsService.swift` — `PermissionsChecking` adapter wrapping `IOHIDCheckAccess`/`IOHIDRequestAccess` plus Input Monitoring and Game Controllers System Settings deep-links.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/DiagnosticFeedbackService.swift` — `@MainActor` AppKit feedback service playing subtle `Tink`/`Pop` `NSSound` cues and displaying a 1.5s non-activating floating HUD test banner.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift` — Full `@MainActor @Observable` coordinator wiring `DualGamepadAdapter` into `TriggerEngine` with an on-demand deadline `Task`, Pitfall 5 HID attribution, `UserDefaults` persistence, diagnostic feedback, and live TCC refresh.

## Decisions Made

- Kept `DiagnosticFeedbackService` pure AppKit (`NSPanel` + `NSVisualEffectView`) instead of importing SwiftUI into `MacGameBarMacOS`, preserving clean separation between OS adapters and UI views.
- Used an internal `@unchecked Sendable HIDCancelContext` inside `IOHIDPassiveSource` so Swift 6.1.2 strict concurrency validates `IOHIDManagerSetCancelHandler` cleanly without unsafe suppression.
- Guarded `AgentCoordinator.scheduleDeadlineTask(for:)` with a remaining-time check loop so minor OS `Task.sleep` early wakeups cannot prevent `TriggerEngine.tick(at:)` from reaching the exact threshold.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Fixed `NSSound.Name` string interpolation in `DiagnosticFeedbackService.swift`**
- **Found during:** Task 2 (live Swift 6.1.2 compilation on `ssh macmini`)
- **Issue:** On `MacOSX15.5.sdk`, `NSSound.Name` is a `typealias` for `String` rather than a `RawRepresentable` struct, causing `soundName.rawValue` to fail compilation.
- **Fix:** Interpolated `soundName` directly in the `.debug` `Logger` message.
- **Files modified:** `Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/DiagnosticFeedbackService.swift`
- **Verification:** Re-ran `swift build --target MacGameBarMacOS`, `swift test`, and `swift build --product MacGameBar` on `ssh macmini` — compiled with zero errors and zero warnings.
- **Committed in:** `b34f475` (Task 2 commit)

---

**Total deviations:** 1 auto-fixed (1 Rule 1 SDK typealias compile fix)
**Impact on plan:** Trivial 1-line fix; zero architectural or behavioral scope change.

## Known Stubs

None.

## Issues Encountered

None beyond the 1-line `NSSound.Name` typealias fix documented above.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- Wave 3 (`01-04`) is complete and verified live on Apple M2 Swift 6.1.2 CLT (`MacOSX15.5.sdk`).
- `AgentCoordinator` now exposes live connected controllers (with `isActive`, transport badges, and battery), live TCC Input Monitoring & Login Item statuses, persisted curated fallback chord presets, diagnostic sound/banner toggles, and the 50-entry rolling trigger log — ready for Plan `01-05` rich `MenuBarExtra(.window)` popover, Settings view, and on-device hardware UAT.

---
*Phase: 01-native-agent-foundation-dual-layer-controller-engine*
*Completed: 2026-12-03*

## Self-Check: PASSED

- Verified all 7 `MacGameBarMacOS` source files plus `01-04-SUMMARY.md` exist on disk.
- Verified task commits `29dd152` and `b34f475` exist in git history (`HEAD`).
- Verified live `ssh macmini` `swift build --target MacGameBarMacOS`, `swift test` (35/35 passed across 8 suites), and `swift build --product MacGameBar` (exit 0, zero warnings).
