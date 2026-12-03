---
phase: 03-steam-library-discovery-artwork-one-press-launching
plan: "03"
subsystem: steam-overlay-ui
tags: [swift6, swiftui, macos, steam, artwork, focus-graph, scrollviewreader, codesign]

requires:
  - phase: 03-steam-library-discovery-artwork-one-press-launching
    provides: ArtworkCacheService, SteamGameProvider, SteamLauncherService, non-stealing OverlayPanelController, and AgentCoordinator Steam wiring from 03-02
provides:
  - GameCoverCardView with zero-main-thread-stall async downsampled box art, deterministic FNV-1a typographic fallback tile, Recent badge, and Steam blue CouchFocusRingModifier
  - CompactOverlayView live 3-zone dynamic FocusGraph synchronization (Active Session, Quick Launchers, Steam Library) preserving focus across live watcher/rescan updates
  - Live Steam Big Picture and Installed Steam Games quick-launcher cards, horizontal ScrollViewReader cover-art strip with controller A launch and X rescan, graceful English empty-state card, and cold-start launch progress banner
  - Full Apple Silicon Mac mini verification gate passing plutil -lint, 69/69 Swift Testing tests across 14 suites, MacGameBar product build, ./scripts/dev-run.sh --build-only --adhoc, codesign --verify --verbose=2, and Info.plist checks
affects: [phase-4-xbox-play, phase-5-unified-couch-hub]

actuals:
  tokens: 11425
  tasks: 2
  commits: 2
plan_head_before: "6c462e22f2e7a8777572899bffc4a1c4ecfcb4d0"
plan_head_after: "fe3da458bba39e847a7ad6510318879e10727ed4"

tech-stack:
  added: []
  patterns:
    - "Synchronous NSCache hit check + cancellable .task(id: game.artwork) async loading in GameCoverCardView for flicker-free cover art with zero main-thread disk decoding"
    - "Deterministic UTF-8 FNV-1a palette hash for offline typographic fallback cover tiles so card colors stay stable across process launches"
    - "Dynamic 3-zone FocusGraph synchronization via .onChange(of: coordinator.steamGames) with preservingFocus: true and ScrollViewReader center-anchored focus following"
    - "Centered frosted launch-progress overlay banner above overlay content (below confirmation modals) showing explicit target title and cold-start vs warm-start status"

key-files:
  created:
    - Packages/MacGameBar/Sources/MacGameBarUI/Overlay/GameCoverCardView.swift
  modified:
    - Packages/MacGameBar/Sources/MacGameBarUI/Overlay/CompactOverlayView.swift

key-decisions:
  - "Used a deterministic UTF-8 FNV-1a hash over game.id instead of Swift's randomized String.hashValue so GameCoverCardView typographic fallback tile palettes remain consistent across app launches"
  - "Kept defaultFocusGraph(steamGames: [GameCatalogItem] = []) backward-compatible with zero-arg callers like MacGameBarAppShell while dynamically rebuilding the Steam Library zone on .onAppear and .onChange(of: coordinator.steamGames) with preservingFocus: true"
  - "Rendered explicit targetTitle pill alongside detailMessage and cold-start subtitle inside the launch progress overlay banner so users always confirm the exact target launching (T-03-06)"

patterns-established:
  - "Steam cover-art strips pad scroll content by 10pt vertically and 8pt horizontally so 1.06x CouchFocusRingModifier scale and glow shadow never clip"
  - "Empty library zones always expose a focusable rescan FocusNode (steam.empty-rescan) so gamepad navigation never stalls on fresh installs"

requirements-completed: [STEAM-01, STEAM-02, STEAM-03]

coverage:
  - id: D1
    description: "GameCoverCardView loads downsampled Steam cover art asynchronously via ArtworkCacheService without blocking the main thread, renders a clean 10-foot typographic fallback tile when absent/offline, and displays CouchFocusRingModifier when focused"
    requirement: "STEAM-03"
    verification:
      - kind: build
        ref: "Packages/MacGameBar/Sources/MacGameBarUI/Overlay/GameCoverCardView.swift"
        status: pass
    human_judgment: false
  - id: D2
    description: "CompactOverlayView wires Steam Big Picture launching, live horizontal Steam games strip with ScrollViewReader focus tracking, A launch and X rescan prompts, and focusable English empty state"
    requirement: "STEAM-02"
    verification:
      - kind: build
        ref: "Packages/MacGameBar/Sources/MacGameBarUI/Overlay/CompactOverlayView.swift"
        status: pass
    human_judgment: false
  - id: D3
    description: "CompactOverlayView dynamically synchronizes its 3-zone FocusGraph on steamGames updates with preservingFocus: true and renders a high-contrast cold-start launch progress banner"
    requirement: "STEAM-01"
    verification:
      - kind: integration
        ref: "Packages/MacGameBar/Sources/MacGameBarUI/Overlay/CompactOverlayView.swift"
        status: pass
    human_judgment: false
  - id: D4
    description: "Signed dist/MacGameBar.app passes plutil -lint, all 69 Swift Testing tests across 14 suites, swift build --product MacGameBar, ./scripts/dev-run.sh --build-only --adhoc, codesign --verify --verbose=2, and Info.plist verification on Apple Silicon Mac mini"
    requirement: "STEAM-03"
    verification:
      - kind: integration
        ref: "dist/MacGameBar.app"
        status: pass
    human_judgment: false

duration: 4min
completed: 2026-12-03
status: complete
---

# Phase 3 Plan 03: Steam Cover-Art Card, Compact Overlay Integration & Signed Bundle Verification Summary

**Async downsampled `GameCoverCardView` with deterministic typographic fallback, live 3-zone Steam Big Picture and discovered games strip with `ScrollViewReader` tracking, graceful empty state, cold-start launch progress banner, and full signed `dist/MacGameBar.app` verification on Apple Silicon (`69/69` tests across 14 suites, 0 warnings).**

## Performance

- **Duration:** 4 min
- **Started:** 2026-12-03T11:27:25Z
- **Completed:** 2026-12-03T11:31:09Z
- **Tasks:** 2
- **Files modified:** 2 (1 created, 1 modified)

## Accomplishments
- Built `GameCoverCardView.swift` (`112x158pt` portrait cover card) checking `ArtworkCacheService.cachedImage(for:)` synchronously for flicker-free rendering and loading uncached thumbnails off-main-actor via cancellable `.task(id: game.artwork)`, paired with a dark bottom legibility scrim, deterministic FNV-1a tinted typographic fallback tile (`Steam` badge, `gamecontroller.fill` watermark, crisp bold title), `Recent` indicator badge when focused, and luminous Steam blue `.couchFocusRing` (`D-04`, `D-05`, `STEAM-03`, `T-03-06`).
- Upgraded `CompactOverlayView.swift` with a dynamic 3-zone `FocusGraph` (`Active Session`, `Quick Launchers`, `Steam Library`) keeping zero-arg `defaultFocusGraph(steamGames: = [])` compatibility while synchronizing `.onAppear` and `.onChange(of: coordinator.steamGames)` with `preservingFocus: true` (`D-07`).
- Wired live `Steam Big Picture` (`Ready`/`Not Found` badge, `[A] Launch Big Picture`, `[X] Rescan Steam`) and `Installed Steam Games` (`Scanning...` / count / `Scan` status) cards, 3-zone section tabs with live game count pill, horizontal `ScrollViewReader` Steam Library strip with center-anchored focus tracking, focusable `"No Installed Steam Games Found"` empty-state card (`steam.empty-rescan`), and a centered translucent cold-start launch progress banner displaying explicit target titles (`D-06`, `D-07`, `STEAM-01`, `STEAM-02`, `STEAM-03`, `T-03-06`).
- Verified live on `ssh macmini` (Swift 6.1.2 / `MacOSX15.5.sdk`): `plutil -lint App/Info.plist App/MacGameBar.entitlements` passed, `swift test --package-path Packages/MacGameBar` passed **69/69 tests across 14 suites** in `0.010s`, `swift build --package-path Packages/MacGameBar --product MacGameBar` succeeded with **0 warnings**, `./scripts/dev-run.sh --build-only --adhoc` assembled and signed `dist/MacGameBar.app`, `codesign --verify --verbose=2 dist/MacGameBar.app` passed (`valid on disk`, `satisfies its Designated Requirement`), and `Info.plist` keys `LSUIElement = 1` and `CFBundleIdentifier = com.macgamebar.MacGameBar` were verified (`T-03-03-SC`).

## Task Commits

Each task was committed atomically:

1. **Task 1: Build GameCoverCardView with Async Downsampled Box Art, Typographic Fallback & 10-Foot Focus Ring** - `bf71845` (feat)
2. **Task 2: Upgrade CompactOverlayView with Live Steam Launching, Games Strip, Empty State, Progress Banner & Full Signed Bundle Gate** - `fe3da45` (feat)

## Files Created/Modified
- `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/GameCoverCardView.swift` - 10-foot portrait cover card with synchronous `NSCache` hit path, cancellable `.task(id:)` async downsampled artwork loading, deterministic FNV-1a typographic fallback tile, `Recent` badge, and Steam blue `CouchFocusRingModifier`.
- `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/CompactOverlayView.swift` - Live 3-zone `FocusGraph` (`Active Session`, `Quick Launchers`, `Steam Library`), live Steam Big Picture & Installed Steam Games cards, `ScrollViewReader` cover-art strip, focusable empty-state card (`steam.empty-rescan`), and cold-start launch progress banner.

## Decisions Made
- Used a deterministic UTF-8 FNV-1a fold over `game.id` instead of Swift's per-process randomized `hashValue` so offline typographic cover tile tints stay visually stable across app restarts.
- Preserved zero-argument compatibility on `CompactOverlayView.defaultFocusGraph(steamGames: [GameCatalogItem] = [])` so `MacGameBarAppShell` requires no signature changes while live updates synchronize dynamically via `.onChange(of: coordinator.steamGames)` with `preservingFocus: true`.
- Included an explicit target title pill alongside `detailMessage` and the cold-start/warm-start subtitle inside the launch progress overlay banner so launching targets remain unambiguous from 10 feet away (`T-03-06`).

## Deviations from Plan

None - plan executed exactly as written.

## Issues Encountered

None.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness
- Phase 3 (`STEAM-01`, `STEAM-02`, `STEAM-03`) is implementation-complete and verified end-to-end on Apple Silicon Mac mini.
- Ready for Phase 3 verification / Phase 4 (`Xbox Cloud Gaming & Xbox Remote Play Integration`).

## Self-Check: PASSED

- Verified both created/modified files (`GameCoverCardView.swift`, `CompactOverlayView.swift`) exist on disk with pure LF line endings, zero `@FocusState`, zero `print()`, and zero unguarded macOS 26 SDK symbols.
- Verified task commits `bf71845` and `fe3da45` are ancestors of `HEAD`.
- Verified full `ssh macmini` gate: `plutil -lint`, `swift test` (69/69 tests across 14 suites), `swift build --product MacGameBar` (0 warnings), `./scripts/dev-run.sh --build-only --adhoc`, `codesign --verify --verbose=2 dist/MacGameBar.app`, and `Info.plist` keys (`LSUIElement=1`, `CFBundleIdentifier=com.macgamebar.MacGameBar`).

---
*Phase: 03-steam-library-discovery-artwork-one-press-launching*
*Completed: 2026-12-03*
