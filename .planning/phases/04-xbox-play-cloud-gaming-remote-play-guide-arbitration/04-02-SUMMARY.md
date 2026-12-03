---
phase: 04-xbox-play-cloud-gaming-remote-play-guide-arbitration
plan: "02"
subsystem: xbox-macos-runtime
tags: [swift6, appkit, webkit, network, xbox, chromium-app-mode, wkwebview, greenlight, remote-play, guide-arbitration]

requires:
  - phase: 04-xbox-play-cloud-gaming-remote-play-guide-arbitration
    provides: Pure-Swift XboxPlayModels, XboxBackendSelectionPolicy, GuideArbitrationPolicy, extended AgentSettings, and AppStateMachine Guide arbitration (04-01)
provides:
  - NSLocalNetworkUsageDescription in App/Info.plist and Network + WebKit linked frameworks in Packages/MacGameBar/Package.swift
  - ChromiumBrowserDetector (/Applications and ~/Applications Edge/Chrome/Brave/Chromium + Greenlight detection) and ChromiumAppModeSessionRunner with isolated 0o700 XboxProfile and tracked Process/PID lifecycle
  - Hardened borderless key-capable WKWebViewSessionRunner with persistent WKWebsiteDataStore.default(), autoplay audio/video, desktop Safari UA, OAuth popup configuration reuse, forced makeFirstResponder(webView), and strict XboxAllowedDomainPolicy HTTPS enforcement
  - Optional GreenlightSidecarRunner via NSWorkspace with PID tracking and termination observation
  - Apple TN3179-compliant RemotePlayDiagnosticsService with bounded 2.5s NWBrowser LAN probe and System Settings Local Network deep-link
  - Reusable 4.5s passive .nonactivatingPanel HUD hint banner (presentHintBanner) in DiagnosticFeedbackService
  - Full AgentCoordinator Xbox Play launching, backend selection persistence, Xbox launch timestamp history, context-aware Guide arbitration, controller-navigable diagnostic actions, and first-launch Guide Hint Badge triggers
affects: [04-03, phase-5-unified-couch-hub]

actuals:
  tokens: 14864
  tasks: 2
  commits: 2
plan_head_before: "bf266e47d4cf79396bbacad8b5a4d90b294c9c58"
plan_head_after: "6f0c6265e0710b150402a9a393f0240682c3d694"

tech-stack:
  added: [WebKit, Network]
  patterns:
    - "Direct Foundation.Process Chromium app-mode launch with owner-only 0o700 isolated ~/Library/Application Support/MacGameBar/XboxProfile directory and NSLock-guarded one-shot termination callbacks"
    - "Borderless key/main-capable NSWindow subclass hosting WKWebView with persistent cookies, desktop Safari UA, OAuth popup configuration reuse, and strict HTTPS allowlisting"
    - "Apple TN3179-compliant NWBrowser probe with NSLock-guarded one-shot ProbeCompletionBox and task-cancellation safety"
    - "Passive .nonactivatingPanel top-center 4.5s HUD hint banner that never steals focus from active Xbox streams"

key-files:
  created:
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Xbox/ChromiumAppModeSessionRunner.swift
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Xbox/WKWebViewSessionRunner.swift
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Xbox/GreenlightSidecarRunner.swift
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Xbox/RemotePlayDiagnosticsService.swift
  modified:
    - App/Info.plist
    - Packages/MacGameBar/Package.swift
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/DiagnosticFeedbackService.swift
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift

key-decisions:
  - "Encapsulated Greenlight NSWorkspace.openApplication, PID capture, and termination observer registration inside a single @MainActor helper returning Sendable pid_t to satisfy Swift 6.1.2 strict concurrency without sending non-Sendable NSRunningApplication across actor boundaries"
  - "Guarded RemotePlayDiagnosticsService NWBrowser probing with an NSLock-protected ProbeCompletionBox + withTaskCancellationHandler so timeouts, NWBrowser callbacks, and AgentCoordinator.stop() cancellations always cancel the browser and resume the continuation strictly once"
  - "Paused Xbox Remote Play launch on blocking LAN diagnostic errors (.localNetworkDenied, .consoleUnreachable) while wiring a controller-navigable xbox.diag.launch-anyway escape hatch so users on non-Bonjour VLANs are never hard-blocked"

patterns-established:
  - "XboxSessionRunning macOS runner suite (ChromiumAppModeSessionRunner, WKWebViewSessionRunner, GreenlightSidecarRunner) wired into AgentCoordinator behind nil-defaulted dependency injection"
  - "Xbox launch timestamps persisted under com.macgamebar.history.xboxLastLaunchTimestamps alongside Steam local launch history for Phase 5 unified Continue Playing"

requirements-completed: [XBOX-01, XBOX-02, XBOX-03, XBOX-04]

coverage:
  - id: D1
    description: "App/Info.plist declares NSLocalNetworkUsageDescription and Package.swift links WebKit and Network frameworks into MacGameBarMacOS"
    requirement: "XBOX-02"
    verification:
      - kind: command
        ref: "plutil -lint App/Info.plist App/MacGameBar.entitlements && swift build --package-path Packages/MacGameBar --target MacGameBarMacOS"
        status: pass
    human_judgment: false
  - id: D2
    description: "ChromiumBrowserDetector + ChromiumAppModeSessionRunner, hardened WKWebViewSessionRunner, and GreenlightSidecarRunner implement XboxSessionRunning cleanly under Swift 6.1.2"
    requirement: "XBOX-03"
    verification:
      - kind: command
        ref: "swift build --package-path Packages/MacGameBar --product MacGameBar"
        status: pass
    human_judgment: false
  - id: D3
    description: "RemotePlayDiagnosticsService probes Local Network via NWBrowser per Apple TN3179 and AgentCoordinator orchestrates Xbox Cloud/Remote Play launches, backend persistence, and LAN diagnostic actions"
    requirement: "XBOX-01"
    verification:
      - kind: command
        ref: "swift test --package-path Packages/MacGameBar && swift build --package-path Packages/MacGameBar --product MacGameBar"
        status: pass
    human_judgment: false
  - id: D4
    description: "DiagnosticFeedbackService 4.5s passive .nonactivatingPanel HUD hint badge and AgentCoordinator GuideArbitrationPolicy pass-through/summon wiring integrate with AppStateMachine"
    requirement: "XBOX-04"
    verification:
      - kind: command
        ref: "swift test --package-path Packages/MacGameBar"
        status: pass
    human_judgment: false

duration: 5min
completed: 2026-12-03
status: complete
---

# Phase 4 Plan 02: macOS Xbox Session Runners, Remote Play LAN Diagnostics & AgentCoordinator Wiring Summary

**Complete macOS Xbox Play runtime layer: `NSLocalNetworkUsageDescription`, `WebKit` & `Network` framework links, `ChromiumBrowserDetector` + `ChromiumAppModeSessionRunner`, hardened borderless `WKWebViewSessionRunner`, `GreenlightSidecarRunner`, TN3179 `RemotePlayDiagnosticsService`, 4.5s passive Guide Hint Badge, and full `AgentCoordinator` Xbox Play + Guide arbitration wiring — compiled with zero warnings and 83/83 tests passing on Apple Silicon.**

## Performance

- **Duration:** 5 min
- **Started:** 2026-12-03T11:52:24Z
- **Completed:** 2026-12-03T11:57:32Z
- **Tasks:** 2
- **Files modified:** 8 (4 created, 4 modified)

## Accomplishments
- Added `NSLocalNetworkUsageDescription` to `App/Info.plist` (verified via `plutil -lint`) and linked Apple first-party `Network` and `WebKit` frameworks into `MacGameBarMacOS` in `Packages/MacGameBar/Package.swift` (`D-03`, `D-05`, `T-04-02-SC`).
- Implemented `ChromiumBrowserDetector` and `ChromiumAppModeSessionRunner` checking `/Applications` and `~/Applications` in deterministic priority order (`Edge` -> `Chrome` -> `Brave` -> `Chromium`) plus optional `Greenlight.app`, launching isolated `0o700` `~/Library/Application Support/MacGameBar/XboxProfile` chromeless fullscreen `--app` processes directly via `Foundation.Process` with PID focus/termination and one-shot exit callbacks (`D-01`, `D-02`, `T-04-03`).
- Implemented hardened `WKWebViewSessionRunner` hosting a key/main-capable borderless screen-filling `NSWindow` (never `toggleFullScreen`) with `WKWebsiteDataStore.default()`, autoplay media enabled, desktop Safari User-Agent, `isElementFullscreenEnabled`, OAuth/MFA popup `createWebViewWith` reusing the exact passed `WKWebViewConfiguration`, forced `makeFirstResponder(webView)`, and strict `XboxAllowedDomainPolicy` HTTPS navigation filtering (`D-03`, `T-04-04`).
- Implemented optional `GreenlightSidecarRunner` launching detected `Greenlight.app` via `NSWorkspace` on `@MainActor` with PID tracking, focus/termination, and `didTerminateApplicationNotification` cleanup (`D-04`).
- Implemented Apple TN3179-compliant `RemotePlayDiagnosticsService` with a bounded `2.5s` `NWBrowser` LAN probe (`kDNSServiceErr_PolicyDenied` `-65570` / POSIX `EPERM`/`EACCES` classification), task-cancellation-safe one-shot continuation box, and System Settings Local Network privacy deep-link (`D-05`, `T-04-05`).
- Extended `DiagnosticFeedbackService` with `presentHintBanner(title:subtitle:durationSeconds:)` rendering a wide `520 x 68` top-center passive `.nonactivatingPanel` HUD toast (`4.5s`) without stealing focus from Xbox streams while preserving the `316 x 64` top-right Phase 1 trigger test banner (`D-07`).
- Wired full Xbox Play launching, backend preference & launch timestamp persistence, runtime environment refresh, Remote Play diagnostic actions (`xbox.diag.retry`, `xbox.diag.launch-anyway`, `xbox.diag.settings`, `xbox.diag.dismiss`), context-aware `GuideArbitrationPolicy` short-Guide pass-through, and first-launch Guide Hint Badge delivery in `AgentCoordinator` (`D-01`..`D-08`, `T-04-06`).

## Task Commits

Each task was committed atomically:

1. **Task 1: Add Local Network Plist Key, Link WebKit & Network Frameworks, and Implement Chromium, WKWebView & Greenlight Session Runners** - `c037000` (feat)
2. **Task 2: Implement RemotePlayDiagnosticsService, First-Launch Guide Hint Badge & Full AgentCoordinator Xbox Integration** - `6f0c626` (feat)

## Files Created/Modified
- `App/Info.plist` - Added `NSLocalNetworkUsageDescription` for macOS 15+ Local Network Privacy during Xbox Remote Play console discovery.
- `Packages/MacGameBar/Package.swift` - Linked `Network` and `WebKit` into `MacGameBarMacOS`.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Xbox/ChromiumAppModeSessionRunner.swift` - `ChromiumBrowserDetector` and `ChromiumAppModeSessionRunner` with isolated `0o700` profile and direct `Process` launch/PID lifecycle.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Xbox/WKWebViewSessionRunner.swift` - Borderless key-capable `XboxStreamWindow`, persistent WebKit host, OAuth popup `configuration` reuse, and strict HTTPS allowlist.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Xbox/GreenlightSidecarRunner.swift` - Optional `Greenlight.app` `NSWorkspace` runner with `@MainActor` termination observer.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Xbox/RemotePlayDiagnosticsService.swift` - Bounded `2.5s` `NWBrowser` Local Network probe and System Settings privacy deep-link.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/DiagnosticFeedbackService.swift` - Added `presentHintBanner` top-center `4.5s` passive `.nonactivatingPanel` HUD hint toast.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift` - Full Xbox Cloud/Remote Play orchestration, runtime detection, backend persistence, timestamp history, Guide arbitration, and diagnostic actions.

## Decisions Made
- Performed `NSWorkspace.shared.openApplication`, PID capture, and `didTerminateApplicationNotification` observer registration inside a single `@MainActor` helper in `GreenlightSidecarRunner` returning `Sendable` `pid_t` to satisfy Swift 6.1.2 strict concurrency cleanly.
- Used an `NSLock`-protected one-shot `ProbeCompletionBox` paired with `withTaskCancellationHandler` in `RemotePlayDiagnosticsService` so timeouts, `NWBrowser` callbacks, and `AgentCoordinator.stop()` cancellations always cancel the browser and resume the continuation strictly once.
- Paused Xbox Remote Play launch on blocking LAN diagnostics (`.localNetworkDenied`, `.consoleUnreachable`) while providing `xbox.diag.launch-anyway` so users on non-Bonjour VLANs can bypass the probe via controller.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Fixed async MainActor.run closure in GreenlightSidecarRunner**
- **Found during:** Task 1 (`swift build --target MacGameBarMacOS` on `ssh macmini`)
- **Issue:** `MainActor.run` expects a synchronous closure, rejecting an `async throws` closure calling `NSWorkspace.shared.openApplication(at:configuration:)`.
- **Fix:** Moved `openApplication`, PID capture, and termination observer setup into a dedicated `@MainActor private func openAndObserveGreenlight(...) async throws -> pid_t`.
- **Files modified:** `Packages/MacGameBar/Sources/MacGameBarMacOS/Xbox/GreenlightSidecarRunner.swift`
- **Commit:** `c037000`

## Issues Encountered

None beyond the Task 1 Swift 6 `MainActor.run` fix caught and resolved immediately on `ssh macmini`.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness
- Wave 3 (`04-03-PLAN.md`) can now wire `CompactOverlayView` (live Xbox Cloud Gaming & Xbox Remote Play tiles + controller-navigable Remote Play diagnostic banner) and `SettingsView` (Xbox Play Backend picker, detected browser badge, and Guide Hint Badge toggle/preview) directly against `AgentCoordinator`'s new observable properties and actions.

## Self-Check: PASSED

- Verified all 4 created files and 4 modified files exist on disk with LF line endings, zero `activateIgnoringOtherApps`, zero `toggleFullScreen`, zero `print()`, zero `/bin/sh`, and zero `SwiftUI` imports inside `MacGameBarMacOS`.
- Verified task commits `c037000` and `6f0c626` are ancestors of `HEAD` (`commits: 2`).
- Verified live on `ssh macmini`: `plutil -lint App/Info.plist App/MacGameBar.entitlements` (OK), `swift test --package-path Packages/MacGameBar` (**83/83 tests across 17 suites passed in 0.011s**), and `swift build --package-path Packages/MacGameBar --product MacGameBar` (0 warnings).

---
*Phase: 04-xbox-play-cloud-gaming-remote-play-guide-arbitration*
*Completed: 2026-12-03*
