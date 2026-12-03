---
phase: 05-unified-couch-hub-session-lifecycle-control
plan: "02"
subsystem: macos-session-lifecycle-and-hub-overlay
tags: [swift6, appkit, darwin-libproc, cgwindowlist, nspanel, session-management, force-quit, auto-return]

requires:
  - phase: 05-unified-couch-hub-session-lifecycle-control
    provides: Pure-Swift SessionLifecycleModels, UnifiedLibraryService, ProtectedProcessPolicy, 3-tier SteamProcessAttributionPolicy, SessionLifecycleEngine, and 20-suite / 97-test baseline (05-01)
provides:
  - Live NSWorkspace + Darwin libproc/KERN_PROCARGS2 + CGWindowListCopyWindowInfo SessionManagerService implementing SessionManaging with 0% idle polling CPU, TOCTOU-guarded ProtectedProcessPolicy termination, one-press focus/switch, and auto-return stream
  - Smooth animated OverlayPanelController.setPresentation(_:animated:) expanding and collapsing the same auxiliary GameOverlayPanel between compact bounds and borderless screen-filling activeScreen.frame without toggleFullScreen(_:), plus NSWorkspace.didWakeNotification bounds re-clamping
  - Full AgentCoordinator orchestration of UnifiedLibraryService, SessionManagerService, animated Y-button Compact <-> FullScreenHub transitions, LB/RB HubFilterTab cycling, Active Sessions one-press focus and 5s Quit-to-Force-Quit escalation modal flow, and auto-return on tracked session exit
affects: [05-03]

actuals:
  tokens: 18058
  tasks: 2
  commits: 2
plan_head_before: "5b345fe5eef70dcefe7d6bb06a9af09d22f7f29f"
plan_head_after: "4e191a5eeb07cab78da3c7d2eee3b77d7157df7f"

tech-stack:
  added: []
  patterns:
    - "Passive NSWorkspace launch/activate/terminate observers paired with bounded 500ms Darwin libproc/CGWindowList pending-Steam-launch reconciliation for 0% idle CPU"
    - "TOCTOU live PID re-verification via NSRunningApplication + proc_pidpath against ProtectedProcessPolicy and macOS shell/daemon deny-list before every terminate/forceTerminate/SIGTERM/SIGKILL"
    - "Single-panel NSAnimationContext frame expansion (0.22s easeInEaseOut) on auxiliary GameOverlayPanel with active-screen and wake re-clamping (zero Space switches)"
    - "Coordinator-level rising-edge LB/RB HubFilterTab cycling in FullScreenHub mode with modal/drain/dismiss held-button reset"

key-files:
  created:
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Session/SessionManagerService.swift
  modified:
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Windowing/OverlayPanelController.swift
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift

key-decisions:
  - "Used 4 * Int(MAXPATHLEN) (4096) in SessionManagerService.executablePath(for:) because Apple's MacOSX15.5.sdk C macro PROC_PIDPATHINFO_MAXSIZE is unavailable to Swift's Clang importer"
  - "Captured wasOverlayVisible before syncOverlayState() in AgentCoordinator.processAppEffects so initial summon from hidden sets frame directly and refreshes catalogs while visible Y/B presentation toggles animate instantaneously without re-scanning"
  - "Extended SessionManagerService live TOCTOU PID protection beyond ProtectedProcessPolicy to also reject PID <= 1, self PID, system shells, and WindowServer/loginwindow/Finder/Dock/launchd executables before any termination signal"

patterns-established:
  - "SessionManagerService exposes multi-consumer NSLock-protected sessionsStream (yielding initial snapshot on subscribe) and autoReturnStream matching SteamGameProvider conventions"
  - "AgentCoordinator routes continue.*, hub.*, session.active.*, action.expand-hub, and action.collapse-hub FocusNodeIDs directly for Wave 3 CompactOverlayView and FullScreenHubView"

requirements-completed: [UI-02, UI-03, SESS-01, SESS-02, SESS-03, SESS-04]

coverage:
  - id: D1
    description: "AgentCoordinator exposes UnifiedLibraryService-backed continuePlayingItems and hubCatalogItems(for:) plus persisted steamBigPictureLastPlayed and launchCatalogItem(_:)"
    requirement: "UI-02"
    verification:
      - kind: build
        ref: "Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift"
        status: pass
    human_judgment: false
  - id: D2
    description: "OverlayPanelController.setPresentation(_:animated:) smoothly animates GameOverlayPanel between compact bar and borderless screen-filling activeScreen.frame without toggleFullScreen(_:), re-clamping on screen change and wake, wired to Y toggle and LB/RB HubFilterTab cycling in AgentCoordinator"
    requirement: "UI-03"
    verification:
      - kind: build
        ref: "Packages/MacGameBar/Sources/MacGameBarMacOS/Windowing/OverlayPanelController.swift"
        status: pass
    human_judgment: false
  - id: D3
    description: "SessionManagerService observes NSWorkspace notifications, Darwin libproc/KERN_PROCARGS2 Steam child/reaper trees, and CGWindowListCopyWindowInfo on-screen windows to track Steam and Xbox sessions with 0% idle polling CPU"
    requirement: "SESS-01"
    verification:
      - kind: build
        ref: "Packages/MacGameBar/Sources/MacGameBarMacOS/Session/SessionManagerService.swift"
        status: pass
    human_judgment: false
  - id: D4
    description: "SessionManagerService.focusSession(_:) and AgentCoordinator.focusActiveSession(_:) switch to any active Steam or Xbox session in one controller press without activateIgnoringOtherApps"
    requirement: "SESS-02"
    verification:
      - kind: build
        ref: "Packages/MacGameBar/Sources/MacGameBarMacOS/Session/SessionManagerService.swift"
        status: pass
    human_judgment: false
  - id: D5
    description: "AgentCoordinator and SessionManagerService execute Cancel-default graceful Quit with 5.0s polling escalation to Cancel-default Force Quit while enforcing TOCTOU live PID protection for steam_osx/steamwebhelper/MacGameBar/system daemons"
    requirement: "SESS-03"
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/SessionLifecycleEngineTests.swift"
        status: pass
    human_judgment: false
  - id: D6
    description: "SessionManagerService emits autoReturnStream on tracked Steam/Xbox exit while overlay is hidden and AgentCoordinator summons MacGameBar compact bar automatically"
    requirement: "SESS-04"
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/SessionLifecycleEngineTests.swift"
        status: pass
    human_judgment: false

duration: 7min
completed: 2026-12-03
status: complete
---

# Phase 5 Plan 02: macOS SessionManagerService, Animated Full-Screen Hub Panel & AgentCoordinator Wiring Summary

**Live `NSWorkspace` + Darwin `libproc`/`KERN_PROCARGS2` + `CGWindowListCopyWindowInfo` `SessionManagerService`, smooth single-panel `OverlayPanelController.setPresentation(_:animated:)` borderless expansion (zero `toggleFullScreen`), and full `AgentCoordinator` unified hub, `LB`/`RB` tab switching, one-press focus, 5s Quit-to-Force-Quit escalation, and auto-return wiring verified live on Apple Silicon with 97/97 tests passing and zero warnings.**

## Performance

- **Duration:** 7 min
- **Started:** 2026-12-03T12:29:46Z
- **Completed:** 2026-12-03T12:36:38Z
- **Tasks:** 2
- **Files modified:** 3 (1 created, 2 modified)

## Accomplishments
- Created `Packages/MacGameBar/Sources/MacGameBarMacOS/Session/SessionManagerService.swift` implementing `SessionManaging`:
  - Passive `NSWorkspace` observers (`didLaunchApplicationNotification`, `didActivateApplicationNotification`, `didTerminateApplicationNotification`) paired with a bounded 500ms pending-Steam-launch reconciliation task that cancels immediately once launches attribute or expire (0% idle CPU).
  - Live `ProcessCandidate` snapshot builder combining `NSWorkspace.shared.runningApplications`, `CGWindowListCopyWindowInfo` on-screen windows (catching Rosetta 2 / Wine / CrossOver wrappers), and bounded Darwin `libproc` (`proc_listchildpids`, `proc_pidpath`, `proc_pidinfo`) + `sysctl` `KERN_PROCARGS2` argument extraction (64 KiB / 64 arg cap) for Tier 1 Valve `reaper SteamLaunch AppId=<id>` attribution.
  - Unified Steam + Xbox session registry, one-press focus via `runningApp.activate()` or `xboxFocusHandler`, TOCTOU-guarded live PID re-verification blocking `steam_osx`, `steamwebhelper`, `com.valvesoftware.steam.*`, `MacGameBar`, Finder, Dock, WindowServer, and loginwindow before any `terminate()`, `forceTerminate()`, `SIGTERM`, or `SIGKILL`, plus `autoReturnStream` emission when a tracked session exits while hidden.
- Upgraded `Packages/MacGameBar/Sources/MacGameBarMacOS/Windowing/OverlayPanelController.swift`:
  - Added `setPresentation(_:animated:)` animating the existing auxiliary `GameOverlayPanel` (`0.22s` `easeInEaseOut`) between compact bounds and borderless screen-filling `activeScreen.frame` (`fullScreenOverscanMargin = 24`) without ever calling `toggleFullScreen(_:)`.
  - Added `NSWorkspace.didWakeNotification` observation alongside `NSApplication.didChangeScreenParametersNotification` to re-clamp bounds cleanly on display change or HDMI/TV wake, removing both tokens in `stop()` and `deinit`.
- Upgraded `Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift`:
  - Injected optional `SessionManaging` (defaulting to live `SessionManagerService` wired to Chromium/WebKit/Greenlight runners), exposed `activeSessions`, `selectedHubTab`, `sessionQuitPhase`, `steamBigPictureLastPlayed`, `continuePlayingItems`, and `hubCatalogItems(for:)`.
  - Routed `Y`/`B` presentation transitions through animated `OverlayPanelController.setPresentation` (preserving instant non-scanning toggles while refreshing catalogs on initial summon from hidden) and intercepted rising-edge `LB`/`RB` in `.fullScreenHub` to cycle `HubFilterTab` cleanly.
  - Wired Steam pending-launch registration, Xbox session registration/unregistration, `launchCatalogItem(_:)`, `focusActiveSession(_:)`, `requestQuitActiveSession(_:)`, 250ms-polled 5.0s Quit-to-Force-Quit modal escalation, auto-return on tracked session exit, and Phase 5 node activation prefixes (`action.expand-hub`, `action.collapse-hub`, `session.active.*`, `continue.*`, `hub.*`).
- Verified live on `ssh macmini` (`Apple M2`, `macOS 27.2.1`, `Apple Swift 6.1.2`, `MacOSX15.5.sdk`): `swift test --package-path Packages/MacGameBar` passed **97/97 tests across 20 suites** in `0.011s`, and `swift build --package-path Packages/MacGameBar --product MacGameBar` succeeded with **0 errors and 0 warnings**.

## Task Commits

Each task was committed atomically:

1. **Task 1: Build SessionManagerService & Upgrade OverlayPanelController with Smooth Screen-Filling Expansion** - `c2e8a07` (feat)
2. **Task 2: Wire UnifiedLibraryService, SessionManagerService, Hub Navigation, Quit Escalation & Auto-Return in AgentCoordinator** - `4e191a5` (feat)

## Files Created/Modified
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Session/SessionManagerService.swift` - Live `NSWorkspace`, Darwin `libproc`/`KERN_PROCARGS2`, and `CGWindowListCopyWindowInfo` session manager, TOCTOU-guarded termination executor, and `sessionsStream`/`autoReturnStream` broadcaster.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Windowing/OverlayPanelController.swift` - Smooth animated `setPresentation(_:animated:)` on the auxiliary `GameOverlayPanel` (24pt overscan full-screen hub) plus `NSWorkspace.didWakeNotification` bounds re-clamping.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift` - Unified library helpers, `SessionManaging` subscription/auto-return, animated Hub transitions, `LB`/`RB` tab cycling, one-press session focus, and 5s Quit-to-Force-Quit escalation wiring.

## Decisions Made
- Replaced the Clang-unavailable C macro `PROC_PIDPATHINFO_MAXSIZE` with `4 * Int(MAXPATHLEN)` (4096 bytes) in `SessionManagerService.executablePath(for:)` for clean Swift 6.1.2 compilation against `MacOSX15.5.sdk`.
- Captured `wasOverlayVisible` before `syncOverlayState()` in `AgentCoordinator.processAppEffects` so transitions between visible `.compactBar` and `.fullScreenHub` animate via `setPresentation(_:animated: true)` without triggering redundant library/runtime rescans.
- Added explicit system daemon (`windowserver`, `loginwindow`, `finder`, `dock`, `launchd`, `systemuiserver`, `controlcenter`, `notificationcenterui`) and `pid <= 1` / self-PID checks to `SessionManagerService.liveProcessIsProtected(_:)` on top of `ProtectedProcessPolicy`.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 3 - Blocking] Replaced Swift-unavailable `PROC_PIDPATHINFO_MAXSIZE` C macro with `4 * Int(MAXPATHLEN)`**
- **Found during:** Task 1 (`swift build --target MacGameBarMacOS` on `ssh macmini`)
- **Issue:** `MacOSX15.5.sdk`'s `sys/proc_info.h` defines `#define PROC_PIDPATHINFO_MAXSIZE (4*MAXPATHLEN)` which Swift 6.1.2 marks unavailable (`structure not supported`).
- **Fix:** Defined `private static let maxPIDPathBufferSize = 4 * Int(MAXPATHLEN)` in `SessionManagerService.swift`.
- **Files modified:** `Packages/MacGameBar/Sources/MacGameBarMacOS/Session/SessionManagerService.swift`
- **Commit:** `c2e8a07`

## Issues Encountered

None beyond the `PROC_PIDPATHINFO_MAXSIZE` macro import resolved inline during Task 1; Task 2 compiled cleanly on the first attempt with 0 warnings and 97/97 tests passing.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness
- Wave 3 (`05-03-PLAN.md`) can now build `ActiveSessionStripView`, `FullScreenHubView`, upgraded `CompactOverlayView`, ecosystem-aware `GameCoverCardView`, and `OverlayContainerView` directly against `AgentCoordinator`'s live `activeSessions`, `selectedHubTab`, `continuePlayingItems`, `hubCatalogItems(for:)`, `action.expand-hub`, `session.active.*`, `continue.*`, and `hub.*` contracts.

## Self-Check: PASSED

- Verified all 3 created/modified Swift files exist on disk with Unix LF line endings, UTF-8 without BOM, zero `toggleFullScreen`, zero `activateIgnoringOtherApps`, zero `@FocusState`, zero `print()`, zero macOS 26-only SDK APIs, and zero stubs/TODOs.
- Verified task commits `c2e8a07` and `4e191a5` are ancestors of `HEAD`.
- Verified `swift test --package-path Packages/MacGameBar` (97/97 tests across 20 suites, 0.011s) and `swift build --package-path Packages/MacGameBar --product MacGameBar` (0 errors, 0 warnings) pass live on Apple Silicon `macmini`.

---
*Phase: 05-unified-couch-hub-session-lifecycle-control*
*Completed: 2026-12-03*
