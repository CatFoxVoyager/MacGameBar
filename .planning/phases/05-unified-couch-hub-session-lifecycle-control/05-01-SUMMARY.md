---
phase: 05-unified-couch-hub-session-lifecycle-control
plan: "01"
subsystem: unified-library-session-core
tags: [swift6, foundation, unified-library, session-lifecycle, process-attribution, protected-process, force-quit, swift-testing]

requires:
  - phase: 04-xbox-play-cloud-gaming-remote-play-guide-arbitration
    provides: Foundation-only MacGameBarCore module conventions, GameCatalogModels, XboxActiveStreamSession, ConfirmationModalState, and 17-suite / 83-test baseline
provides:
  - Pure-Swift SessionLifecycleModels (SessionAttributionTier, ActiveGameSession, ProcessCandidate, PendingSteamLaunch, SessionQuitPhase, SessionQuitEffect, SessionTerminationOutcome, HubFilterTab, and SessionManaging protocol)
  - Deterministic UnifiedLibraryService merging Steam games and Xbox Play launch history into Continue Playing ordering (with empty-history defaults) and Full-Screen Hub HubFilterTab catalogs
  - ProtectedProcessPolicy strictly blocking termination/Force Quit of com.valvesoftware.steam, steam_osx, steamwebhelper, ipcserver, and com.macgamebar.MacGameBar
  - 3-tier SteamProcessAttributionPolicy (Tier 1 installdir/reaper SteamLaunch AppId + child PID, Tier 2 bounded 45s activation delta excluding self/Steam/macOS shell, Tier 3 on-screen Rosetta 2/Wine/CrossOver/title wrapper fallback)
  - SessionLifecycleEngine driving the 5.0-second graceful-to-Force-Quit escalation state machine with destructive Cancel-default ConfirmationModalState payloads and auto-return-on-exit decisions
  - 14 new Swift Testing tests across UnifiedLibraryServiceTests, SteamProcessAttributionTests, and SessionLifecycleEngineTests (97/97 total tests passing across 20 suites on Apple Silicon)
affects: [05-02, 05-03]

actuals:
  tokens: 21477
  tasks: 2
  commits: 2
plan_head_before: "e3371e262ae9de32301cbfc34cbb273403538818"
plan_head_after: "100df1504176c4d2cefd5901c6d6a7503a2e2adc"

tech-stack:
  added: []
  patterns:
    - "Foundation-only Sendable session lifecycle and unified cross-ecosystem catalog services inside MacGameBarCore"
    - "3-tier Steam game process attribution with strict ProtectedProcessPolicy deny-list and macOS shell exclusion"
    - "Two-step Cancel-default focus-trapped quit escalation (.confirmGraceful -> 5.0s .terminating -> .confirmForceQuit) with auto-return-on-exit outcomes"

key-files:
  created:
    - Packages/MacGameBar/Sources/MacGameBarCore/Models/SessionLifecycleModels.swift
    - Packages/MacGameBar/Sources/MacGameBarCore/Library/UnifiedLibraryService.swift
    - Packages/MacGameBar/Sources/MacGameBarCore/Session/SessionLifecycleEngine.swift
    - Packages/MacGameBar/Tests/MacGameBarCoreTests/UnifiedLibraryServiceTests.swift
    - Packages/MacGameBar/Tests/MacGameBarCoreTests/SteamProcessAttributionTests.swift
    - Packages/MacGameBar/Tests/MacGameBarCoreTests/SessionLifecycleEngineTests.swift
  modified: []

key-decisions:
  - "Protected all com.valvesoftware.steam.* helper bundle IDs, Steam.app/MacGameBar.app bundle paths, and steam_osx/steamwebhelper/steam/ipcserver/MacGameBar binaries in ProtectedProcessPolicy without blocking Valve games such as com.valvesoftware.portal2"
  - "Derived canForceQuit automatically as false for in-process WKWebView Xbox sessions (and nil-PID sessions) inside SessionLifecycleEngine.upsertXboxSession so Force Quit escalation is structurally impossible for in-process streams"
  - "Deduplicated Steam catalog inputs in UnifiedLibraryService by item ID keeping the newest lastPlayed timestamp and filtered invalid zero/nil steamAppID entries before building Continue Playing and HubFilterTab lists"

patterns-established:
  - "SessionManaging protocol isolates Wave 2 NSWorkspace/libproc/CGWindowList session tracking behind a pure-Swift Sendable async contract"
  - "HubFilterTab.stepped(by:) provides wrap-around LB/RB tab cycling shared between Core tests and Wave 3 Full-Screen Hub UI"

requirements-completed: [UI-02, UI-03, SESS-01, SESS-02, SESS-03, SESS-04]

coverage:
  - id: D1
    description: "UnifiedLibraryService builds deterministic cross-ecosystem Continue Playing ordering with empty-history defaults and HubFilterTab catalogs"
    requirement: "UI-02"
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/UnifiedLibraryServiceTests.swift"
        status: pass
    human_judgment: false
  - id: D2
    description: "HubFilterTab and hubCatalogItems support Full-Screen Hub browsing across Continue Playing, Steam Library, Xbox Play, and Active Sessions with wrap-around LB/RB stepping"
    requirement: "UI-03"
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/UnifiedLibraryServiceTests.swift"
        status: pass
    human_judgment: false
  - id: D3
    description: "SteamProcessAttributionPolicy implements 3-tier Steam attribution (installdir/reaper, 45s activation delta, Rosetta 2/Wine/CrossOver wrapper fallback) while excluding protected and shell processes"
    requirement: "SESS-01"
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/SteamProcessAttributionTests.swift"
        status: pass
    human_judgment: false
  - id: D4
    description: "SessionLifecycleEngine maintains unified Steam and Xbox ActiveGameSession tracking sorted most-recent first with SessionManaging focus/lifecycle contracts"
    requirement: "SESS-02"
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/SessionLifecycleEngineTests.swift"
        status: pass
    human_judgment: false
  - id: D5
    description: "ProtectedProcessPolicy and SessionLifecycleEngine enforce Cancel-default graceful quit, 5.0s timeout escalation to Cancel-default Force Quit, and hard protection for steam_osx/MacGameBar/WKWebView"
    requirement: "SESS-03"
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/SessionLifecycleEngineTests.swift"
        status: pass
    human_judgment: false
  - id: D6
    description: "SessionLifecycleEngine emits shouldAutoReturnToOverlay == true whenever a tracked Steam or Xbox session exits while the overlay is hidden"
    requirement: "SESS-04"
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/SessionLifecycleEngineTests.swift"
        status: pass
    human_judgment: false

duration: 6min
completed: 2026-12-03
status: complete
---

# Phase 5 Plan 01: Pure-Swift Unified Library & Session Lifecycle Core Summary

**Pure-Swift Foundation-only `SessionLifecycleModels`, `UnifiedLibraryService`, `ProtectedProcessPolicy`, 3-tier `SteamProcessAttributionPolicy`, and 5-second graceful-to-Force-Quit `SessionLifecycleEngine` with auto-return-on-exit rules, verified by 14 new Swift Testing tests passing 97/97 across 20 suites on Apple Silicon.**

## Performance

- **Duration:** 6 min
- **Started:** 2026-12-03T12:21:43Z
- **Completed:** 2026-12-03T12:27:42Z
- **Tasks:** 2
- **Files modified:** 6 (6 created, 0 modified)

## Accomplishments
- Implemented Foundation-only `SessionLifecycleModels.swift` defining `SessionAttributionTier`, `ActiveGameSession` (with deterministic `steam.<appID>` / `xbox.<uuid>` ID helpers), `ProcessCandidate`, `PendingSteamLaunch`, `SessionQuitPhase`, `SessionQuitEffect`, `SessionTerminationOutcome`, `HubFilterTab` (with wrap-around `stepped(by:)` for `LB`/`RB`), and the `Sendable` `SessionManaging` protocol.
- Built `UnifiedLibraryService.swift` merging discovered Steam games and Xbox Play launch timestamps into deterministic **Continue Playing** ordering (falling back to `[Steam Big Picture, Xbox Cloud Gaming, Xbox Remote Play]` + alphabetical unplayed Steam games when launch history is empty) and `HubFilterTab` catalogs for the Full-Screen Hub.
- Built `SessionLifecycleEngine.swift` containing:
  - `ProtectedProcessPolicy` enforcing an immutable case-insensitive deny-list for `com.valvesoftware.steam`, `com.valvesoftware.steam.*` helpers, `steam_osx`, `steamwebhelper`, `steam`, `ipcserver`, and `com.macgamebar.MacGameBar` across attribution and termination (`T-05-01`).
  - 3-tier `SteamProcessAttributionPolicy` matching Tier 1 `installdir` paths and Valve `reaper SteamLaunch AppId=<id>` + child PIDs, Tier 2 bounded 45-second foreground activation deltas excluding protected/shell/baseline PIDs, and Tier 3 on-screen Rosetta 2 / Wine / CrossOver / Whisky / title wrapper windows (`T-05-02`).
  - `SessionLifecycleEngine` coordinating Steam launch reconciliation, Xbox stream tracking, two-step destructive Cancel-default quit modals (`beginQuitFlow` -> `5.0s` `.terminating` -> `confirmForceQuit`), in-process `WKWebView` Force Quit prevention, and `shouldAutoReturnToOverlay` outcomes when a tracked session exits while hidden (`T-05-03`).
- Added 3 Swift Testing suites (`UnifiedLibraryServiceTests`, `SteamProcessAttributionTests`, `SessionLifecycleEngineTests`) verified live on `ssh macmini` (`Apple M2`, `macOS 27.2.1`, `Swift 6.1.2`, `MacOSX15.5.sdk`) with **97/97 tests across 20 suites** passing in `0.010s` and clean `MacGameBar` product build with 0 warnings.

## Task Commits

Each task was committed atomically:

1. **Task 1: Implement Pure-Swift SessionLifecycleModels, UnifiedLibraryService & SessionLifecycleEngine in MacGameBarCore** - `5129e37` (feat)
2. **Task 2: Add Swift Testing Suites for UnifiedLibraryService, SteamProcessAttributionPolicy & SessionLifecycleEngine** - `100df15` (test)

## Files Created/Modified
- `Packages/MacGameBar/Sources/MacGameBarCore/Models/SessionLifecycleModels.swift` - Pure-Swift session models, quit state machine enums, `HubFilterTab`, and `SessionManaging` protocol.
- `Packages/MacGameBar/Sources/MacGameBarCore/Library/UnifiedLibraryService.swift` - Cross-ecosystem Continue Playing merger and Full-Screen Hub tab catalog builder.
- `Packages/MacGameBar/Sources/MacGameBarCore/Session/SessionLifecycleEngine.swift` - `ProtectedProcessPolicy`, 3-tier `SteamProcessAttributionPolicy`, and `SessionLifecycleEngine` 5s quit escalation + auto-return engine.
- `Packages/MacGameBar/Tests/MacGameBarCoreTests/UnifiedLibraryServiceTests.swift` - 4 Swift Testing cases verifying empty-history defaults, cross-ecosystem recency sorting, tie-breakers, `HubFilterTab` filtering, and `LB`/`RB` wrap-around.
- `Packages/MacGameBar/Tests/MacGameBarCoreTests/SteamProcessAttributionTests.swift` - 5 Swift Testing cases verifying Tier 1 `installdir`/reaper child resolution, Tier 2 45s activation delta & shell/protected guards, Tier 3 Rosetta 2/Wine/CrossOver/title fallback, and `ProtectedProcessPolicy`.
- `Packages/MacGameBar/Tests/MacGameBarCoreTests/SessionLifecycleEngineTests.swift` - 5 Swift Testing cases verifying Steam+Xbox session sorting, 5.0s graceful-to-Force-Quit escalation, early exit/cancellation cleanup, `steam_osx`/`WKWebView` Force Quit blocking, and auto-return-on-exit decisions.

## Decisions Made
- Protected all `com.valvesoftware.steam.*` helper bundle identifiers, `Steam.app`/`MacGameBar.app` bundle paths, and `steam_osx`/`steamwebhelper`/`steam`/`ipcserver`/`MacGameBar` executables in `ProtectedProcessPolicy` while ensuring Valve's own games (e.g., `com.valvesoftware.portal2`) remain attributable and cleanly quittable.
- Automatically set `canForceQuit = false` in `SessionLifecycleEngine.upsertXboxSession` for `.wkWebView` (and any session without an external PID) so Force Quit escalation is structurally impossible for in-process streams.
- Deduplicated Steam catalog items by ID (retaining the latest `lastPlayed` timestamp) and excluded zero/nil `steamAppID` entries inside `UnifiedLibraryService` so Continue Playing and Hub tabs stay clean and deterministic.

## Deviations from Plan

None - plan executed exactly as written.

## Issues Encountered

None - all targets compiled on the first attempt with zero Swift 6.1.2 warnings and all 97 tests across 20 suites passed live on `ssh macmini`.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness
- Wave 2 (`05-02-PLAN.md`) can now implement `SessionManagerService` (`NSWorkspace` + `libproc` + `CGWindowListCopyWindowInfo` live observer/controller), `OverlayPanelController.setPresentation(_:)` borderless full-screen expansion, and `AgentCoordinator` session/quit/auto-return wiring directly against these locked `MacGameBarCore` contracts.

## Self-Check: PASSED

- Verified all 6 created files exist on disk with Unix LF line endings, UTF-8 without BOM, zero `print()`, zero stubs/TODOs, and Foundation-only imports in `MacGameBarCore`.
- Verified task commits `5129e37` and `100df15` are ancestors of `HEAD`.
- Verified `swift test --package-path Packages/MacGameBar` (97/97 tests across 20 suites) and `swift build --package-path Packages/MacGameBar --product MacGameBar` pass with 0 warnings on Apple Silicon `macmini`.

---
*Phase: 05-unified-couch-hub-session-lifecycle-control*
*Completed: 2026-12-03*
