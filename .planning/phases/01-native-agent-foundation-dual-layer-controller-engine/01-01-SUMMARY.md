---
phase: 01-native-agent-foundation-dual-layer-controller-engine
plan: "01"
subsystem: agent-foundation
tags: [swift-6, swiftpm, macos-15, menubarextra, swift-testing, sendable, protocols]

# Dependency graph
requires: []
provides:
  - "Swift 6.0 / macOS 15+ multi-target SwiftPM package at Packages/MacGameBar (MacGameBarCore, MacGameBarMacOS, MacGameBarUI, MacGameBarApp, MacGameBarCoreTests) with zero third-party runtime dependencies"
  - "Foundation-only Sendable domain contracts: ControllerID, ControllerTransport, ControllerBatteryState, ControllerSnapshot, ChordButton, FallbackChordPreset (5 curated presets + safe .viewMenu fallback), InputSource, TriggerKind, TriggerEvent, RawInputSignal"
  - "Pure-Swift diagnostics and login coordination: MenuBarIconState, bounded 50-entry TriggerLogBuffer, AgentSettings, ApplicationInstallLocation, LoginItemStateController"
  - "Immutable cross-plan OS service protocols: ControllerInputServing, PermissionsChecking (+ InputMonitoringStatus), LoginItemManaging (+ LoginItemStatus)"
  - "Eager .accessory MenuBarExtra(.window) agent shell (MacGameBarAppDelegate, MacGameBarRootScene, MacGameBarApp) wired to @MainActor @Observable AgentCoordinator"
  - "12 passing Swift Testing unit tests across AgentStateTests, DiagnosticLogTests, and LoginItemCoordinatorTests verified live on Apple M2 macOS 27.2.1 Swift 6.1.2 CLT"
affects: [01-02, 01-03, 01-04, 01-05, phase-2-overlay, phase-4-xbox-streaming]

# Actuals (#2632, #3968)
actuals:
  tokens: 9545
  tasks: 2
  commits: 2
plan_head_before: f1a049e8c826671272cba84e889eda42da34e22f
plan_head_after: 58e128f740f2e3e835c9656cb48a0ae71158e5ac

# Tech tracking
tech-stack:
  added: [Swift 6.0 SwiftPM manifest, Swift Testing 124.4, Observation (@Observable), OSLog (os.Logger), SwiftUI MenuBarExtra(.window)]
  patterns:
    - "Strict 3-layer separation: Foundation-only MacGameBarCore, OS-adapter MacGameBarMacOS, SwiftUI MacGameBarUI, thin @main MacGameBarApp"
    - "Eager background engine startup inside MacGameBarAppDelegate.applicationDidFinishLaunching enforcing NSApp.setActivationPolicy(.accessory)"
    - "Optional dependency-injected protocol parameters coalescing to private no-op defaults so public ABI stays clean across plans"
    - "Zero UserDefaults caching of SMAppService/LoginItemManaging status; live status re-read on init, refresh, and failure"

key-files:
  created:
    - Packages/MacGameBar/Package.swift
    - Packages/MacGameBar/Sources/MacGameBarCore/Models/DomainModels.swift
    - Packages/MacGameBar/Sources/MacGameBarCore/Models/AgentDiagnostics.swift
    - Packages/MacGameBar/Sources/MacGameBarCore/Protocols/AgentServiceProtocols.swift
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift
    - Packages/MacGameBar/Sources/MacGameBarUI/MacGameBarAppShell.swift
    - Packages/MacGameBar/Sources/MacGameBarApp/MacGameBarApp.swift
    - Packages/MacGameBar/Tests/MacGameBarCoreTests/AgentStateTests.swift
    - Packages/MacGameBar/Tests/MacGameBarCoreTests/DiagnosticLogTests.swift
    - Packages/MacGameBar/Tests/MacGameBarCoreTests/LoginItemCoordinatorTests.swift
  modified: []

key-decisions:
  - "Used optional protocol parameters defaulting to nil in AgentCoordinator.init(...) coalesced internally to private no-op conformances so Swift 6 visibility rules stay satisfied and Plan 01-04 can swap live OS providers without altering public signatures."
  - "Exposed LoginItemStateController in MacGameBarCore wrapping LoginItemManaging so opt-in OFF defaults, .requiresApproval banner detection, settings deep-link dispatch, and failure live re-read logic are 100% unit-testable without SMAppService."
  - "Executed tar-over-SSH binary sync from Windows PowerShell 5.1 via cmd /c to prevent PowerShell text-pipe corruption and escaped filter quotes for remote zsh."

patterns-established:
  - "MacGameBarCore imports exclusively Foundation — verified mechanically with zero AppKit/SwiftUI/GameController/IOKit/ServiceManagement imports."
  - "All persisted FallbackChordPreset strings decode via FallbackChordPreset(persistedRawValue:) with automatic safe fallback to .viewMenu (T-01-01)."
  - "OSLog Logger(subsystem: \"com.macgamebar.MacGameBar\", category: ...) used exclusively in runtime modules (zero print() calls)."

requirements-completed: [AGENT-01, AGENT-02]

coverage:
  - id: D1
    description: "Swift 6.0 / macOS 15+ SwiftPM package builds arm64 MacGameBar executable with zero external dependencies and Foundation-only MacGameBarCore"
    requirement: AGENT-01
    verification:
      - kind: integration
        ref: "ssh macmini: swift build --package-path Packages/MacGameBar --product MacGameBar"
        status: pass
    human_judgment: false
  - id: D2
    description: "Pure-Swift domain contracts, curated 5-preset FallbackChordPreset with safe fallback, adaptive MenuBarIconState, and bounded 50-entry TriggerLogBuffer"
    requirement: AGENT-01
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/AgentStateTests.swift (4 tests)"
        status: pass
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/DiagnosticLogTests.swift (4 tests)"
        status: pass
    human_judgment: false
  - id: D3
    description: "Opt-in OFF LoginItemStateController with live status refresh, .requiresApproval banner flow, and /Applications install-location detection"
    requirement: AGENT-02
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/LoginItemCoordinatorTests.swift (4 tests)"
        status: pass
    human_judgment: false
  - id: D4
    description: "Eager .accessory MenuBarExtra(.window) shell visual presentation and interactive launch behavior on macOS desktop"
    requirement: AGENT-01
    verification: []
    human_judgment: true
    rationale: "Menu-bar icon rendering, no-Dock LSUIElement presentation, and popover interaction require on-device macOS GUI verification (covered in Plan 01-05 hardware UAT)."

# Metrics
duration: 6min
completed: 2026-12-03
status: complete
---

# Phase 01 Plan 01: Walking Skeleton, Core Contracts & Eager MenuBarExtra Shell Summary

**Swift 6.0 / macOS 15+ multi-target SwiftPM package with Foundation-only domain contracts, immutable OS service protocols, eager `.accessory` `MenuBarExtra(.window)` agent shell, and 12 passing Swift Testing unit tests verified live on Apple M2 Swift 6.1.2 CLT**

## Performance

- **Duration:** 6 min
- **Started:** 2026-12-03T08:27:05Z
- **Completed:** 2026-12-03T08:33:19Z
- **Tasks:** 2
- **Files created:** 10

## Accomplishments

- Scaffolded `Packages/MacGameBar/Package.swift` pinned to `swift-tools-version: 6.0` and `platforms: [.macOS(.v15)]` with zero external runtime dependencies (`T-01-01-SC`) and 5 targets (`MacGameBarCore`, `MacGameBarMacOS`, `MacGameBarUI`, `MacGameBarApp`, `MacGameBarCoreTests`).
- Locked pure-Swift Foundation-only domain models (`DomainModels.swift`), diagnostics & opt-in login coordination (`AgentDiagnostics.swift`), and immutable cross-plan service protocols (`ControllerInputServing`, `PermissionsChecking`, `LoginItemManaging` in `AgentServiceProtocols.swift`).
- Built the eager background runtime shell: `@MainActor @Observable AgentCoordinator` (using `OSLog` subsystem `com.macgamebar.MacGameBar`, validated `UserDefaults` settings with `.viewMenu` fallback, live non-cached login item reads), `MacGameBarAppDelegate` enforcing `NSApp.setActivationPolicy(.accessory)` and starting `coordinator.start()` in `applicationDidFinishLaunching(_:)`, `MacGameBarRootScene` (`MenuBarExtra(.window)` with adaptive SF Symbols and English localizable strings), and thin `@main MacGameBarApp`.
- Verified end-to-end compilation and 12/12 passing Swift Testing tests (`Testing Library Version: 124.4`) on the live Apple M2 Mac mini (`ssh macmini`, Swift 6.1.2 CLT, `MacOSX15.5.sdk`) with zero warnings and zero errors.

## Verification Evidence (Live `ssh macmini`)

- `swift test --package-path Packages/MacGameBar --filter "AgentStateTests|DiagnosticLogTests|LoginItemCoordinatorTests"`
  - **Exit code:** `0`
  - **Observed result:** `Test run with 12 tests passed after 0.001 seconds.`
    - `Agent State & Core Domain Smoke Tests`: 4/4 passed
    - `Diagnostic Log & Settings Persistence Tests`: 4/4 passed
    - `Login Item Coordinator Tests`: 4/4 passed
- `swift build --package-path Packages/MacGameBar --product MacGameBar`
  - **Exit code:** `0`
  - **Observed result:** `Build of product 'MacGameBar' complete! (0.15s)` (arm64 executable built cleanly with zero warnings)
- Static invariant checks:
  - `MacGameBarCore` imports exclusively `Foundation` (zero `AppKit`, `SwiftUI`, `GameController`, `IOKit`, or `ServiceManagement` imports).
  - Zero `print()` calls in `Packages/MacGameBar/Sources`.
  - All `.swift` files verified LF (`\n`) line endings.

## Task Commits

Each task was committed atomically:

1. **Task 1: Build Walking Skeleton — SwiftPM Package, Immutable Core Contracts & Eager MenuBarExtra Shell** - `8ffaddd` (feat)
2. **Task 2: Add Diagnostic Ring Buffer, Settings Persistence Validation & Login Item Coordinator Tests** - `58e128f` (test)

## Files Created/Modified

- `Packages/MacGameBar/Package.swift` — Swift 6.0 / macOS 15+ SwiftPM manifest defining `MacGameBarCore`, `MacGameBarMacOS`, `MacGameBarUI`, `MacGameBarApp`, and `MacGameBarCoreTests` with `dependencies: []`.
- `Packages/MacGameBar/Sources/MacGameBarCore/Models/DomainModels.swift` — Foundation-only `Sendable` controller, transport, battery, 5-preset `FallbackChordPreset` (with safe `.viewMenu` fallback), trigger, and `RawInputSignal` models.
- `Packages/MacGameBar/Sources/MacGameBarCore/Models/AgentDiagnostics.swift` — `MenuBarIconState`, bounded 50-entry newest-first `TriggerLogBuffer`, `AgentSettings`, `ApplicationInstallLocation`, and `LoginItemStateController`.
- `Packages/MacGameBar/Sources/MacGameBarCore/Protocols/AgentServiceProtocols.swift` — Immutable `ControllerInputServing`, `PermissionsChecking` (+ `InputMonitoringStatus`), and `LoginItemManaging` (+ `LoginItemStatus`) contracts.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift` — `@MainActor @Observable` agent coordinator managing controller inventory, live permissions/login statuses, persisted settings, bounded trigger log, and 400ms icon pulse state.
- `Packages/MacGameBar/Sources/MacGameBarUI/MacGameBarAppShell.swift` — `MacGameBarAppDelegate` (`.accessory` + eager `coordinator.start()`) and `MacGameBarRootScene` (`MenuBarExtra(.window)` with adaptive SF Symbols and English localizable status popover).
- `Packages/MacGameBar/Sources/MacGameBarApp/MacGameBarApp.swift` — 10-line `@main` SwiftUI app entry point.
- `Packages/MacGameBar/Tests/MacGameBarCoreTests/AgentStateTests.swift` — 4 Swift Testing smoke tests covering `MenuBarIconState`, `FallbackChordPreset`, `ApplicationInstallLocation`, and `ControllerTransport`/`ControllerSnapshot`.
- `Packages/MacGameBar/Tests/MacGameBarCoreTests/DiagnosticLogTests.swift` — 4 Swift Testing tests covering 50-entry newest-first ring buffer eviction, `clear()`, `AgentSettings.default`, and invalid preset fallback.
- `Packages/MacGameBar/Tests/MacGameBarCoreTests/LoginItemCoordinatorTests.swift` — 4 Swift Testing tests covering opt-in OFF default, `.requiresApproval` banner + settings deep-link, live re-read on error without caching, and `/Applications` detection.

## Decisions Made

- Used optional protocol parameters (`(any Protocol)? = nil`) in `AgentCoordinator.init(...)` coalescing to private no-op providers so Swift 6 access control is satisfied cleanly and Plan `01-04` can wire live OS adapters without breaking the public initializer signature.
- Implemented `LoginItemStateController` inside `MacGameBarCore` with unconditional live `manager.currentStatus()` reads after `init`, `refresh()`, and `setEnabled(_:)` (including catch paths) to satisfy threat mitigation `T-01-02`.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Fixed Swift 6 visibility error on private default-argument providers in `AgentCoordinator.init`**
- **Found during:** Task 1 (live Swift 6.1.2 compilation on `ssh macmini`)
- **Issue:** Swift 6 prohibits referencing `private` types (`NoOpControllerInputService`, `NoOpPermissionsChecker`, `NoOpLoginItemManager`) directly in default parameter expressions of a `public init`.
- **Fix:** Changed `AgentCoordinator.init` parameters to optional protocol existentials defaulting to `nil` (`(any ControllerInputServing)? = nil`, etc.) and resolved to the private no-op providers inside the initializer body.
- **Files modified:** `Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift`
- **Verification:** Re-ran full `swift test` and `swift build --product MacGameBar` on `ssh macmini` — compiled with zero errors and zero warnings.
- **Committed in:** `8ffaddd` (Task 1 commit)

---

**Total deviations:** 1 auto-fixed (1 Rule 1 compiler visibility fix)
**Impact on plan:** Necessary for clean Swift 6.1.2 public API visibility; preserves exact protocol contracts and simplifies Plan `01-04` live-provider swapping.

## Intentional Walking-Skeleton Placeholders

- `Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift` (lines 12–53): Private `NoOpControllerInputService`, `NoOpPermissionsChecker`, and `NoOpLoginItemManager` serve as intentional Walking Skeleton default providers explicitly planned for replacement by live `DualGamepadAdapter`, `PermissionsService`, and `LoginItemService` in Plan `01-04`.

## Issues Encountered

- Windows PowerShell 5.1 text-encodes native-command pipes (`tar | ssh`), which corrupts binary `tar` streams, and strips embedded double quotes in arguments passed to `ssh.exe`. Resolved by wrapping the `tar | ssh` pipeline in `cmd /c` and escaping filter quotes (`\"...\"`) for remote zsh.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- Wave 1 Walking Skeleton (`01-01`) is complete and verified on live Apple M2 Swift 6.1.2 CLT.
- Immutable service protocols (`ControllerInputServing`, `PermissionsChecking`, `LoginItemManaging`) and domain models (`DomainModels.swift`, `AgentDiagnostics.swift`) are locked and ready for parallel Wave 2 plans:
  - **Plan `01-02`:** Bundle metadata (`Info.plist`, `MacGameBar.entitlements`), `project.yml`, `LICENSE`, `.gitignore`, persistent `MacGameBarDev` signing scripts, and GitHub Actions CI.
  - **Plan `01-03`:** Pure-Swift `MonotonicClock`, `GuideDeduplicator`, and `TriggerEngine` with deterministic Swift Testing suites.

---
*Phase: 01-native-agent-foundation-dual-layer-controller-engine*
*Completed: 2026-12-03*

## Self-Check: PASSED

- Verified all 10 source/test files plus `01-01-SUMMARY.md` exist on disk.
- Verified task commits `8ffaddd` and `58e128f` exist in git history (`HEAD`).
- Verified live `ssh macmini` `swift test` (12/12 passed) and `swift build --product MacGameBar` (exit 0, zero warnings).
