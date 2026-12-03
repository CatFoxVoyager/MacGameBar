---
phase: 04-xbox-play-cloud-gaming-remote-play-guide-arbitration
plan: "03"
subsystem: xbox-overlay-and-settings-ui
tags: [swift6, swiftui, xbox, overlay, remote-play-diagnostics, settings, codesign, macmini]

requires:
  - phase: 04-xbox-play-cloud-gaming-remote-play-guide-arbitration
    provides: Pure-Swift XboxPlayModels, XboxBackendSelectionPolicy, GuideArbitrationPolicy (04-01) and macOS Xbox runners, RemotePlayDiagnosticsService, Guide Hint Badge, and AgentCoordinator wiring (04-02)
provides:
  - 10-foot controller-navigable RemotePlayDiagnosticBannerView with dynamic FocusGraph for Local Network denied, console unreachable, and probing/waking states
  - Live one-press Xbox Cloud Gaming and Xbox Remote Play launcher tiles, active Xbox stream status with Guide arbitration reminder, Xbox-specific launch progress banner, and dynamic diagnostic FocusGraph switching in CompactOverlayView
  - Xbox Play settings section in SettingsView with Streaming Backend selector (Auto, Chromium App Mode, Built-in WebKit, Greenlight), live Active Runtime badge, Detected Browsers & Greenlight.app status with Refresh, Guide Hint toggle + Preview Hint Badge, and Local Network diagnostics/Settings shortcut
  - Live-verified signed dist/MacGameBar.app passing plutil -lint, 83/83 Swift Testing tests across 17 suites, swift build, dev-run.sh --build-only --adhoc, codesign --verify, and bundled Info.plist NSLocalNetworkUsageDescription verification on Apple Silicon Mac mini
affects: [phase-5-unified-couch-hub, phase-6-onboarding-release]

actuals:
  tokens: 17905
  tasks: 2
  commits: 2
plan_head_before: "438dd51f61afcdaf85e498a67318bb23a278a4e5"
plan_head_after: "db91815fe5dfcbdfd3deafab72272ba12a0c50af"

tech-stack:
  added: []
  patterns:
    - "Dynamic FocusGraph swap in CompactOverlayView between RemotePlayDiagnosticBannerView.focusGraph(for:) (preservingFocus: false) and defaultFocusGraph(steamGames:) (preservingFocus: true) with zero SwiftUI @FocusState"
    - "Compact runtime pill badge mapping (Edge, Chrome, Brave, Chromium, WebKit, Greenlight) paired with full resolved runtime display name in SettingsView"
    - "Bounded grouped Form window sizing (.frame(minWidth: 460, maxWidth: 460, minHeight: 560, maxHeight: 740)) for scrollable macOS 15.5 Settings presentation"

key-files:
  created:
    - Packages/MacGameBar/Sources/MacGameBarUI/Overlay/RemotePlayDiagnosticBannerView.swift
  modified:
    - Packages/MacGameBar/Sources/MacGameBarUI/Overlay/CompactOverlayView.swift
    - Packages/MacGameBar/Sources/MacGameBarUI/SettingsView.swift

key-decisions:
  - "Synchronized CompactOverlayView FocusGraph across .onAppear, steamGames, remotePlayDiagnosticState, and launchProgress.isLaunching so diagnostic banner presentation and focus trapping remain strictly atomic during Remote Play probe and launch transitions"
  - "Mapped Chromium browser brands to concise pill badges (Edge, Chrome, Brave, Chromium, WebKit, Greenlight) on 2-column CompactOverlayView launcher cards while displaying full runtime names and fallback reasons in SettingsView"
  - "Used minWidth/maxWidth/minHeight/maxHeight frame bounds on SettingsView grouped Form so macOS 15.5 scrolls expanded sections cleanly without clipping"

patterns-established:
  - "Controller-navigable diagnostic overlay sheet pattern (RemotePlayDiagnosticBannerView) backed by FocusNavigationEngine via coordinator.focusedNodeID and couchFocusRing without @FocusState"

requirements-completed: [XBOX-01, XBOX-02, XBOX-03, XBOX-04]

coverage:
  - id: D1
    description: "RemotePlayDiagnosticBannerView renders controller-navigable Xbox Remote Play wake and Local Network Privacy diagnostic states driven strictly by FocusNavigationEngine"
    requirement: "XBOX-02"
    verification:
      - kind: command
        ref: "swift build --package-path Packages/MacGameBar --target MacGameBarUI"
        status: pass
    human_judgment: false
  - id: D2
    description: "CompactOverlayView replaces Phase 2 Xbox placeholders with live one-press Cloud Gaming and Remote Play tiles, active Xbox stream status with Guide arbitration reminder, and Xbox-aware launch progress banner"
    requirement: "XBOX-01"
    verification:
      - kind: command
        ref: "swift build --package-path Packages/MacGameBar --target MacGameBarUI"
        status: pass
    human_judgment: false
  - id: D3
    description: "SettingsView exposes Xbox Play Streaming Backend picker, live Active Runtime and Detected Browsers status, Show Xbox Stream Guide Hint toggle with preview trigger, and Local Network Settings shortcut"
    requirement: "XBOX-03"
    verification:
      - kind: command
        ref: "swift build --package-path Packages/MacGameBar --product MacGameBar"
        status: pass
    human_judgment: false
  - id: D4
    description: "Full live Apple Silicon verification passes plutil -lint, 17 Swift Testing suites (83 tests), swift build, dev-run.sh --build-only --adhoc, codesign --verify --verbose=2, and Info.plist LSUIElement/CFBundleIdentifier/NSLocalNetworkUsageDescription checks"
    requirement: "XBOX-04"
    verification:
      - kind: command
        ref: "plutil -lint && swift test && swift build && ./scripts/dev-run.sh --build-only --adhoc && codesign --verify --verbose=2 dist/MacGameBar.app && defaults read Info.plist"
        status: pass
    human_judgment: false

duration: 4min
completed: 2026-12-03
status: complete
---

# Phase 4 Plan 03: Remote Play Diagnostic Banner, Live Xbox Overlay Tiles, Settings UI & Live Mac mini Bundle Verification Summary

**Shipped controller-navigable `RemotePlayDiagnosticBannerView`, live Xbox Cloud Gaming & Xbox Remote Play launcher tiles with active stream status in `CompactOverlayView`, Xbox Play backend/browser/Guide-hint controls in `SettingsView`, and passed the full signed `dist/MacGameBar.app` verification gate (83/83 tests across 17 suites, `codesign --verify`, and `NSLocalNetworkUsageDescription`) live on Apple Silicon Mac mini.**

## Performance

- **Duration:** 4 min
- **Started:** 2026-12-03T11:59:51Z
- **Completed:** 2026-12-03T12:03:46Z
- **Tasks:** 2
- **Files modified:** 3 (1 created, 2 modified)

## Accomplishments
- Created `RemotePlayDiagnosticBannerView.swift` providing a 10-foot translucent diagnostic modal (`TranslucentSurfaceView(cornerRadius: 20)` + dark scrim) for `.localNetworkDenied`, `.consoleUnreachable`, `.probing`, and `.wakingConsole` with controller-navigable pill buttons (`xbox.diag.settings`, `xbox.diag.retry`, `xbox.diag.launch-anyway`, `xbox.diag.dismiss`) highlighted strictly via `FocusNavigationEngine` (`coordinator.focusedNodeID` + `couchFocusRing`, zero `@FocusState`) (`D-05`, `D-08`, `XBOX-02`).
- Upgraded `CompactOverlayView.swift` to replace all Phase 2 `"(Phase 4)"` placeholders with live **Xbox Cloud Gaming** and **Xbox Remote Play** launcher tiles showing resolved backend badges (`WebKit`, `Edge`, `Chrome`, `Brave`, `Chromium`, `Greenlight`, or `Active`), updated `Active Session` to surface the live Xbox stream title/backend plus the short-Guide vs. hold-Guide arbitration reminder, added Xbox-specific subtitles and emerald accent styling to the launch progress banner, and wired dynamic `FocusGraph` switching for `RemotePlayDiagnosticBannerView` (`D-01`, `D-05`, `D-06`, `D-08`, `XBOX-01`..`XBOX-04`).
- Upgraded `SettingsView.swift` with a dedicated **Xbox Play** section featuring the Streaming Backend picker (`Auto (Recommended)`, `Chromium App Mode`, `Built-in WebKit`, `Greenlight`), live Active Runtime status pill with fallback warning caption, Detected Browsers & `Greenlight.app` readout with `Refresh`, `Show Xbox Stream Guide Hint` toggle with `Preview Hint Badge`, and `Check Local Network` / `Open Local Network Settings…` controls (`D-01`, `D-04`, `D-05`, `D-07`, `D-08`, `XBOX-01`..`XBOX-04`).
- Passed the full live verification gate on `ssh macmini`:
  - `plutil -lint App/Info.plist App/MacGameBar.entitlements`: `OK`
  - `swift test --package-path Packages/MacGameBar`: **83/83 tests across 17 suites passed in 0.010s**
  - `swift build --package-path Packages/MacGameBar --product MacGameBar`: succeeded with 0 warnings
  - `./scripts/dev-run.sh --build-only --adhoc`: assembled and ad-hoc signed `dist/MacGameBar.app`
  - `codesign --verify --verbose=2 dist/MacGameBar.app`: `valid on disk`, `satisfies its Designated Requirement`
  - `dist/MacGameBar.app/Contents/Info.plist`: verified `LSUIElement = 1`, `CFBundleIdentifier = com.macgamebar.MacGameBar`, and `NSLocalNetworkUsageDescription = "MacGameBar uses the local network to discover and wake your home Xbox console for Xbox Remote Play streaming."`

## Task Commits

Each task was committed atomically:

1. **Task 1: Build RemotePlayDiagnosticBannerView & Upgrade CompactOverlayView with Live Xbox Launchers and Diagnostic Focus Graph** - `2e2a6c9` (feat)
2. **Task 2: Add Xbox Play Settings Controls in SettingsView & Execute Full Signed Bundle Gate on ssh macmini** - `db91815` (feat)

## Files Created/Modified
- `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/RemotePlayDiagnosticBannerView.swift` - 10-foot controller-navigable Xbox Remote Play wake and Local Network Privacy diagnostic sheet and `focusGraph(for:)` builder.
- `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/CompactOverlayView.swift` - Live Xbox Cloud Gaming and Xbox Remote Play tiles, active Xbox stream status card, Xbox-aware launch progress banner, and dynamic `FocusGraph` synchronization for the diagnostic banner.
- `Packages/MacGameBar/Sources/MacGameBarUI/SettingsView.swift` - Xbox Play configuration section (Streaming Backend picker, Active Runtime pill, Detected Browsers with Refresh, Guide Hint toggle + preview button, Local Network probe + Settings shortcut) and bounded grouped Form height.

## Decisions Made
- Synchronized `CompactOverlayView`'s `FocusGraph` across `.onAppear`, `steamGames`, `remotePlayDiagnosticState`, and `launchProgress.isLaunching` so focus trapping in `RemotePlayDiagnosticBannerView` always tracks launch/probe transitions atomically.
- Used concise runtime pill badges (`Edge`, `Chrome`, `Brave`, `Chromium`, `WebKit`, `Greenlight`) on the 2-column Compact Overlay launcher cards while surfacing full runtime display names and fallback reasons in `SettingsView`.
- Applied `.frame(minWidth: 460, maxWidth: 460, minHeight: 560, maxHeight: 740)` to `SettingsView` so the expanded grouped `Form` scrolls cleanly on macOS 15.5 without clipping.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Fixed SwiftUI `.frame` overload signature in `SettingsView`**
- **Found during:** Task 2 (`swift test` / `MacGameBarUI` compile on `ssh macmini`)
- **Issue:** SwiftUI does not have a `.frame(width:minHeight:maxHeight:)` overload; mixing fixed `width:` with `minHeight:`/`maxHeight:` triggered `extra argument 'width' in call`.
- **Fix:** Replaced with `.frame(minWidth: 460, maxWidth: 460, minHeight: 560, maxHeight: 740)`.
- **Files modified:** `Packages/MacGameBar/Sources/MacGameBarUI/SettingsView.swift`
- **Commit:** `db91815`

## Issues Encountered

None beyond the Task 2 SwiftUI `.frame` overload fix caught and resolved immediately on `ssh macmini`.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness
- Phase 4 (`Xbox Play — Cloud Gaming, Remote Play & Guide Arbitration`) is complete across all 3 plans (`04-01`, `04-02`, `04-03`) and ready for phase verification and Phase 5 (`Unified Couch Hub & Active Game Session Lifecycle`).

## Self-Check: PASSED

- Verified all 3 files exist on disk with LF line endings, zero `@FocusState`, zero `print()`, zero `"(Phase 4)"` placeholders, and zero unguarded macOS 26 SDK symbols.
- Verified task commits `2e2a6c9` and `db91815` are ancestors of `HEAD` (`commits: 2`).
- Verified live on `ssh macmini`: `plutil -lint`, 83/83 Swift Testing tests across 17 suites, `swift build --product MacGameBar`, `./scripts/dev-run.sh --build-only --adhoc`, `codesign --verify --verbose=2 dist/MacGameBar.app`, and `Info.plist` (`LSUIElement=1`, `CFBundleIdentifier=com.macgamebar.MacGameBar`, non-empty `NSLocalNetworkUsageDescription`).

---
*Phase: 04-xbox-play-cloud-gaming-remote-play-guide-arbitration*
*Completed: 2026-12-03*
