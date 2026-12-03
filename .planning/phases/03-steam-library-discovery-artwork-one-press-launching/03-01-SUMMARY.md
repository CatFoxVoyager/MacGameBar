---
phase: 03-steam-library-discovery-artwork-one-press-launching
plan: "01"
subsystem: steam-core
tags: [swift6, foundation, vdf, acf, steam, artwork, swift-testing]

requires:
  - phase: 02-translucent-game-bar-overlay-gamepad-navigation-input-isolation
    provides: Foundation-only MacGameBarCore module conventions and Swift Testing suite baseline (52 tests across 11 suites)
provides:
  - Reusable GameProvider and SteamLaunching protocols plus GameCatalogItem, GameEcosystem (.steam, .xboxCloud, .xboxRemotePlay), GameArtworkReference, GameLaunchTarget (strict positive appID guard), and LaunchProgressState models
  - Zero-dependency Foundation-only recursive-descent VDFParser handling UTF-8 BOM, CRLF/LF, escapes, // comments outside quotes, unquoted tokens, and 64-level depth cap
  - Multi-volume SteamManifestParser (modern & legacy libraryfolders.vdf, StateFlags bit 4, curated SteamAppFilter, multi-account localconfig.vdf LastPlayed + local launch timestamp merging)
  - Priority-ordered SteamArtworkLocator covering Steam 2024/2025 hashed librarycache subfolders, legacy flat files, local MacGameBar disk cache, and HTTPS Steam CDN fallbacks
  - 17 new Swift Testing unit tests across VDFParserTests, SteamManifestParserTests, and SteamArtworkLocatorTests (69/69 total tests passing across 14 suites on Apple Silicon)
affects: [03-02, 03-03, phase-4-xbox-play, phase-5-unified-couch-hub]

actuals:
  tokens: 17034
  tasks: 2
  commits: 2
plan_head_before: "3ea16a3ca7c270a8090bd72ad984339b770d1da0"
plan_head_after: "2918e2db7e39490224fc6b9209b51d891d09d673"

tech-stack:
  added: []
  patterns:
    - "Foundation-only Sendable Steam domain models & recursive-descent KeyValues parser inside MacGameBarCore"
    - "Strict positive-integer Steam AppID URL guard (GameLaunchTarget.validatedSteamRunGameURL) preventing URL-scheme injection"
    - "Multi-tier local-first artwork resolution (hashed librarycache subfolder -> legacy flat -> local disk cache -> HTTPS Steam CDN)"

key-files:
  created:
    - Packages/MacGameBar/Sources/MacGameBarCore/Models/GameCatalogModels.swift
    - Packages/MacGameBar/Sources/MacGameBarCore/Steam/VDFParser.swift
    - Packages/MacGameBar/Sources/MacGameBarCore/Steam/SteamManifestParser.swift
    - Packages/MacGameBar/Sources/MacGameBarCore/Steam/SteamArtworkLocator.swift
    - Packages/MacGameBar/Tests/MacGameBarCoreTests/VDFParserTests.swift
    - Packages/MacGameBar/Tests/MacGameBarCoreTests/SteamManifestParserTests.swift
    - Packages/MacGameBar/Tests/MacGameBarCoreTests/SteamArtworkLocatorTests.swift
  modified: []

key-decisions:
  - "Preserved unknown backslash escapes in VDFParser quoted strings (e.g. unescaped Windows-style paths) while decoding standard Valve KeyValues escapes (\\\", \\\\, \\n, \\t, \\r) and enforcing a 64-level nesting depth cap"
  - "Prepending defaultSteamRoot in SteamManifestParser.parseLibraryFolders only when absent (case-insensitive normalized path deduplication) preserves libraryfolders.vdf labels/mounted metadata while supporting legacy numeric VDF files"
  - "Ignored non-capsule images (e.g. logo.png) during SteamArtworkLocator modern subfolder scans so unrelated assets cannot shadow valid legacy flat library_600x900/header cover art"

patterns-established:
  - "GameProvider default protocol extension supplies finished AsyncStream and no-op watchers so future Phase 4 Xbox providers conform cleanly"
  - "Isolated FileManager.default.temporaryDirectory fixtures with defer cleanup for deterministic filesystem tests on macOS CLT"

requirements-completed: [STEAM-01, STEAM-02, STEAM-03]

coverage:
  - id: D1
    description: "Zero-dependency Foundation-only VDFParser parses nested KeyValues, quoted/unquoted tokens, escapes, comments vs URLs, UTF-8 BOM, and enforces 64-level nesting depth cap"
    requirement: "STEAM-02"
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/VDFParserTests.swift"
        status: pass
    human_judgment: false
  - id: D2
    description: "SteamManifestParser discovers installed Steam games across internal and external drives (modern & legacy libraryfolders.vdf), filters via StateFlags bit 4 and SteamAppFilter, merges localconfig.vdf LastPlayed + local launch timestamps, and sorts deterministically"
    requirement: "STEAM-02"
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/SteamManifestParserTests.swift"
        status: pass
    human_judgment: false
  - id: D3
    description: "SteamArtworkLocator resolves box art in strict priority order: modern hashed librarycache subfolders, legacy flat files, local disk cache, and HTTPS Steam CDN fallbacks"
    requirement: "STEAM-03"
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/SteamArtworkLocatorTests.swift"
        status: pass
    human_judgment: false
  - id: D4
    description: "GameCatalogModels exposes GameProvider, SteamLaunching, LaunchProgressState, and strict positive-integer steam://rungameid/APP_ID URL validation"
    requirement: "STEAM-01"
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/SteamManifestParserTests.swift#validatesSteamRunGameURLStrictPositiveAppID"
        status: pass
    human_judgment: false

duration: 5min
completed: 2026-12-03
status: complete
---

# Phase 3 Plan 01: Pure-Swift Steam Catalog, VDF/ACF Parsers & Artwork Locator Summary

**Pure-Swift Foundation-only Steam catalog protocols, recursive-descent `VDFParser`, multi-volume `SteamManifestParser` with `SteamAppFilter` and `LastPlayed` sorting, priority-ordered `SteamArtworkLocator`, and 17 new Swift Testing tests passing 69/69 on Apple Silicon.**

## Performance

- **Duration:** 5 min
- **Started:** 2026-12-03T11:12:36Z
- **Completed:** 2026-12-03T11:17:31Z
- **Tasks:** 2
- **Files modified:** 7 (all created)

## Accomplishments
- Implemented reusable cross-ecosystem catalog and launch abstractions in `GameCatalogModels.swift` (`GameEcosystem`, `GameLaunchTarget` with strict `appID > 0` `steam://rungameid/` validation, `GameArtworkReference`, `GameCatalogItem`, `LaunchProgressState`, `GameProvider` with default no-op watcher extension, and `SteamLaunching`).
- Built zero-dependency recursive-descent `VDFParser.swift` over `UnicodeScalar` arrays handling UTF-8 BOM, CRLF/LF line endings, `//` line comments outside quotes without corrupting URLs inside quotes, quoted escape sequences, unquoted tokens, case-insensitive lookups, and a 64-level nesting depth cap (`T-03-01`).
- Built multi-volume `SteamManifestParser.swift` supporting both modern path-based and legacy numeric `libraryfolders.vdf`, `appmanifest_*.acf` (`StateFlags & 4`), curated `SteamAppFilter` (excluding `228980`, Proton builds, Steam Linux Runtimes, SteamVR, soundtracks, dedicated servers, and empty titles), multi-account `userdata/*/config/localconfig.vdf` `LastPlayed` merged with `localLaunchTimestamps`, graceful empty/missing install handling, and deterministic recent-then-alphabetical sorting.
- Built priority-ordered `SteamArtworkLocator.swift` resolving Steam 2024/2025 hashed `appcache/librarycache/<AppID>/<hash>/` subfolders (`library_600x900` > `library_capsule` > `header`), legacy flat `appcache/librarycache/` files, MacGameBar local disk cache, and strict HTTPS Steam CDN fallback URLs.
- Added 3 comprehensive Swift Testing suites (`VDFParserTests`, `SteamManifestParserTests`, `SteamArtworkLocatorTests`) verified live on `ssh macmini` with **69/69 tests across 14 suites** passing in `0.011s` and clean `MacGameBar` product build with 0 warnings under Swift 6.1.2.

## Task Commits

Each task was committed atomically:

1. **Task 1: Implement Pure-Swift GameCatalogModels, VDFParser, SteamManifestParser & SteamArtworkLocator** - `6f9ff38` (feat)
2. **Task 2: Add Swift Testing Suites for VDFParser, SteamManifestParser & SteamArtworkLocator** - `2918e2d` (test)

## Files Created/Modified
- `Packages/MacGameBar/Sources/MacGameBarCore/Models/GameCatalogModels.swift` - Reusable `GameProvider`, `SteamLaunching`, `GameCatalogItem`, `GameEcosystem`, `GameArtworkReference`, `GameLaunchTarget` (positive `appID` validation), and `LaunchProgressState`.
- `Packages/MacGameBar/Sources/MacGameBarCore/Steam/VDFParser.swift` - Pure-Swift Foundation-only recursive-descent Valve KeyValues parser with BOM handling, comment skipping, escapes, case-insensitive lookup helpers, and 64-level depth cap.
- `Packages/MacGameBar/Sources/MacGameBarCore/Steam/SteamManifestParser.swift` - Multi-volume `libraryfolders.vdf`, `appmanifest_*.acf` (`StateFlags` bit 4), `SteamAppFilter`, multi-account `localconfig.vdf` `LastPlayed` merger, and deterministic catalog discovery.
- `Packages/MacGameBar/Sources/MacGameBarCore/Steam/SteamArtworkLocator.swift` - Four-tier priority artwork resolver (hashed subfolders, legacy flat files, local disk cache, HTTPS Steam CDN URLs).
- `Packages/MacGameBar/Tests/MacGameBarCoreTests/VDFParserTests.swift` - 5 Swift Testing cases covering tokenization, escapes, comments vs URLs, UTF-8 BOM, invalid UTF-8, malformed inputs, and 64/65-level nesting boundary.
- `Packages/MacGameBar/Tests/MacGameBarCoreTests/SteamManifestParserTests.swift` - 6 Swift Testing cases covering modern/legacy `libraryfolders.vdf`, external drives, `StateFlags` bit 4, `SteamAppFilter`, multi-account `LastPlayed` + local override sorting, fresh/empty Steam install resilience, and positive `appID` URL validation.
- `Packages/MacGameBar/Tests/MacGameBarCoreTests/SteamArtworkLocatorTests.swift` - 6 Swift Testing cases verifying every artwork precedence tier, non-capsule asset exclusion, CDN fallback URLs, and invalid `appID <= 0` handling.

## Decisions Made
- Preserved unknown backslash escapes in `VDFParser` quoted strings while decoding standard Valve KeyValues escapes (`\"`, `\\`, `\n`, `\t`, `\r`) so hand-edited or legacy paths never silently lose characters.
- Inserted `defaultSteamRoot` at index 0 in `SteamManifestParser.parseLibraryFolders` only when not already present (after case-insensitive normalized path deduplication) so modern `libraryfolders.vdf` entries retain their `label` and `mounted` metadata while legacy numeric files always include the primary Steam root.
- Restricted `SteamArtworkLocator` modern subfolder matching to capsule/header filenames (`library_600x900`, `library_capsule`, `header`) so unrelated assets like `logo.png` do not block fallback to valid legacy flat cover art.

## Deviations from Plan

None - plan executed exactly as written.

## Issues Encountered

None - all targets compiled on the first attempt with zero Swift 6.1.2 warnings and all 69 tests across 14 suites passed live on `ssh macmini`.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness
- Wave 2 (`03-02-PLAN.md`) can now build `ArtworkCacheService` (`ImageIO` downsampling + bounded `NSCache`), `SteamGameProvider` (`DispatchSource` multi-volume watcher), `SteamLauncherService` (`NSWorkspace` + `NSRunningApplication` activation), and `AgentCoordinator` integration directly against these locked `MacGameBarCore` contracts.
- Phase 4 `XboxPlayProvider` and Phase 5 unified library views can adopt `GameProvider` and `GameCatalogItem` without refactoring.

## Self-Check: PASSED

- Verified all 7 created files exist on disk with LF line endings, zero `print()`, and Foundation-only imports in `MacGameBarCore`.
- Verified task commits `6f9ff38` and `2918e2d` are ancestors of `HEAD`.
- Verified `swift test --package-path Packages/MacGameBar` (69/69 tests across 14 suites) and `swift build --package-path Packages/MacGameBar --product MacGameBar` pass with 0 warnings on Apple Silicon `macmini`.

---
*Phase: 03-steam-library-discovery-artwork-one-press-launching*
*Completed: 2026-12-03*
