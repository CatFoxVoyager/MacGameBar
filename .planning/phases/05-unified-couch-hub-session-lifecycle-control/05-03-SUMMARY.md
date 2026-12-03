---
phase: 05-unified-couch-hub-session-lifecycle-control
plan: "03"
subsystem: unified-couch-hub-ui
tags: [swift6, swiftui, appkit, couch-hub, full-screen-hub, active-sessions, focus-navigation, codesign]

requires:
  - phase: 05-unified-couch-hub-session-lifecycle-control
    provides: Pure-Swift UnifiedLibraryService, SessionLifecycleModels, SessionLifecycleEngine (05-01), live SessionManagerService, animated OverlayPanelController.setPresentation, and AgentCoordinator hub/session/quit/auto-return wiring (05-02)
provides:
  - Ecosystem-aware, configurable-size GameCoverCardView supporting Steam, Xbox Cloud Gaming, and Xbox Remote Play across both Compact Bar and 10-foot Full-Screen Hub grids
  - Reusable 10-foot ActiveSessionStripView rendering live Steam and Xbox sessions in horizontal compact strip and 2-column hub grid with [A] Switch/Resume and [X] Quit cues
  - 10-foot FullScreenHubView toggled via Y with live controller battery + visible-only clock + active session count header, LB/RB HubFilterTab tabs, 5-column LazyVGrid + ScrollViewReader auto-scroll, and Cancel-default Quit/Force-Quit modal hosting
  - Upgraded CompactOverlayView unified couch dashboard combining header telemetry, live ActiveSessionStripView, Quick Shortcuts (Xbox Cloud, Xbox Remote Play, Steam Big Picture, Full-Screen Hub), and unified Steam + Xbox Continue Playing cover-art row
  - OverlayContainerView mounted inside the single GameOverlayPanel NSHostingView in MacGameBarAppShell switching smoothly between CompactOverlayView and FullScreenHubView with zero Space switches
  - Signed, verified dist/MacGameBar.app passing plutil -lint, 97/97 tests across 20 Swift Testing suites, swift build --product MacGameBar, ./scripts/dev-run.sh --build-only --adhoc, codesign --verify --verbose=2, and Info.plist verification on Apple Silicon Mac mini
affects: [06-01]

actuals:
  tokens: 27322
  tasks: 2
  commits: 2
plan_head_before: "6db914a1b650dc2cd82729418659c7071f2e3afd"
plan_head_after: "094f3ed57d42513be404dbf9430d1b4071b68153"

tech-stack:
  added: []
  patterns:
    - "Presentation-scoped FocusGraph ownership preventing CompactOverlayView and FullScreenHubView from overwriting each other during animated Y/B transitions"
    - "Strict FocusNavigationEngine-only focus management (zero @FocusState) with exact 5-column library and 2-column session LazyVGrid parity + ScrollViewReader centering"
    - "Zero-idle-CPU header clocks gating TimelineView(.periodic(from: .now, by: 30)) strictly behind coordinator.isOverlayVisible in both CompactOverlayView and FullScreenHubView"
    - "Single-NSHostingView OverlayContainerView switching between CompactOverlayView and FullScreenHubView inside the auxiliary GameOverlayPanel with zero Space switches"

key-files:
  created:
    - Packages/MacGameBar/Sources/MacGameBarUI/Overlay/ActiveSessionStripView.swift
    - Packages/MacGameBar/Sources/MacGameBarUI/Overlay/FullScreenHubView.swift
  modified:
    - Packages/MacGameBar/Sources/MacGameBarUI/Overlay/GameCoverCardView.swift
    - Packages/MacGameBar/Sources/MacGameBarUI/Overlay/CompactOverlayView.swift
    - Packages/MacGameBar/Sources/MacGameBarUI/MacGameBarAppShell.swift

key-decisions:
  - "Rendered unambiguous ecosystem pills (Steam, Xbox Cloud, Remote Play) on both artwork and typographic fallback layers of GameCoverCardView and sized cards dynamically (112x158 compact vs 168x234 10-foot hub)"
  - "Structured ActiveSessionStripView session cards with sibling Resume and Quit Buttons inside a single couchFocusRing container to avoid nested SwiftUI Buttons while giving pointer users direct click access alongside gamepad A/X routing"
  - "Used static formatted session start timestamps instead of SwiftUI Text(date, style: .relative) in ActiveSessionStripView hub cards to prevent unnecessary per-second SwiftUI redraws"
  - "Kept CompactOverlayView.NodeID.activeSession as the nonisolated literal \"action.test-modal\" rather than referencing @MainActor-isolated ActiveSessionStripView.idleNodeID for Swift 6 strict concurrency"

patterns-established:
  - "OverlayContainerView inside MacGameBarAppShell serves as the single presentation router for Compact Bar <-> Full-Screen Hub inside GameOverlayPanel"
  - "FullScreenHubView and CompactOverlayView share identical modal overlay precedence (launchProgress -> RemotePlayDiagnosticBannerView -> OverlayConfirmationModalView)"

requirements-completed: [UI-02, UI-03, SESS-01, SESS-02, SESS-03, SESS-04]

coverage:
  - id: D1
    description: "CompactOverlayView displays controller connection/battery telemetry, visible-only clock, live ActiveSessionStripView, Quick Shortcuts (Xbox Cloud, Xbox Remote Play, Steam Big Picture, Full-Screen Hub), and unified Steam + Xbox Continue Playing cover-art row"
    requirement: "UI-02"
    verification:
      - kind: build
        ref: "Packages/MacGameBar/Sources/MacGameBarUI/Overlay/CompactOverlayView.swift"
        status: pass
    human_judgment: false
  - id: D2
    description: "FullScreenHubView and OverlayContainerView expand smoothly inside the same GameOverlayPanel on Y with LB/RB HubFilterTab tabs, 5-column LazyVGrid + ScrollViewReader 2D FocusNavigationEngine traversal, and B collapse/dismiss"
    requirement: "UI-03"
    verification:
      - kind: build
        ref: "Packages/MacGameBar/Sources/MacGameBarUI/Overlay/FullScreenHubView.swift"
        status: pass
    human_judgment: false
  - id: D3
    description: "ActiveSessionStripView renders live Steam (native/active/Wine wrapper) and Xbox Cloud/Remote Play sessions with unambiguous ecosystem badges, live indicator dot, and backend/attribution metadata"
    requirement: "SESS-01"
    verification:
      - kind: build
        ref: "Packages/MacGameBar/Sources/MacGameBarUI/Overlay/ActiveSessionStripView.swift"
        status: pass
    human_judgment: false
  - id: D4
    description: "ActiveSessionStripView and both overlay presentations route [A] Switch/Resume directly to coordinator.focusActiveSession(_:) for one-press session switching"
    requirement: "SESS-02"
    verification:
      - kind: build
        ref: "Packages/MacGameBar/Sources/MacGameBarUI/Overlay/ActiveSessionStripView.swift"
        status: pass
    human_judgment: false
  - id: D5
    description: "ActiveSessionStripView routes [X] Quit to coordinator.requestQuitActiveSession(_:) and both CompactOverlayView and FullScreenHubView host Cancel-default focus-trapped OverlayConfirmationModalView for Quit and Force-Quit confirmation"
    requirement: "SESS-03"
    verification:
      - kind: build
        ref: "Packages/MacGameBar/Sources/MacGameBarUI/Overlay/FullScreenHubView.swift"
        status: pass
    human_judgment: false
  - id: D6
    description: "End-to-end signed dist/MacGameBar.app bundle verified live on Apple Silicon Mac mini (plutil, 97/97 tests across 20 suites, swift build, dev-run.sh --build-only --adhoc, codesign --verify, Info.plist keys)"
    requirement: "SESS-04"
    verification:
      - kind: integration
        ref: "dist/MacGameBar.app"
        status: pass
    human_judgment: false

duration: 9min
completed: 2026-12-03
status: complete
---

# Phase 5 Plan 03: Unified Couch Hub UI, Active Session Strip & Signed Bundle Gate Summary

**Ecosystem-aware `GameCoverCardView`, reusable `ActiveSessionStripView`, 10-foot `FullScreenHubView`, upgraded `CompactOverlayView` unified dashboard, and single-panel `OverlayContainerView` in `MacGameBarAppShell` verified live on Apple Silicon Mac mini with 97/97 tests across 20 suites, 0 build warnings, and signed `dist/MacGameBar.app` passing `codesign --verify` and `Info.plist` checks.**

## Performance

- **Duration:** 9 min
- **Started:** 2026-12-03T12:38:44Z
- **Completed:** 2026-12-03T12:47:22Z
- **Tasks:** 2
- **Files modified:** 5 (2 created, 3 modified)

## Accomplishments
- Upgraded `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/GameCoverCardView.swift`:
  - Added configurable `cardWidth`, `cardHeight`, and `subtitleBadge` parameters with backward-compatible defaults (`112x158` compact bar, `168x234` 10-foot hub).
  - Made accent colors, ecosystem badges (`Steam`, `Xbox Cloud`, `Remote Play`), center SF Symbols (`gamecontroller.fill` / `tv.fill` / `cloud.fill` / `tv.and.mediabox`), and fallback gradients dynamically ecosystem-aware across Steam and Xbox Play.
- Created `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/ActiveSessionStripView.swift`:
  - Implemented reusable 10-foot Active Sessions UI supporting both compact horizontal `ScrollViewReader` strip (`isCompact: true`) and 2-column Full-Screen Hub `LazyVGrid` (`isCompact: false`) with live emerald indicator dot, unambiguous ecosystem badges, attribution/backend subtitles, `[A] Switch / Resume` and `[X] Quit` glyph cues, `"Safe Quit"` protection caption for Steam titles, and clean empty state.
- Created `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/FullScreenHubView.swift`:
  - Built the 10-foot screen-filling Library Hub toggled via `Y`, featuring live controller battery + visible-only `TimelineView(.periodic(from: .now, by: 30))` clock + active sessions count header, `LB`/`RB` `HubFilterTab` pills (`Continue Playing`, `Steam Library`, `Xbox Play`, `Active Sessions`), exact 5-column cover-art and 2-column active session `LazyVGrid` grids paired 1:1 with `FocusNavigationEngine` + `ScrollViewReader` auto-scroll, persistent `XboxGlyphPromptBar`, and full launch/diagnostic/Quit/Force-Quit modal hosting.
- Upgraded `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/CompactOverlayView.swift`:
  - Delivered the unified couch dashboard with live Active Sessions header count pill, embedded `ActiveSessionStripView`, Quick Shortcuts (`Xbox Cloud Gaming`, `Xbox Remote Play`, `Steam Big Picture`, `Full-Screen Hub`), and unified Steam + Xbox `Continue Playing` horizontal cover-art row ordered by recency, with presentation-scoped `FocusGraph` ownership (`guard coordinator.overlayPresentation != .fullScreenHub`) and visible-only clock gating.
- Upgraded `Packages/MacGameBar/Sources/MacGameBarUI/MacGameBarAppShell.swift`:
  - Added `OverlayContainerView` switching smoothly between `CompactOverlayView` and `FullScreenHubView` inside the same `GameOverlayPanel` `NSHostingView` (`sizingOptions = []`, zero Space switches) and pre-registered the initial unified `CompactOverlayView.defaultFocusGraph(activeSessions:continuePlayingItems:)` prior to `coordinator.start()`.
- Verified live on `ssh macmini` (`Apple M2`, `macOS 27.2.1`, `Apple Swift 6.1.2`, `MacOSX15.5.sdk`):
  - `plutil -lint App/Info.plist App/MacGameBar.entitlements`: OK
  - `swift test --package-path Packages/MacGameBar`: **97/97 tests across 20 suites passed in 0.011s** (0 warnings)
  - `swift build --package-path Packages/MacGameBar --product MacGameBar`: **0 errors, 0 warnings**
  - `./scripts/dev-run.sh --build-only --adhoc` + `codesign --verify --verbose=2 dist/MacGameBar.app`: `valid on disk`, `satisfies its Designated Requirement`
  - `dist/MacGameBar.app/Contents/Info.plist`: `LSUIElement=1`, `CFBundleIdentifier=com.macgamebar.MacGameBar`, non-empty `NSLocalNetworkUsageDescription`

## Task Commits

Each task was committed atomically:

1. **Task 1: Upgrade GameCoverCardView & Build ActiveSessionStripView and FullScreenHubView** - `7ea1b55` (feat)
2. **Task 2: Upgrade CompactOverlayView & MacGameBarAppShell and Execute Full Signed Bundle Gate on ssh macmini** - `094f3ed` (feat)

## Files Created/Modified
- `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/GameCoverCardView.swift` - Ecosystem-aware (Steam, Xbox Cloud, Remote Play) and configurable-size 10-foot cover-art card with subtitle badges.
- `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/ActiveSessionStripView.swift` - Reusable 10-foot Active Sessions strip/grid with live indicator, ecosystem badge, attribution/backend metadata, `[A]` Switch/Resume, and `[X]` Quit controls.
- `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/FullScreenHubView.swift` - 10-foot screen-filling Library Hub with `LB`/`RB` `HubFilterTab` strip, 5-column/2-column `LazyVGrid` + `ScrollViewReader` 2D focus navigation, visible-only clock, and modal traps.
- `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/CompactOverlayView.swift` - Complete unified Steam + Xbox compact dashboard with live `ActiveSessionStripView`, Quick Shortcuts (including Full-Screen Hub), and unified Continue Playing cover-art row.
- `Packages/MacGameBar/Sources/MacGameBarUI/MacGameBarAppShell.swift` - Single-panel `OverlayContainerView` switching between `CompactOverlayView` and `FullScreenHubView` inside `GameOverlayPanel`.

## Decisions Made
- Displayed unambiguous ecosystem badges (`Steam`, `Xbox Cloud`, `Remote Play`) on both artwork and typographic fallback states of `GameCoverCardView` so mixed Steam/Xbox rows stay instantly distinguishable at 10 feet (`T-05-07`).
- Built `ActiveSessionStripView` cards with sibling Resume and Quit `Button`s inside a single `.couchFocusRing` container so pointer clicks work cleanly without nested SwiftUI buttons while controller `A`/`X` routes through `AgentCoordinator`.
- Formatted active session start times statically (`format: .dateTime.hour().minute()`) in `ActiveSessionStripView` hub cards instead of using `.relative` ticking text, preserving minimal UI redraws (`T-05-08`).

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 3 - Blocking] Replaced `@MainActor`-isolated default value in `CompactOverlayView.NodeID.activeSession` with literal `"action.test-modal"`**
- **Found during:** Task 2 (`swift test` on `ssh macmini`)
- **Issue:** Referencing `ActiveSessionStripView.idleNodeID` from nonisolated `CompactOverlayView.NodeID` triggered a Swift 6.1.2 strict concurrency error (`main actor-isolated default value in a nonisolated context`) because `ActiveSessionStripView` conforms to `@MainActor`-isolated `View`.
- **Fix:** Set `CompactOverlayView.NodeID.activeSession` directly to the identical string literal `"action.test-modal"`.
- **Files modified:** `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/CompactOverlayView.swift`
- **Commit:** `094f3ed`

## Issues Encountered

None beyond the Swift 6 actor-isolation default value fix caught immediately on `macmini`; the full Wave 3 verification gate passed cleanly with 0 warnings and 97/97 tests passing.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness
- Phase 5 (`Unified Couch Hub & Session Lifecycle Control`) is now 100% implemented across all 3 waves (Pure-Swift Core, macOS Session/Panel/Coordinator layer, and 10-foot SwiftUI Couch Hub & Session Control UI) with signed `dist/MacGameBar.app` verified on Apple Silicon.
- Ready for Phase 5 verification and Phase 6 (`Guided Onboarding Wizard & Open-Source Release Packaging`).

## Self-Check: PASSED

- Verified all 5 created/modified Swift files exist on disk with Unix LF line endings, UTF-8 without BOM, zero `@FocusState`, zero `NSGlassEffectView`/`.glassEffect`, zero `print()`, and zero stubs/TODOs.
- Verified task commits `7ea1b55` and `094f3ed` are ancestors of `HEAD` (`plan_head_before=6db914a1b650dc2cd82729418659c7071f2e3afd`, `plan_head_after=094f3ed57d42513be404dbf9430d1b4071b68153`, `commits=2`).
- Verified live `ssh macmini` gate passed: `plutil -lint`, 97/97 tests across 20 suites (`0.011s`), `swift build --product MacGameBar` (0 warnings), `./scripts/dev-run.sh --build-only --adhoc`, `codesign --verify --verbose=2 dist/MacGameBar.app`, and `Info.plist` key verification.

---
*Phase: 05-unified-couch-hub-session-lifecycle-control*
*Completed: 2026-12-03*
