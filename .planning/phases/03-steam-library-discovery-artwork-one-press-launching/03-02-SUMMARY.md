---
phase: 03-steam-library-discovery-artwork-one-press-launching
plan: "02"
subsystem: steam-macos-runtime
tags: [swift6, appkit, imageio, dispatch-source, steam, nscache, nsworkspace, coordinator]

requires:
  - phase: 03-steam-library-discovery-artwork-one-press-launching
    provides: Pure-Swift GameProvider, SteamLaunching, GameCatalogModels, VDFParser, SteamManifestParser, and SteamArtworkLocator contracts from 03-01
provides:
  - ImageIO framework linkage in MacGameBarMacOS target (zero third-party dependencies)
  - Off-main-actor ArtworkCacheService with CGImageSourceCreateThumbnailAtIndex downsampling (max 600px), bounded NSCache (100 images / 50 MB), in-flight request coalescing, and allowlisted HTTPS Steam CDN disk caching
  - Multi-volume SteamGameProvider with 500ms debounced DispatchSource filesystem watchers, guaranteed O_EVTONLY descriptor cleanup, and UserDefaults local launch timestamp persistence
  - Resilient SteamLauncherService supporting com.valvesoftware.steam detection, cold-start progress polling, validated steam://rungameid/APP_ID launching, and modern runningApp.activate()
  - Non-stealing OverlayPanelController.hide(restorePreviousApp:) handoff with 1020x660 clamped compact overlay geometry
  - AgentCoordinator Steam discovery, live watcher subscription, X rescan, and one-press Big Picture and direct game launch wiring
affects: [03-03, phase-4-xbox-play, phase-5-unified-couch-hub]

actuals:
  tokens: 12686
  tasks: 2
  commits: 2
plan_head_before: "ed621ebbf77982f1251c818d8b1c8a3fadcb4349"
plan_head_after: "0629791c0a9f94d35545ac2fe1b3b05dcf95a2a2"

tech-stack:
  added: [ImageIO (Apple first-party system framework)]
  patterns:
    - "Detached utility-priority CGImageSourceCreateThumbnailAtIndex downsampling returning Sendable CGImage to @MainActor for NSImage wrapping and bounded NSCache storage"
    - "Serial utility DispatchQueue + DispatchSourceFileSystemObject watchers with 500ms debounce and guaranteed Darwin.close(fd) cancel handlers"
    - "Generation-tagged async launch progress dispatching to prevent stale progress callbacks from overwriting idle completion state"
    - "Non-stealing overlay dismissal (hide(restorePreviousApp: false)) after Steam activation so previous apps never pull focus back over Steam"

key-files:
  created:
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Steam/ArtworkCacheService.swift
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Steam/SteamGameProvider.swift
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Steam/SteamLauncherService.swift
  modified:
    - Packages/MacGameBar/Package.swift
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Windowing/OverlayPanelController.swift
    - Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift

key-decisions:
  - "Decoded and downsampled artwork inside Task.detached(priority: .utility) returning Sendable CGImage to @MainActor ArtworkCacheService.loadImage(for:) so NSImage never crosses Swift 6 concurrency isolation boundaries while all ImageIO and URLSession work stays strictly off the main actor"
  - "Guarded SteamGameProvider watcher sources, debounce work, and multi-consumer AsyncStream continuations with an internal NSLock so stopWatching() and deinit cancel file-descriptor sources cleanly without DispatchQueue.sync deadlock risk"
  - "Added monotonic launchGeneration gating in AgentCoordinator around SteamLauncherService progress callbacks so late-scheduled MainActor progress updates can never overwrite .idle after launch completion"

patterns-established:
  - "MacGameBarMacOS remains strictly AppKit/Foundation/ImageIO/OSLog with zero SwiftUI imports, zero print() calls, and modern runningApp.activate() exclusively"
  - "OverlayPanelController.hide(restorePreviousApp:) defaults to true for standard dismissal and accepts false for launch handoffs"

requirements-completed: [STEAM-01, STEAM-02, STEAM-03]

coverage:
  - id: D1
    description: "ArtworkCacheService downsamples artwork off-main-actor via ImageIO capped at 600px, caches in bounded NSCache (100 images / 50 MB), and validates allowlisted HTTPS Steam CDN payloads <= 5 MB before atomic disk persistence"
    requirement: "STEAM-03"
    verification:
      - kind: build
        ref: "Packages/MacGameBar/Sources/MacGameBarMacOS/Steam/ArtworkCacheService.swift"
        status: pass
    human_judgment: false
  - id: D2
    description: "SteamGameProvider discovers multi-volume Steam libraries off-main-actor, watches steamapps or fallback parent folders with 500ms debounced DispatchSource watchers closing O_EVTONLY descriptors on cancel, and persists local launch timestamps"
    requirement: "STEAM-02"
    verification:
      - kind: build
        ref: "Packages/MacGameBar/Sources/MacGameBarMacOS/Steam/SteamGameProvider.swift"
        status: pass
    human_judgment: false
  - id: D3
    description: "SteamLauncherService launches/foregrounds Steam Big Picture with cold-start progress polling and launches validated steam://rungameid/APP_ID games using modern runningApp.activate()"
    requirement: "STEAM-01"
    verification:
      - kind: build
        ref: "Packages/MacGameBar/Sources/MacGameBarMacOS/Steam/SteamLauncherService.swift"
        status: pass
    human_judgment: false
  - id: D4
    description: "OverlayPanelController preserves Steam foreground focus via hide(restorePreviousApp: false) and AgentCoordinator wires Steam discovery, rescan, and one-press launch actions across all 69/69 passing tests and clean MacGameBar product build"
    requirement: "STEAM-03"
    verification:
      - kind: integration
        ref: "Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift"
        status: pass
    human_judgment: false

duration: 5min
completed: 2026-12-03
status: complete
---

# Phase 3 Plan 02: macOS Steam Runtime Services, Focus Handoff & Coordinator Wiring Summary

**Off-main-actor `ImageIO` `ArtworkCacheService`, multi-volume `DispatchSource` `SteamGameProvider`, resilient `SteamLauncherService`, non-stealing `OverlayPanelController.hide(restorePreviousApp:)`, and full `AgentCoordinator` Steam discovery & launching verified live on Apple Silicon (`69/69` tests passing, 0 warnings).**

## Performance

- **Duration:** 5 min
- **Started:** 2026-12-03T11:19:44Z
- **Completed:** 2026-12-03T11:24:59Z
- **Tasks:** 2
- **Files modified:** 6 (3 created, 3 modified)

## Accomplishments
- Linked Apple's first-party `ImageIO` framework in `Packages/MacGameBar/Package.swift` for `MacGameBarMacOS` with zero third-party dependencies (`T-03-02-SC`).
- Implemented `ArtworkCacheService.swift` performing off-main-actor `CGImageSourceCreateThumbnailAtIndex` downsampling capped at `600px` (`kCGImageSourceShouldCache: false` on source creation), bounded `NSCache` (`100` images / `50 MB`), in-flight task coalescing per `cacheKey`, and hardened lazy HTTPS CDN fetching (`shared.fastly.steamstatic.com` allowlist, HTTP `200`, `<= 5 MB`, validated decode before atomic write to `~/Library/Caches/com.macgamebar.MacGameBar/artwork/<AppID>.jpg`) (`D-04`, `D-05`, `T-03-03`).
- Implemented `SteamGameProvider.swift` running `SteamManifestParser.discoverInstalledGames` off `@MainActor`, persisting local launch timestamps in `UserDefaults`, watching existing `steamapps` folders across internal and external drives (falling back cleanly to `~/Library/Application Support/Steam` or `~/Library/Application Support` on fresh installs) with `500ms` debounced `DispatchSourceFileSystemObject` watchers that always execute `Darwin.close(fileDescriptor)` on cancel (`D-01`..`D-03`, `D-07`, `T-03-05`).
- Implemented `SteamLauncherService.swift` detecting `com.valvesoftware.steam` / `/Applications/Steam.app`, handling warm and cold-start `steam://open/bigpicture` activation with progress polling up to 12s, and launching direct games strictly via `GameLaunchTarget.validatedSteamRunGameURL(appID:)` using modern `runningApp.activate()` exclusively (`D-06`, `STEAM-01`, `STEAM-03`, `T-03-04`).
- Updated `OverlayPanelController.swift` with `compactTargetSize = 1020x660` (clamped to `visibleFrame`) and `hide(restorePreviousApp: Bool = true)` so Steam launches dismiss cleanly without restoring the previous frontmost app over Steam (`D-06`).
- Wired `SteamGameProvider`, `SteamLauncherService`, and `ArtworkCacheService` into `AgentCoordinator.swift` with optional DI parameters, observable `steamGames`, `isScanningSteamLibrary`, `isSteamInstalled`, `launchProgress`, and `artworkCache`, live watcher subscription, startup/summon/`X`-button rescans, immediate local launch recency promotion, and one-press `launcher.steam-big-picture` and `steam.game.<AppID>` activation handlers.
- Verified live on `ssh macmini` (Swift 6.1.2 / `MacOSX15.5.sdk`): `swift test --package-path Packages/MacGameBar` passed **69/69 tests across 14 suites** in `0.010s`, and `swift build --package-path Packages/MacGameBar --product MacGameBar` succeeded with **0 warnings**.

## Task Commits

Each task was committed atomically:

1. **Task 1: Implement ArtworkCacheService, SteamGameProvider & SteamLauncherService in MacGameBarMacOS** - `b146359` (feat)
2. **Task 2: Update OverlayPanelController Focus Handoff & Wire Steam Discovery and Launching into AgentCoordinator** - `0629791` (feat)

## Files Created/Modified
- `Packages/MacGameBar/Package.swift` - Added `.linkedFramework("ImageIO")` to `MacGameBarMacOS`.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Steam/ArtworkCacheService.swift` - Off-main-actor `ImageIO` thumbnail downsampling (max 600px), bounded `NSCache` (100 images / 50 MB), in-flight coalescing, and allowlisted HTTPS Steam CDN disk caching.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Steam/SteamGameProvider.swift` - Multi-volume `GameProvider` with `500ms` debounced `DispatchSource` directory watchers, safe `O_EVTONLY` descriptor cleanup, and `UserDefaults` local launch timestamp persistence.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Steam/SteamLauncherService.swift` - `SteamLaunching` service for warm/cold Steam Big Picture activation and validated `steam://rungameid/<AppID>` launching using modern `runningApp.activate()`.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Windowing/OverlayPanelController.swift` - Updated compact size to `1020x660` (clamped) and added `hide(restorePreviousApp: Bool = true)` to suppress previous app restoration after Steam launches.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift` - Integrated Steam discovery, live watching, artwork caching, immediate Recent re-sorting, launch progress tracking, and controller activation dispatch.

## Decisions Made
- Returned `Sendable` `CGImage?` from `ArtworkCacheService`'s detached utility worker to `@MainActor loadImage(for:)` before constructing `NSImage` and inserting into `NSCache`, avoiding Swift 6 non-Sendable boundary warnings while keeping all disk I/O, `ImageIO` decoding, and network requests off `@MainActor`.
- Protected `SteamGameProvider` watcher sources, debounce items, and multi-consumer `AsyncStream` continuations with an internal `NSLock` so `stopWatching()` and `deinit` close file descriptors deterministically without risking queue deadlock.
- Added a monotonic `launchGeneration` counter in `AgentCoordinator` so asynchronous `progressHandler` callbacks dispatched to `@MainActor` cannot overwrite `.idle` after `launchBigPicture` or `launchGame` completes.

## Deviations from Plan

None - plan executed exactly as written.

## Issues Encountered

- During Task 1 initial compilation on `ssh macmini`, Swift 6.1.2 flagged `NSLock.lock()`/`unlock()` directly inside `async func loadImage(for:)` in `ArtworkCacheService.swift`; extracted a synchronous `storeInMemoryCache(_:forKey:cost:)` helper, after which `MacGameBarMacOS`, `MacGameBar`, and all 69 Swift Testing tests built and passed with 0 warnings.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness
- Wave 3 (`03-03-PLAN.md`) can now build `SteamGameArtworkView` and extend `CompactOverlayView` directly against `AgentCoordinator.steamGames`, `isScanningSteamLibrary`, `isSteamInstalled`, `launchProgress`, `artworkCache`, and the wired `launcher.steam-big-picture` / `steam.game.<AppID>` / `steam.empty-rescan` focus nodes.

## Self-Check: PASSED

- Verified all 6 created/modified files exist on disk with pure LF line endings, zero `print()`, zero `activateIgnoringOtherApps`, and zero `SwiftUI` imports in `MacGameBarMacOS`.
- Verified task commits `b146359` and `0629791` are ancestors of `HEAD`.
- Verified `swift test --package-path Packages/MacGameBar` (69/69 tests across 14 suites) and `swift build --package-path Packages/MacGameBar --product MacGameBar` pass with 0 warnings on Apple Silicon `macmini`.

---
*Phase: 03-steam-library-discovery-artwork-one-press-launching*
*Completed: 2026-12-03*
