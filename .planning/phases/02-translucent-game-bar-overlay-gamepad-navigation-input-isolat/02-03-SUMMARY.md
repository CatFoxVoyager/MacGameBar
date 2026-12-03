---
phase: 02-translucent-game-bar-overlay-gamepad-navigation-input-isolat
plan: "03"
subsystem: overlay-ui-and-app-shell
tags: [swift6, swiftui, appkit, nshostingview, translucent-overlay, 10-foot-ui, xbox-glyphs, codesign]

requires:
  - phase: 02-translucent-game-bar-overlay-gamepad-navigation-input-isolat
    plan: "02"
    provides: GameOverlayPanel, OverlayPanelController, FeedbackService, active-only navigation streaming, AgentCoordinator overlay state & hooks
provides:
  - TranslucentSurfaceView wrapping NSVisualEffectView(material: .hudWindow, blendingMode: .behindWindow, state: .active) with rounded continuous corner mask and single abstraction seam for future macOS 26 Liquid Glass adoption
  - CouchFocusRingModifier (106% scale, 2.5pt bright accent border, inner highlight, ambient glow) driven strictly by FocusNavigationEngine without SwiftUI @FocusState
  - Persistent XboxGlyphPromptBar and reusable XboxGlyphBadge with high-contrast color-coded A/B/X/Y circles and metallic LB/RB/D-Pad/LS capsules
  - Focus-trapped OverlayConfirmationModalView rendered inside the auxiliary panel with Cancel default focus, [B]/[A] glyphs, and prior-focus restoration
  - 10-foot CompactOverlayView with header telemetry, gated TimelineView clock (active only while visible), LB/RB section strip, Active Session horizontal strip, 2x2 Quick Launchers grid, status banner, and deterministic FocusGraph
  - MacGameBarAppDelegate overlay wiring via NSHostingView(sizingOptions: []) with upfront defaultFocusGraph registration, MenuBarPopoverView Show/Hide Game Bar Overlay quick action, and SettingsView Overlay & Feedback toggles
  - Verified ad-hoc signed dist/MacGameBar.app bundle on Apple Silicon (plutil -lint, 11 Swift Testing suites / 52 tests, swift build, dev-run.sh, codesign --verify, LSUIElement=1, CFBundleIdentifier)
affects:
  - 03-steam-library-discovery-direct-game-launching
  - 04-xbox-play-integration-cloud-gaming-remote-play
  - 05-expandable-10-foot-hub-cross-ecosystem-session-management
  - 06-first-run-onboarding-sparkle-updates-dmg-distribution

actuals:
  tokens: 11311
  tasks: 2
  commits: 2
plan_head_before: 2f7cc43975d5e0f7d0a7c303df6d53092c422f5c
plan_head_after: a952f33b3c0f10e6709512f32a3f567a853fba55

tech-stack:
  added: []
  patterns:
    - "Single TranslucentSurfaceView NSViewRepresentable seam wrapping NSVisualEffectView(.hudWindow, .behindWindow, .active) for MacOSX15.5.sdk compatibility"
    - "NSHostingView with sizingOptions = [] inside borderless NSPanel to prevent Auto Layout resize jitter"
    - "100% FocusNavigationEngine-driven CouchFocusRingModifier (106% scale, accent border + glow) with zero SwiftUI @FocusState"
    - "Visibility-gated TimelineView clock in CompactOverlayView so zero periodic frames tick while panel is ordered out"
    - "Reusable XboxGlyphBadge shared across XboxGlyphPromptBar, section tabs, cards, and OverlayConfirmationModalView"

key-files:
  created:
    - Packages/MacGameBar/Sources/MacGameBarUI/Overlay/TranslucentSurfaceView.swift
    - Packages/MacGameBar/Sources/MacGameBarUI/Overlay/FocusRingModifier.swift
    - Packages/MacGameBar/Sources/MacGameBarUI/Overlay/XboxGlyphPromptBar.swift
    - Packages/MacGameBar/Sources/MacGameBarUI/Overlay/OverlayConfirmationModalView.swift
    - Packages/MacGameBar/Sources/MacGameBarUI/Overlay/CompactOverlayView.swift
  modified:
    - Packages/MacGameBar/Sources/MacGameBarUI/MacGameBarAppShell.swift
    - Packages/MacGameBar/Sources/MacGameBarUI/MenuBarPopoverView.swift
    - Packages/MacGameBar/Sources/MacGameBarUI/SettingsView.swift

key-decisions:
  - "Exported reusable XboxGlyphBadge alongside XboxGlyphPromptBar so A/B/X/Y/LB/RB/D-Pad pills stay visually identical across the bottom dock, LB/RB section header strip, and focus-trapped confirmation modal"
  - "Pre-registered CompactOverlayView.defaultFocusGraph() inside MacGameBarAppDelegate.applicationDidFinishLaunching before coordinator.start() so the very first controller-triggered summon lands deterministically on the first tile even before any popover interaction"
  - "Gated CompactOverlayView header TimelineView(.periodic(by: 30)) strictly behind coordinator.isOverlayVisible so hidden overlay state triggers zero SwiftUI clock updates over Metal games"

patterns-established:
  - "All overlay SwiftUI copy uses English LocalizedStringKey strings ready for future localization without refactoring"
  - "Quick Launcher cards in CompactOverlayView bind directly to stable FocusNodeIDs (launcher.xbox-cloud, launcher.xbox-remote, launcher.steam-big-picture, launcher.steam-library) that Phases 3 and 4 wire to live Steam and Xbox Play runners"

requirements-completed:
  - INPUT-03
  - INPUT-04
  - UI-01
  - UI-04

coverage:
  - id: D1
    description: "TranslucentSurfaceView renders NSVisualEffectView(.hudWindow, .behindWindow, .active) cleanly under Swift 6.1.2 / MacOSX15.5.sdk with zero unguarded macOS 26 symbols"
    requirement: UI-01
    verification:
      - kind: build
        ref: "ssh macmini: swift build --package-path Packages/MacGameBar --target MacGameBarUI"
        status: pass
    human_judgment: false
  - id: D2
    description: "CompactOverlayView, CouchFocusRingModifier, and OverlayConfirmationModalView deliver 10-foot 106% accent focus rings and strict modal focus trapping driven solely by FocusNavigationEngine"
    requirement: INPUT-03
    verification:
      - kind: unit
        ref: "ssh macmini: swift test --package-path Packages/MacGameBar (11 suites, 52/52 tests passed)"
        status: pass
      - kind: build
        ref: "ssh macmini: swift build --package-path Packages/MacGameBar --product MacGameBar"
        status: pass
    human_judgment: false
  - id: D3
    description: "MacGameBarAppDelegate wires CompactOverlayView via NSHostingView(sizingOptions: []) with zero idle clock ticks and verified signed dist/MacGameBar.app bundle"
    requirement: INPUT-04
    verification:
      - kind: build
        ref: "ssh macmini: ./scripts/dev-run.sh --build-only --adhoc && codesign --verify --verbose=2 dist/MacGameBar.app"
        status: pass
    human_judgment: false
  - id: D4
    description: "XboxGlyphPromptBar renders persistent high-contrast Xbox glyph prompts and SettingsView/MenuBarPopoverView expose audio, haptics, elevated level, and Show/Hide overlay controls"
    requirement: UI-04
    verification:
      - kind: build
        ref: "ssh macmini: swift build --package-path Packages/MacGameBar --product MacGameBar && plutil -lint App/Info.plist App/MacGameBar.entitlements"
        status: pass
    human_judgment: false

duration: 4min
completed: 2026-12-03
status: complete
---

# Phase 2 Plan 03: 10-Foot Translucent Compact Overlay UI, App Shell Wiring & Signed Bundle Verification Summary

**10-foot dark translucent `CompactOverlayView` with `NSVisualEffectView(.hudWindow)`, 106% accent focus rings, persistent `XboxGlyphPromptBar`, focus-trapped confirmation modal, `NSHostingView(sizingOptions: [])` app-shell wiring, popover/settings controls, and signed `dist/MacGameBar.app` verified live on Apple Silicon**

## Performance

- **Duration:** 4 min
- **Started:** 2026-12-03T10:53:31Z
- **Completed:** 2026-12-03T10:57:17Z
- **Tasks:** 2
- **Files modified:** 8

## Accomplishments
- Implemented `TranslucentSurfaceView` (`NSViewRepresentable` wrapping `NSVisualEffectView` with `.hudWindow`, `.behindWindow`, `.active`, continuous 24pt corner radius) as a clean single surface seam compatible with Swift 6.1.2 / `MacOSX15.5.sdk`.
- Implemented `CouchFocusRingModifier` (`1.06` scale, 2.5pt bright accent border, 1pt inner highlight, 14pt ambient glow, spring animation) driven exclusively by `FocusNavigationEngine` via `coordinator.focusedNodeID` with zero SwiftUI `@FocusState`.
- Implemented `XboxGlyphPromptBar` and reusable `XboxGlyphBadge` rendering color-coded circular face buttons (`A` `#22C55E`, `B` `#EF4444`, `X` `#3B82F6`, `Y` `#F59E0B`) and metallic capsule badges (`LB`, `RB`, `D-Pad`, `LS`) with English `LocalizedStringKey` labels.
- Implemented `OverlayConfirmationModalView` rendered inside the auxiliary panel over a dimmed scrim with Cancel default focus, `[B]`/`[A]` glyph hints, destructive styling support, and exact prior-focus restoration.
- Implemented `CompactOverlayView` with brand/mode/controller telemetry header, visibility-gated `TimelineView` clock, `LB`/`RB` section strip, Active Session strip (`action.test-modal` + `action.close`), 2x2 Quick Launchers grid (`Xbox Cloud Gaming`, `Xbox Remote Play`, `Steam Big Picture`, `Installed Steam Games`), inline status banner, persistent bottom `XboxGlyphPromptBar`, and deterministic `defaultFocusGraph()`.
- Wired `CompactOverlayView` into `MacGameBarAppDelegate.applicationDidFinishLaunching` via `NSHostingView(sizingOptions: [])` and pre-registered `defaultFocusGraph()` before `coordinator.start()`, added the prominent `"Show Game Bar Overlay"` / `"Hide Game Bar Overlay"` quick action to `MenuBarPopoverView`, and added the `"Overlay & Feedback"` section (`UI Focus Sound`, `Controller Haptics`, `Elevated Overlay Level (.screenSaver)`) to `SettingsView`.
- Passed the full remote verification gate on `ssh macmini`: `plutil -lint`, all 11 Swift Testing suites (52/52 tests passed), `swift build --product MacGameBar`, `./scripts/dev-run.sh --build-only --adhoc`, `codesign --verify --verbose=2 dist/MacGameBar.app`, and `Info.plist` checks (`LSUIElement=1`, `CFBundleIdentifier=com.macgamebar.MacGameBar`).

## Task Commits

Each task was committed atomically:

1. **Task 1: Build Translucent Surface, 10-Foot Focus Rings, Xbox Glyph Bar, Modal Sheet & CompactOverlayView** - `ab3833e` (feat)
2. **Task 2: Wire Overlay into MacGameBarAppShell, Add Popover & Settings Controls & Run Full Signed Bundle Gate** - `a952f33` (feat)

## Files Created/Modified
- `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/TranslucentSurfaceView.swift` - `NSViewRepresentable` wrapping `NSVisualEffectView(.hudWindow, .behindWindow, .active)` with continuous rounded mask.
- `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/FocusRingModifier.swift` - `CouchFocusRingModifier` and `View.couchFocusRing(...)` applying 106% scale, accent stroke, inner highlight, and glow driven by `FocusNavigationEngine`.
- `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/XboxGlyphPromptBar.swift` - Persistent bottom `XboxGlyphPromptBar` and reusable `XboxGlyphBadge` with high-contrast Xbox pills.
- `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/OverlayConfirmationModalView.swift` - Focus-trapped 10-foot confirmation modal card rendered inside the auxiliary panel with Cancel default focus.
- `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/CompactOverlayView.swift` - 10-foot Compact Game Bar shell with header telemetry, gated clock, `LB`/`RB` sections, Active Session + 2x2 Quick Launchers, modal overlay, and `defaultFocusGraph()`.
- `Packages/MacGameBar/Sources/MacGameBarUI/MacGameBarAppShell.swift` - Configures `OverlayPanelController` content via `NSHostingView(sizingOptions: [])` and pre-registers `CompactOverlayView.defaultFocusGraph()`.
- `Packages/MacGameBar/Sources/MacGameBarUI/MenuBarPopoverView.swift` - Adds prominent `"Show Game Bar Overlay"` / `"Hide Game Bar Overlay"` quick-action button.
- `Packages/MacGameBar/Sources/MacGameBarUI/SettingsView.swift` - Adds `"Overlay & Feedback"` section with `UI Focus Sound`, `Controller Haptics`, and `Elevated Overlay Level (.screenSaver)` toggles.

## Decisions Made
- Exported `XboxGlyphBadge` alongside `XboxGlyphPromptBar` so button pills stay visually consistent across the persistent bottom dock, `LB`/`RB` section strip, card hints, and confirmation modal.
- Pre-registered `CompactOverlayView.defaultFocusGraph()` in `MacGameBarAppDelegate.applicationDidFinishLaunching` prior to `coordinator.start()` so controller-triggered summons work cleanly even before the popover is ever opened.
- Gated the header `TimelineView` clock strictly on `coordinator.isOverlayVisible` so hidden overlay state produces zero periodic UI updates over full-screen games.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Replaced mixed `.frame(width:minHeight:)` call with valid SwiftUI `.frame(minWidth:maxWidth:minHeight:)` overload**
- **Found during:** Task 1 (`CompactOverlayView.swift` first remote compile on `ssh macmini`)
- **Issue:** SwiftUI does not allow mixing fixed `width:` and flexible `minHeight:` in a single `.frame` call.
- **Fix:** Updated the Close Overlay card frame modifier to `.frame(minWidth: 232, maxWidth: 232, minHeight: 84, alignment: .leading)`.
- **Files modified:** `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/CompactOverlayView.swift`
- **Commit:** `ab3833e`

## Issues Encountered

None — after fixing the single `.frame` overload, `MacGameBarUI`, `MacGameBar`, all 52 Swift Testing tests, and the ad-hoc signed `dist/MacGameBar.app` bundle built and verified cleanly on `ssh macmini`.

## User Setup Required

None - no external service configuration required. Physical Apple Silicon full-screen Space/Metal scanout and Bluetooth haptics verification remain documented for Phase 2 on-device UAT (`02-UAT.md`).

## Next Phase Readiness
- Phase 2 implementation is complete across all 3 plans (`02-01`, `02-02`, `02-03`): pure-Swift `FocusNavigationEngine` & `AppStateMachine`, auxiliary activating `GameOverlayPanel` & `OverlayPanelController`, active-only `GCController` navigation streaming, `FeedbackService`, and 10-foot `CompactOverlayView` wired into the signed `MacGameBar.app` agent.
- Ready for Phase 2 verification / UAT and subsequent Phase 3 Steam library discovery & launching wiring into `CompactOverlayView`'s Quick Launchers.

## Self-Check: PASSED

- All 8 created/modified Swift files verified present on disk with LF line endings and zero forbidden patterns (`@FocusState`, `NSGlassEffectView`, `.glassEffect`, `print(`, `activateIgnoringOtherApps`, `TODO`, `FIXME`).
- Commits `ab3833e` and `a952f33` verified as ancestors of `HEAD` (`a952f33b3c0f10e6709512f32a3f567a853fba55`).
- Live verification on `ssh macmini` passed: `plutil -lint` (OK), `swift test` (11 suites / 52 tests passed), `swift build --product MacGameBar` (0 errors, 0 warnings), `./scripts/dev-run.sh --build-only --adhoc` (built & signed), `codesign --verify --verbose=2 dist/MacGameBar.app` (`valid on disk`, `satisfies its Designated Requirement`), `LSUIElement=1`, `CFBundleIdentifier=com.macgamebar.MacGameBar`.

---
*Phase: 02-translucent-game-bar-overlay-gamepad-navigation-input-isolat*
*Completed: 2026-12-03*
