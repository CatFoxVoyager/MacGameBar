---
phase: "01-native-agent-foundation-dual-layer-controller-engine"
plan: "05"
subsystem: "ui-and-verification"
tags: ["swiftui", "menubarextra", "settings", "diagnostics", "macos", "codesign"]
requires: ["01-01", "01-02", "01-04"]
provides:
  - "Rich English MenuBarExtra(.window) popover (MenuBarPopoverView) with live controllers, TCC status, Launch at Login, Last Trigger log, and diagnostic toggles"
  - "SettingsView with curated 5-preset fallback chord picker and System Settings deep-links"
  - "Verified arm64 signed dist/MacGameBar.app bundle on live Apple M2 Mac mini"
affects: ["02-overlay", "05-hub", "06-onboarding"]
tech-stack:
  added: []
  patterns: ["MenuBarExtra(.window)", "@Observable @MainActor SwiftUI bindings", "LocalizedStringKey English v1"]
key-files:
  created:
    - "Packages/MacGameBar/Sources/MacGameBarUI/MenuBarPopoverView.swift"
    - "Packages/MacGameBar/Sources/MacGameBarUI/SettingsView.swift"
    - "Packages/MacGameBar/Sources/MacGameBarUI/Components/ControllerStatusRow.swift"
    - "Packages/MacGameBar/Sources/MacGameBarUI/Components/TriggerLogListView.swift"
  modified:
    - "Packages/MacGameBar/Sources/MacGameBarUI/MacGameBarAppShell.swift"
key-decisions:
  - "Deferred physical Mac mini hardware UAT (BLE 5.x/USB-C Guide, 250ms chord contention, sleep/wake, Login Items reboot) to 01-UAT.md per maintainer's autonomous execution directive so automated Phases 2-6 proceed without blocking."
requirements-completed: ["AGENT-01", "AGENT-02", "AGENT-03", "INPUT-01", "INPUT-02"]
duration: "6min"
completed: "2026-12-03"
---

# Phase 1 Plan 05: Rich MenuBarExtra Popover, Settings View & Signed Bundle Summary

**Rich English SwiftUI `MenuBarExtra(.window)` diagnostic popover, curated 5-preset Settings scene, and full signed `arm64` `dist/MacGameBar.app` verified live on Apple M2 (`macOS 27.2.1`, Swift 6.1.2 CLT)**

## Performance

- **Duration:** 6 min (Task 1 automated build/verify)
- **Completed:** 2026-12-03
- **Tasks:** 1/1 automated complete + 1 physical hardware checkpoint deferred to `01-UAT.md`
- **Files modified:** 5

## Accomplishments

- Built `ControllerStatusRow.swift` displaying controller name, `BLE`/`BT`/`USB` transport badge, SF Symbol battery percentage/charging indicator, and `Active` controller pill (`D-01`, `D-07`).
- Built `TriggerLogListView.swift` displaying the bounded rolling Last Trigger diagnostic log (trigger kind, `IOHIDManager`/`GCController` source, timestamp, hold duration in ms, Clear button) (`D-02`).
- Built `MenuBarPopoverView.swift` wiring live controller list, Input Monitoring TCC status with explicit Request/Open System Settings actions, opt-in Launch at Login toggle with amber `.requiresApproval` & non-`/Applications` banners (`D-03`), Diagnostic Sound / Test Banner toggles, Settings, and Quit.
- Built `SettingsView.swift` exposing the curated 5-preset Fallback Chord picker (`D-05`), diagnostic toggles, Input Monitoring + Game Controller Shortcuts deep-links, and Launch at Login.
- Updated `MacGameBarAppShell.swift` with the adaptive SF Symbol menu-bar icon (`gamecontroller` / `gamecontroller.fill` / trigger accent pulse) and dedicated `Settings` scene.
- Verified full bundle build and signature live on `ssh macmini`: `plutil -lint` OK, `swift test` **35/35 tests passed** (`0.001s`, 0 warnings), `swift build --product MacGameBar` OK, `./scripts/dev-run.sh --build-only --adhoc` + `codesign --verify --verbose=2 dist/MacGameBar.app` valid (`flags=0x10002(adhoc,runtime)`, `LSUIElement=1`, `CFBundleIdentifier=com.macgamebar.MacGameBar`).

## Task Commits

1. **Task 1: Build Rich MenuBarExtra Popover, Settings View & Adaptive Icon and Verify Full Signed Bundle** — `859302d` (`feat(01-05): build rich MenuBarExtra popover, Settings view, and adaptive icon`)
2. **Task 2: On-Device Hardware Verification Checkpoint** — Deferred to `01-UAT.md` per maintainer's `/gsd-autonomous` directive (never fabricated; ready for interactive Mac mini couch testing).

## Deviations from Plan

- **Task 2 Hardware UAT Deferred (per user directive):** User explicitly invoked 100% autonomous `/gsd-autonomous` across all remaining phases; physical Xbox controller BLE 5.x/USB-C, sleep/wake, and reboot UAT items are preserved verbatim as `[pending]` in `01-UAT.md` rather than blocking autonomous development of Phases 2–6.

## Self-Check: PASSED

- All 5 UI files exist and compile cleanly with zero warnings under Swift 6.1.2 CLT (`MacOSX15.5.sdk`).
- Live `ssh macmini` verification passed (`35/35` unit tests, signed Hardened Runtime `arm64` `.app` bundle).
- Commit `859302d` verified on branch.
