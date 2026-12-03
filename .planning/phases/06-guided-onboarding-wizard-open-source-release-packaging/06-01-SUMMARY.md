---
phase: 06-guided-onboarding-wizard-open-source-release-packaging
plan: "01"
status: complete
subsystem: onboarding-core
tags: [swift6, foundation, onboarding, install-location, permissions, state-machine, swift-testing]

requires:
  - phase: 05-unified-couch-hub-session-lifecycle-control
    provides: Foundation-only MacGameBarCore module conventions, AgentDiagnostics/AgentSettings, AgentServiceProtocols, and 20-suite / 97-test baseline
provides:
  - Pure-Swift OnboardingModels (OnboardingStep, InstallLocationCategory, InstallLocationStatus, AccessibilityStatus, UpdateCheckCapability, OnboardingReadinessSummary, OnboardingSnapshot)
  - Deterministic InstallLocationPolicy normalizing paths, validating /Applications and ~/Applications boundaries, rejecting prefix spoofing and parent traversal, and categorizing DMG/Downloads/build paths with actionable move guidance
  - OnboardingReadinessPolicy distinguishing required Input Monitoring from optional Accessibility and Launch at Login while never trapping wizard completion
  - Deterministic OnboardingStateMachine handling bounded 4-step transitions, conflict acknowledgments, completion, and non-destructive rerun resets
  - Backward-compatible AgentSettings onboarding persistence fields plus extended PermissionsChecking (with safe default implementations) and UpdateChecking protocol
  - OnboardingStateMachineTests Swift Testing suite (6 tests; 103/103 total tests passing across 21 suites on Apple Silicon)
affects: [06-02, 06-03]

actuals:
  tokens: 9079
  tasks: 2
  commits: 2
plan_head_before: "a7f8adc99678478753c35276ef03f28a104d5825"
plan_head_after: "d3b6cea4587a4f07b9d136e4742351076d68144f"

tech-stack:
  added: []
  patterns:
    - "Foundation-only Sendable Onboarding models, policies, and deterministic state machine inside MacGameBarCore"
    - "Single-source-of-truth InstallLocationPolicy backing ApplicationInstallLocation with strict prefix boundary enforcement"
    - "Non-breaking PermissionsChecking default protocol extension methods enabling Wave 1 build safety ahead of Wave 2 AppKit/ApplicationServices wiring"

key-files:
  created:
    - Packages/MacGameBar/Sources/MacGameBarCore/Onboarding/OnboardingModels.swift
    - Packages/MacGameBar/Sources/MacGameBarCore/Onboarding/OnboardingStateMachine.swift
    - Packages/MacGameBar/Tests/MacGameBarCoreTests/OnboardingStateMachineTests.swift
  modified:
    - Packages/MacGameBar/Sources/MacGameBarCore/Models/AgentDiagnostics.swift
    - Packages/MacGameBar/Sources/MacGameBarCore/Protocols/AgentServiceProtocols.swift

key-decisions:
  - "Delegated ApplicationInstallLocation.isInstalledInApplications(bundlePath:homeDirectory:) directly to InstallLocationPolicy.evaluate(bundlePath:homeDirectory:).isInstalledInApplications so both APIs enforce identical standardized prefix and traversal checks"
  - "Classified outside-Applications paths in priority order (disk image /Volumes/ -> development build .build/dist/DerivedData -> Downloads -> other) without touching the filesystem"
  - "Added safe fallback defaults in public extension PermissionsChecking alongside new UpdateChecking protocol so Wave 1 compiles cleanly across MacGameBarMacOS and MacGameBarUI before Wave 2 implements real ApplicationServices and Sparkle adapters"

patterns-established:
  - "OnboardingSnapshot.readiness delegates directly to OnboardingReadinessPolicy.evaluate(_:) so both Core state machine and Wave 2/3 SwiftUI views read a single source of truth"
  - "UpdateChecking protocol abstracts Sparkle vs GitHub Releases fallback cleanly behind Foundation-only UpdateCheckCapability"

requirements-completed: []

duration: 5min
completed: 2026-12-03
---

# Phase 6 Plan 01: Pure-Swift Onboarding Core & State Machine Summary

**Foundation-only OnboardingModels, InstallLocationPolicy, OnboardingReadinessPolicy, deterministic OnboardingStateMachine, backward-compatible AgentSettings/PermissionsChecking/UpdateChecking contracts, and 21 green Swift Testing suites (103/103 tests) verified live on Apple Silicon Mac mini**

## Performance

- **Duration:** 5 min
- **Started:** 2026-12-03T13:05:47Z
- **Completed:** 2026-12-03T13:10:40Z
- **Tasks:** 2
- **Files modified:** 5

## Accomplishments

- Added pure-Swift, Foundation-only `OnboardingModels.swift` defining `OnboardingStep` (`.installLocation`, `.permissions`, `.conflicts`, `.launchAtLogin`), `InstallLocationCategory`, `InstallLocationStatus`, `AccessibilityStatus`, `UpdateCheckCapability`, `OnboardingReadinessSummary`, and `OnboardingSnapshot`.
- Added `OnboardingStateMachine.swift` with strict `InstallLocationPolicy` (URL standardization, trailing-slash trimming, `/Applications/` & `~/Applications/` exact prefix boundaries, traversal/spoofing rejection, DMG/Downloads/dev-build classification, zero filesystem mutations), `OnboardingReadinessPolicy` (required Input Monitoring vs. optional Accessibility/Launch at Login, `.requiresApproval` surfacing, non-trapped `canComplete == true`), and deterministic `OnboardingStateMachine`.
- Extended `AgentSettings` with `hasCompletedOnboarding`, `macOSConflictAcknowledged`, and `steamConflictAcknowledged` (all defaulting to `false` for 100% Phase 1–5 initializer compatibility) and delegated `ApplicationInstallLocation.isInstalledInApplications` to `InstallLocationPolicy`.
- Extended `PermissionsChecking` with `accessibilityStatus()`, `requestAccessibilityAccess()`, `openAccessibilitySettings()`, and `openApplicationsFolder()` backed by safe default extension implementations, and introduced `UpdateChecking`.
- Added `OnboardingStateMachineTests.swift` (6 comprehensive Swift Testing `@Test` cases) and verified **103/103 tests across 21 suites** plus `swift build --product MacGameBar` passing with **0 warnings and 0 errors** live on `macmini` (`Apple M2`, `macOS 27.2.1`, `Apple Swift 6.1.2`, `MacOSX15.5.sdk`).

## Task Commits

Each task was committed atomically:

1. **Task 1: Implement OnboardingModels, OnboardingStateMachine, Extended AgentSettings & Protocols in MacGameBarCore** - `80daedc` (`feat`)
2. **Task 2: Add OnboardingStateMachineTests Swift Testing Suite and Verify All 21 Suites on ssh macmini** - `d3b6cea` (`test`)

## Files Created/Modified

- `Packages/MacGameBar/Sources/MacGameBarCore/Onboarding/OnboardingModels.swift` — Pure-Swift onboarding step, install location, accessibility, update capability, readiness summary, and snapshot models.
- `Packages/MacGameBar/Sources/MacGameBarCore/Onboarding/OnboardingStateMachine.swift` — `InstallLocationPolicy`, `OnboardingReadinessPolicy`, and deterministic `OnboardingStateMachine`.
- `Packages/MacGameBar/Sources/MacGameBarCore/Models/AgentDiagnostics.swift` — Added `hasCompletedOnboarding`, `macOSConflictAcknowledged`, and `steamConflictAcknowledged` defaults to `AgentSettings`; delegated `ApplicationInstallLocation` to `InstallLocationPolicy`.
- `Packages/MacGameBar/Sources/MacGameBarCore/Protocols/AgentServiceProtocols.swift` — Extended `PermissionsChecking` with Accessibility and `/Applications` helpers (with safe defaults) and added `UpdateChecking`.
- `Packages/MacGameBar/Tests/MacGameBarCoreTests/OnboardingStateMachineTests.swift` — 6 Swift Testing `@Test` cases covering install-location edge paths, traversal/spoofing rejection, readiness policy, state machine lifecycle, backward-compatible `AgentSettings`, and protocol defaults.

## Decisions Made

- Kept `requirements-completed` empty in Plan 06-01 frontmatter because `ONBD-01` and `ONBD-02` are completed across Plans 06-02 (live macOS adapters + SwiftUI OnboardingWizardView) and 06-03 (release packaging, Sparkle, notarized DMG, Homebrew Cask, README).
- Classified outside-Applications paths in deterministic priority order (`.diskImageVolume` -> `.developmentBuild` -> `.downloadsFolder` -> `.otherLocation`) with zero disk I/O or bundle mutation (`T-06-01`).

## Deviations from Plan

None - plan executed exactly as written. (During Task 2 test authoring, `.webKit` was corrected to the existing enum case `.wkWebView` on the initial compile pass prior to commit.)

## Issues Encountered

None.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- Pure-Swift `MacGameBarCore` onboarding contracts, policies, state machine, and protocols are complete and green across all 21 suites (103/103 tests) on Apple Silicon.
- Ready for Plan `06-02`: `PermissionsService` Accessibility & `/Applications` implementation, conditional Sparkle `UpdateService`, `OnboardingWindowController`, `AgentCoordinator` visible-only 1.5s polling & first-run auto-launch, and 4-step `OnboardingWizardView`.

## Self-Check: PASSED
