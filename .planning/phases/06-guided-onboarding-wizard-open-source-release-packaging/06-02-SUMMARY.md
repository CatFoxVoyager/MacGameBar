---
phase: 06-guided-onboarding-wizard-open-source-release-packaging
plan: "02"
status: complete
subsystem: onboarding-ui-and-services
tags: [swift6, appkit, swiftui, applicationservices, accessibility, sparkle, onboarding, polling]

requires:
  - phase: 06-guided-onboarding-wizard-open-source-release-packaging
    provides: Pure-Swift OnboardingModels, InstallLocationPolicy, OnboardingReadinessPolicy, OnboardingStateMachine, extended AgentSettings, PermissionsChecking, and UpdateChecking contracts from 06-01
provides:
  - PermissionsService Accessibility trust check, Swift 6 concurrency-safe AXIsProcessTrustedWithOptions prompt, Accessibility System Settings primary+fallback deep-links, and /Applications launcher
  - Conditional #if canImport(Sparkle) UpdateService wrapping SPUStandardUpdaterController for XcodeGen Release builds with static HTTPS GitHub Releases fallback for SwiftPM CLT builds
  - Dedicated 680x560 centered OnboardingWindowController activated strictly via modern NSApp.activate() returning silently to menu-bar .accessory mode on close
  - AgentCoordinator visible-only 1.5s permission/login-item polling Task, MACGAMEBAR_SKIP_ONBOARDING first-run auto-launch guard, UserDefaults onboarding persistence, and onboarding/update actions
  - 4-step English OnboardingWizardView (Install Location, live-polled Permissions with privacy note, macOS & Steam Guide Button Conflicts checklist, Launch at Login & Ready)
  - AppShell onboarding content registration before coordinator.start(), MenuBarPopoverView Setup Wizard entry point with attention dot, and SettingsView Accessibility, Re-run Setup Wizard, and Check for Updates controls
affects: [06-03]

actuals:
  tokens: 15466
  tasks: 2
  commits: 2
plan_head_before: "b17f9be71236cdb6729eece6ed3f880b472d2ec6"
plan_head_after: "ba1c17bba7f56da31acb46fbaee2375dc568bf40"

tech-stack:
  added: []
  patterns:
    - "Swift 6 concurrency-safe Accessibility prompt via [(\"AXTrustedCheckOptionPrompt\" as CFString): true] as CFDictionary avoiding non-Sendable C global kAXTrustedCheckOptionPrompt warnings"
    - "Conditional #if canImport(Sparkle) adapter keeping SwiftPM CLT zero-dependency while activating Sparkle SPUStandardUpdaterController when linked via XcodeGen"
    - "Strict visible-only 1.5s permission polling Task tied to OnboardingWindowController NSWindowDelegate close callback and AgentCoordinator.stop()"

key-files:
  created:
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/UpdateService.swift
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Windowing/OnboardingWindowController.swift
    - Packages/MacGameBar/Sources/MacGameBarUI/Onboarding/OnboardingWizardView.swift
  modified:
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/PermissionsService.swift
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift
    - Packages/MacGameBar/Sources/MacGameBarUI/MacGameBarAppShell.swift
    - Packages/MacGameBar/Sources/MacGameBarUI/MenuBarPopoverView.swift
    - Packages/MacGameBar/Sources/MacGameBarUI/SettingsView.swift

key-decisions:
  - "Passed [(\"AXTrustedCheckOptionPrompt\" as CFString): true] as CFDictionary to AXIsProcessTrustedWithOptions so Swift 6.1.2 compiles with zero non-Sendable C global warnings and zero force-unwraps while preserving the native macOS Accessibility TCC prompt"
  - "Tracked OnboardingWindowController presentation state with an idempotent isPresented flag so both user window close (windowWillClose) and programmatic close() cancel AgentCoordinator's 1.5s polling Task exactly once and keep NSApp in silent .accessory mode"
  - "Scoped UpdateService's Sparkle import and SPUStandardUpdaterController strictly behind #if canImport(Sparkle), defaulting SwiftPM CLT builds to opening static https://github.com/macgamebar/macgamebar/releases via NSWorkspace"

patterns-established:
  - "OnboardingWindowController activates strictly via modern NSApp.activate() and reuses a single 680x560 non-resizable NSWindow across first-run and Settings/MenuBar re-runs"
  - "MacGameBarAppDelegate registers OnboardingWizardView via coordinator.configureOnboardingContent prior to coordinator.start() so first-run auto-launch is deterministic and opt-outable via MACGAMEBAR_SKIP_ONBOARDING=1"

requirements-completed: [ONBD-01]

duration: 5min
completed: 2026-12-03
---

# Phase 6 Plan 02: Guided Onboarding Wizard & Update Services Summary

**Live macOS Accessibility & `/Applications` permission helpers, conditional `#if canImport(Sparkle)` UpdateService, 680x560 `OnboardingWindowController`, visible-only 1.5s polling + first-run auto-launch in `AgentCoordinator`, and 4-step `OnboardingWizardView` wired across AppShell, MenuBar, and Settings — verified live on Apple Silicon Mac mini (103/103 tests across 21 suites, 0 warnings)**

## Performance

- **Duration:** 5 min
- **Started:** 2026-12-03T13:12:18Z
- **Completed:** 2026-12-03T13:17:08Z
- **Tasks:** 2
- **Files modified:** 8

## Accomplishments

- Extended `PermissionsService` with `ApplicationServices` Accessibility trust checking (`AXIsProcessTrusted()`), Swift 6 strict-concurrency-safe Accessibility prompting (`AXIsProcessTrustedWithOptions` using `"AXTrustedCheckOptionPrompt" as CFString`), primary + fallback Accessibility System Settings deep-links, and `/Applications` folder opening.
- Added `UpdateService` conforming to `UpdateChecking` with `#if canImport(Sparkle)` wrapping `SPUStandardUpdaterController` (`.sparkle`) for XcodeGen Release builds and a static HTTPS GitHub Releases `NSWorkspace` fallback (`.gitHubReleasesFallback`) for zero-dependency SwiftPM CLT builds.
- Added `OnboardingWindowController` hosting `OnboardingWizardView` in a centered 680x560 `NSWindow`, activated strictly via modern `NSApp.activate()`, with idempotent `NSWindowDelegate.windowWillClose(_:)` cleanup returning silently to `.accessory` mode.
- Extended `AgentCoordinator` with persisted onboarding completion and conflict acknowledgments in `UserDefaults`, `InstallLocationStatus` evaluation, live `accessibilityStatus` polling inside a cancellable 1.5-second `Task` running strictly while the onboarding window is visible, `MACGAMEBAR_SKIP_ONBOARDING=1` first-run auto-launch opt-out, and public onboarding/update actions.
- Built the 4-step English `OnboardingWizardView` (Install Location, live-polled Permissions with Privacy First note, interactive macOS Game Controllers & Steam Guide Button Conflicts checklist, and Launch at Login & Ready with live Xbox controller detection) with zero `@FocusState`, zero macOS 26-only APIs, and zero `print()`.
- Wired `coordinator.configureOnboardingContent` before `coordinator.start()` in `MacGameBarAppShell`, added a `Setup Wizard…` entry point with attention dot in `MenuBarPopoverView`, and added Accessibility controls, `Re-run Setup Wizard…`, and `Check for Updates…` with channel indicator in `SettingsView`.
- Verified live on `macmini` (`Apple M2`, `macOS 27.2.1`, `Apple Swift 6.1.2`, `MacOSX15.5.sdk`): `swift test --package-path Packages/MacGameBar` passed **103/103 tests across 21 suites** (`0.010s`) and `swift build --package-path Packages/MacGameBar --product MacGameBar` succeeded with **0 warnings and 0 errors**.

## Task Commits

Each task was committed atomically:

1. **Task 1: Extend PermissionsService & Add UpdateService, OnboardingWindowController, and AgentCoordinator Wiring in MacGameBarMacOS** - `2067a29` (`feat`)
2. **Task 2: Build 4-Step OnboardingWizardView and Wire MacGameBarAppShell, MenuBarPopoverView, and SettingsView** - `ba1c17b` (`feat`)

## Files Created/Modified

- `Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/PermissionsService.swift` — Added `accessibilityStatus()`, Swift 6 safe `requestAccessibilityAccess()`, `openAccessibilitySettings()`, and `openApplicationsFolder()`.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/UpdateService.swift` — Added conditional `#if canImport(Sparkle)` `UpdateService` with static HTTPS GitHub Releases fallback.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Windowing/OnboardingWindowController.swift` — Added centered 680x560 `NSWindow` controller using `NSApp.activate()` and idempotent `NSWindowDelegate` close handling.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift` — Wired visible-only 1.5s onboarding polling `Task`, first-run auto-launch with `MACGAMEBAR_SKIP_ONBOARDING=1` guard, `UserDefaults` persistence, and onboarding/update actions.
- `Packages/MacGameBar/Sources/MacGameBarUI/Onboarding/OnboardingWizardView.swift` — Added 4-step native SwiftUI onboarding wizard with sidebar stepper, live-polled permissions, conflict checklist, and Launch at Login / controller readiness.
- `Packages/MacGameBar/Sources/MacGameBarUI/MacGameBarAppShell.swift` — Registered `OnboardingWizardView` via `coordinator.configureOnboardingContent` prior to `coordinator.start()`.
- `Packages/MacGameBar/Sources/MacGameBarUI/MenuBarPopoverView.swift` — Added `Setup Wizard…` action button with attention badge indicator.
- `Packages/MacGameBar/Sources/MacGameBarUI/SettingsView.swift` — Added Accessibility status/actions and `Setup & Updates` section with `Re-run Setup Wizard…`, `Check for Updates…`, and update channel caption.

## Decisions Made

- Used `[("AXTrustedCheckOptionPrompt" as CFString): true] as CFDictionary` for `AXIsProcessTrustedWithOptions(_:)` to maintain zero Swift 6.1.2 concurrency warnings and zero force-unwraps while triggering the standard macOS Accessibility TCC prompt.
- Kept `OnboardingWindowController` reusable across first-run and re-runs with `isReleasedWhenClosed = false` and an idempotent `isPresented` guard so closing via red traffic light, `Cmd+W`, `Finish Setup`, or `coordinator.stop()` always cancels the 1.5s polling `Task` cleanly.
- Marked `ONBD-01` complete now that both Core onboarding policies (`06-01`) and live macOS/SwiftUI wizard wiring (`06-02`) are verified; `ONBD-02` remains pending until Plan `06-03` ships Sparkle plist/XcodeGen config, `release-dmg.sh`, CI/release workflows, Homebrew Cask, and root `README.md`.

## Deviations from Plan

None - plan executed exactly as written.

## Issues Encountered

None.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness

- `ONBD-01` (Guided First-Run Onboarding Wizard) and `UpdateService` Sparkle/fallback integration are complete and verified on Apple Silicon (`103/103` tests across 21 suites, 0 warnings).
- Ready for Plan `06-03`: Sparkle `Info.plist` & `project.yml` 2.10.1 config, `scripts/release-dmg.sh`, GitHub Actions release & CI workflows, Homebrew Cask formula, root `README.md`, and live `macmini` DMG/appcast packaging verification.

## Self-Check: PASSED
