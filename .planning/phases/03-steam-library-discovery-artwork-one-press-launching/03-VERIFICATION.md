---
phase: 03-steam-library-discovery-artwork-one-press-launching
verified: 2026-12-03T11:34:56Z
status: human_needed
score: 13/16 must-haves verified
covered_files:
  - ".planning/phases/03-steam-library-discovery-artwork-one-press-launching/03-01-PLAN.md"
  - ".planning/phases/03-steam-library-discovery-artwork-one-press-launching/03-01-SUMMARY.md"
  - ".planning/phases/03-steam-library-discovery-artwork-one-press-launching/03-02-PLAN.md"
  - ".planning/phases/03-steam-library-discovery-artwork-one-press-launching/03-02-SUMMARY.md"
  - ".planning/phases/03-steam-library-discovery-artwork-one-press-launching/03-03-PLAN.md"
  - ".planning/phases/03-steam-library-discovery-artwork-one-press-launching/03-03-SUMMARY.md"
  - "Packages/MacGameBar/Package.swift"
  - "Packages/MacGameBar/Sources/MacGameBarCore/Models/GameCatalogModels.swift"
  - "Packages/MacGameBar/Sources/MacGameBarCore/Steam/SteamArtworkLocator.swift"
  - "Packages/MacGameBar/Sources/MacGameBarCore/Steam/SteamManifestParser.swift"
  - "Packages/MacGameBar/Sources/MacGameBarCore/Steam/VDFParser.swift"
  - "Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift"
  - "Packages/MacGameBar/Sources/MacGameBarMacOS/Steam/ArtworkCacheService.swift"
  - "Packages/MacGameBar/Sources/MacGameBarMacOS/Steam/SteamGameProvider.swift"
  - "Packages/MacGameBar/Sources/MacGameBarMacOS/Steam/SteamLauncherService.swift"
  - "Packages/MacGameBar/Sources/MacGameBarMacOS/Windowing/OverlayPanelController.swift"
  - "Packages/MacGameBar/Sources/MacGameBarUI/Overlay/CompactOverlayView.swift"
  - "Packages/MacGameBar/Sources/MacGameBarUI/Overlay/GameCoverCardView.swift"
  - "Packages/MacGameBar/Tests/MacGameBarCoreTests/SteamArtworkLocatorTests.swift"
  - "Packages/MacGameBar/Tests/MacGameBarCoreTests/SteamManifestParserTests.swift"
  - "Packages/MacGameBar/Tests/MacGameBarCoreTests/VDFParserTests.swift"
covered_digest: "v4:sha256:d18fda20561007b519fe8bf9ab826ecee3b118293c6ab511289590b267cd58dc"
behavior_unverified: 3
overrides_applied: 0
behavior_unverified_items:
  - truth: "SC-1 (Physical macOS Steam Big Picture): User launches Steam Big Picture from cold start or foregrounds an existing Big Picture window in a single controller press, seeing a clear progress banner during Steam cold starts and clean foreground handoff"
    test: "On the Apple Silicon Mac mini with Steam quit and then already running, summon MacGameBar via controller, focus Steam Big Picture, and press A once (03-UAT.md Test #1)"
    expected: "Cold-start displays 'Starting Steam Big Picture...' overlay banner, opens steam://open/bigpicture, foregrounds Steam cleanly without prior app stealing focus back on dismiss; warm path foregrounds Big Picture immediately"
    why_human: "Requires physical macOS WindowServer, live /Applications/Steam.app process lifecycle, and signed-in Steam Big Picture UI observation (tracked as [pending] in 03-UAT.md)"
  - truth: "SC-2 (Physical macOS Multi-Drive Discovery & Empty State): User sees graceful empty-state guidance on fresh Steam installs and automatically discovered, filtered, recently-sorted Steam games across internal/external drives on a signed-in Steam installation"
    test: "Verify empty-state card on fresh Steam install, then sign into Steam, install games (internal and/or external drive), and observe DispatchSource watcher / X rescan discovery and recent sorting (03-UAT.md Test #2)"
    expected: "Focusable 'No Installed Steam Games Found' card renders cleanly when empty; installed titles appear automatically without non-game tools/redistributables and sort by recent play/launch timestamps"
    why_human: "Live Steam installation on macmini currently has zero installed appmanifest_*.acf games; requires signed-in Steam account and live installed Steam library (tracked as [pending] in 03-UAT.md)"
  - truth: "SC-3 (Physical macOS Live Box Art & One-Press Game Launch): User sees local/cached Steam box art (with offline typographic fallback) scrolling smoothly at 10-foot scale and launches any installed game directly via steam://rungameid/<AppID> in one controller press"
    test: "Browse discovered Steam games in CompactOverlayView with an Xbox controller, verify local/CDN box art and offline typographic fallback, and press A once to launch a game (03-UAT.md Test #3)"
    expected: "Downsampled cover art renders smoothly with unclipped Steam-blue focus rings and ScrollViewReader tracking; pressing A launches steam://rungameid/<AppID>, promotes game to Recent, and hands foreground focus cleanly to the game"
    why_human: "Requires live signed-in Steam installation with installed games, real Steam librarycache/CDN assets, and end-to-end steam://rungameid/ launch verification (tracked as [pending] in 03-UAT.md)"
human_verification:
  - test: "Cold-Start & Warm Steam Big Picture One-Press Launch & Foreground Handoff (03-UAT.md #1, STEAM-01, D-06)"
    expected: "Pressing A once on Steam Big Picture shows the cold-start progress banner when Steam is closed, launches/foregrounds Steam Big Picture without prior app reclaiming focus on overlay dismiss, and immediately foregrounds Big Picture when Steam is already running."
    why_human: "Requires live macOS /Applications/Steam.app process cold-start and foreground window handoff observation."
  - test: "Multi-Drive Steam Discovery, Live Watcher/Rescan, Empty State & Recent Sorting (03-UAT.md #2, STEAM-02, D-01, D-02, D-07)"
    expected: "Empty Steam install shows focusable empty-state rescan card; signed-in Steam with installed internal/external games auto-discovers via DispatchSource or X rescan, filters tools/redistributables, and sorts recent games first."
    why_human: "Current macmini Steam install has no signed-in games installed; requires physical signed-in Steam library test."
  - test: "Live Steam Box Art Rendering, Offline Typographic Fallback & One-Press Game Launch (03-UAT.md #3, STEAM-03, D-04, D-05, D-06)"
    expected: "Cover art loads smoothly off-main-actor from librarycache or CDN cache (typographic fallback when offline), scrolls cleanly with ScrollViewReader, and launches any selected game in one A press via steam://rungameid/<AppID>."
    why_human: "Requires signed-in Steam client with installed titles and physical 10-foot visual + live game launch confirmation."
---

# Phase 3: Steam Library Discovery, Artwork & One-Press Launching Verification Report

**Phase Goal:** Users can browse their automatically discovered local Steam games with box art and launch Steam Big Picture or any installed Steam title with a single controller press.
**Verified:** 2026-12-03T11:34:56Z
**Status:** `human_needed` *(0 code, build, test, wiring, or security gaps; all 13 automated truths and 69/69 Swift Testing unit tests across 14 suites passed live on Apple Silicon `macmini`; 3 physical signed-in macOS Steam Big Picture / live installed library / box-art & `steam://rungameid/` interactive checks remain `[pending]` in `03-UAT.md`)*
**Re-verification:** No — initial verification

## Goal Achievement

### Observable Truths

| # | Truth | Status | Evidence |
|---|-------|--------|----------|
| 1 | `VDFParser` parses Valve KeyValues files in pure Foundation-only Swift with nested sections, quoted and unquoted keys/values, escaped quotes/backslashes, `//` comments outside quotes (preserving URLs inside quotes), UTF-8 BOM handling, and a 64-level nesting depth cap | ✓ VERIFIED | Inspected `VDFParser.swift` lines 1–261; all 5 tests in `VDFParserTests` passed live on `macmini` including 64/65-level depth boundary and `https://`/`steam://` inside quoted values. |
| 2 | `SteamManifestParser` discovers installed Steam games across internal and external drives from modern path-based and legacy numeric `libraryfolders.vdf`, filters `appmanifest_<AppID>.acf` requiring `StateFlags & 4` and excluding non-game tools/redistributables via `SteamAppFilter`, handles empty/missing installs cleanly, and sorts by `LastPlayed` descending from multi-account `localconfig.vdf` merged with `localLaunchTimestamps` then alphabetically | ✓ VERIFIED | Inspected `SteamManifestParser.swift` lines 1–482; all 6 tests in `SteamManifestParserTests` passed live on `macmini` covering multi-volume discovery, `StateFlags & 4`, curated `SteamAppFilter`, multi-account `localconfig.vdf` + local override sorting, and fresh/missing Steam root resilience. |
| 3 | `SteamArtworkLocator` resolves box art deterministically in priority order: Steam modern hashed `appcache/librarycache/<AppID>/` subfolders (`library_600x900` > `library_capsule` > `header`), legacy flat `appcache/librarycache/` files, MacGameBar local disk cache, and strict HTTPS Steam CDN fallback URLs | ✓ VERIFIED | Inspected `SteamArtworkLocator.swift` lines 1–200; all 6 tests in `SteamArtworkLocatorTests` passed live on `macmini` verifying every priority tier, non-capsule exclusion (`logo.png`), CDN URLs, and invalid `appID <= 0` rejection. |
| 4 | `GameProvider`, `SteamLaunching`, `GameCatalogItem`, `GameEcosystem` (`.steam`, `.xboxCloud`, `.xboxRemotePlay`), `GameLaunchTarget` with strict positive `appID > 0` URL validation (`steam://rungameid/<AppID>`), and `LaunchProgressState` compile cleanly in Foundation-only `MacGameBarCore` | ✓ VERIFIED | Inspected `GameCatalogModels.swift` lines 1–159 (`guard appID > 0 else { return nil }` at line 33); verified by `validatesSteamRunGameURLStrictPositiveAppID` and clean Foundation-only static scan. |
| 5 | `ArtworkCacheService` decodes and downsamples Steam artwork off `@MainActor` via `ImageIO` `CGImageSourceCreateThumbnailAtIndex` capped at 600px, caches decoded `NSImage` instances in bounded `NSCache` (100 images / 50 MB) with in-flight request coalescing, and lazily populates `~/Library/Caches/com.macgamebar.MacGameBar/artwork/<AppID>.jpg` strictly from allowlisted HTTPS `shared.fastly.steamstatic.com` URLs (`<= 5 MB`, HTTP `200`, validated decode before atomic write) | ✓ VERIFIED | Inspected `ArtworkCacheService.swift` lines 1–258 (`Task.detached(priority: .utility)`, `allowedRemoteHosts`, `maxDownloadBytes = 5 * 1024 * 1024`, `kCGImageSourceThumbnailMaxPixelSize`, atomic write); `otool -L` confirms `ImageIO.framework` linked cleanly into `dist/MacGameBar.app`. |
| 6 | `SteamGameProvider` discovers Steam games across internal and mounted external drives off `@MainActor`, watches existing `steamapps` folders (falling back cleanly to nearest parent on fresh installs) with 500ms debounced `DispatchSourceFileSystemObject` watchers closing `O_EVTONLY` descriptors on cancel/`deinit`, and persists local launch timestamps in `UserDefaults` | ✓ VERIFIED | Inspected `SteamGameProvider.swift` lines 1–341 (`watcherQueue`, `500ms` debounce, `setCancelHandler { Darwin.close(fileDescriptor) }` at line 233, `isWatching` race guard at lines 241–251, `UserDefaults` persistence). |
| 7 | `SteamLauncherService` launches or foregrounds Steam Big Picture via `steam://open/bigpicture` with `com.valvesoftware.steam` detection, cold-start progress polling (up to 12s), and modern `runningApp.activate()`, and launches direct games strictly via `GameLaunchTarget.validatedSteamRunGameURL(appID:)` | ✓ VERIFIED | Inspected `SteamLauncherService.swift` lines 1–221 (`isSteamInstalled`, `isSteamRunning`, warm/cold Big Picture paths, `validatedSteamRunGameURL(appID:)` at line 124, `runningApp.activate()` at line 219, zero `activateIgnoringOtherApps`). |
| 8 | `OverlayPanelController` updates compact geometry (`1020x660` clamped to `visibleFrame`) and supports `hide(restorePreviousApp: Bool = true)` so Steam launches dismiss cleanly without restoring the previous frontmost app over Steam | ✓ VERIFIED | Inspected `OverlayPanelController.swift` lines 8, 72–100 (`compactTargetSize = NSSize(width: 1020, height: 660)`, `previousFrontmostApp = nil` when `restorePreviousApp == false`, `panel?.orderOut(nil)`). |
| 9 | `AgentCoordinator` exposes observable `steamGames`, `isScanningSteamLibrary`, `isSteamInstalled`, `launchProgress`, and `artworkCache`, subscribes to `steamProvider.updatesStream`, rescans on start/summon/`X`, immediately promotes locally launched titles to Recent, and dispatches one-press Big Picture and direct game launches with monotonic `launchGeneration` progress gating and `dismissOverlay(restorePreviousApp: false)` | ✓ VERIFIED | Inspected `AgentCoordinator.swift` lines 67–71, 186–196, 260–418, 705–713, 768–794, 826–864; compiled cleanly with 0 warnings under Swift 6.1.2. |
| 10 | `GameCoverCardView` checks `ArtworkCacheService.cachedImage` synchronously for flicker-free hits, loads uncached artwork asynchronously via cancellable `.task(id: game.artwork)` with zero main-thread decoding, renders a deterministic FNV-1a tinted 10-foot typographic fallback tile when absent/offline, and displays Steam blue `.couchFocusRing` | ✓ VERIFIED | Inspected `GameCoverCardView.swift` lines 1–209 (synchronous `cachedImage` hit, `.task(id: game.artwork)` with `!Task.isCancelled`, bottom scrim, FNV-1a palette hash, `Recent` badge, `.couchFocusRing`). |
| 11 | `CompactOverlayView` wires the live Steam Big Picture card, live 3-zone dynamic `FocusGraph` (`Active Session`, `Quick Launchers`, `Steam Library`) synchronized on `.onAppear` and `.onChange(of: coordinator.steamGames)` with `preservingFocus: true`, horizontal `ScrollViewReader` cover-art strip with `[A] Launch` and `[X] Rescan`, focusable English empty-state card (`steam.empty-rescan`), and centered frosted cold-start launch progress banner | ✓ VERIFIED | Inspected `CompactOverlayView.swift` lines 1–970 (3-zone `defaultFocusGraph(steamGames: = [])`, `.onChange(of: coordinator.steamGames)`, 3 section tabs with count pill, `ScrollViewReader` center-anchored scrolling, `steamEmptyStateCard`, `launchProgressOverlayBanner` with explicit `targetTitle` pill); zero `@FocusState`. |
| 12 | All security, anti-regression, and prohibition invariants pass across the codebase (strict `appID > 0` guard on `steam://rungameid/`, zero `activateIgnoringOtherApps`, zero `print()`, zero `@FocusState`, Foundation-only `MacGameBarCore`, zero `SwiftUI` in `MacGameBarMacOS`, zero unguarded macOS 26 APIs, zero synchronous `NSImage(contentsOf:)` in UI, zero debt/stub markers, 0 CRLF) | ✓ VERIFIED | Automated local PowerShell scan across all Swift sources confirmed 0 violations across every invariant check, sole production `steam://rungameid/` construction strictly guarded at `GameCatalogModels.swift:33–34`, and 0 CRLF bytes across all 15 Phase 3 files. |
| 13 | Live remote verification on `ssh -o BatchMode=yes macmini` (`arm64`, `macOS 27.2.1`, Swift 6.1.2) passes `plutil -lint`, all 14 Swift Testing suites (`69/69` tests), `swift build --product MacGameBar`, `./scripts/dev-run.sh --build-only --adhoc`, `codesign --verify --verbose=2 dist/MacGameBar.app`, Hardened Runtime entitlements, `Info.plist` keys, and `ImageIO` framework linkage | ✓ VERIFIED | Live `ssh macmini` run exited `0` on every step: `plutil -lint` OK, `69/69` tests passed across 14 suites in `0.010s`, `MacGameBar` built in `0.16s` (0 warnings), `dist/MacGameBar.app` valid on disk (`flags=0x10002(adhoc,runtime)`, `Mach-O thin (arm64)`, `app-sandbox=false` only, `LSUIElement=1`, `CFBundleIdentifier=com.macgamebar.MacGameBar`, `ImageIO.framework` linked). |
| 14 | **SC-1 (Physical macOS Steam Big Picture):** Launching Steam Big Picture from cold start or foregrounding an existing Big Picture window in one controller press displays the cold-start progress banner and hands focus cleanly to Steam without the prior app pulling focus back | ⚠️ PRESENT_BEHAVIOR_UNVERIFIED | `SteamLauncherService`, `OverlayPanelController.hide(restorePreviousApp: false)`, `AgentCoordinator.launchSteamBigPicture`, and `CompactOverlayView.launchProgressOverlayBanner` verified in code & signed bundle; live macOS `/Applications/Steam.app` cold-start & foreground handoff require physical Mac mini session (`03-UAT.md` Test #1 `[pending]`). |
| 15 | **SC-2 (Physical macOS Multi-Drive Discovery & Empty State):** On a live macOS Steam install, MacGameBar shows the focusable empty-state card when no games are installed, and automatically discovers, filters, and recently sorts installed games across internal/external drives on a signed-in Steam library | ⚠️ PRESENT_BEHAVIOR_UNVERIFIED | `VDFParser`, `SteamManifestParser`, `SteamAppFilter`, `SteamGameProvider`, `CompactOverlayView`, and 11 unit tests verified; live `macmini` Steam `steamapps` currently has zero installed games, so live signed-in multi-drive discovery & watcher behavior require physical Steam session (`03-UAT.md` Test #2 `[pending]`). |
| 16 | **SC-3 (Physical macOS Live Box Art & One-Press Game Launch):** On a signed-in Steam install, discovered games render local/CDN-cached downsampled cover art (with offline typographic fallback) scrolling smoothly and launch in one `A` press via `steam://rungameid/<AppID>` | ⚠️ PRESENT_BEHAVIOR_UNVERIFIED | `SteamArtworkLocator`, `ArtworkCacheService`, `GameCoverCardView`, `SteamLauncherService.launchGame`, and 6 artwork unit tests verified; live box-art rendering and end-to-end `steam://rungameid/` game launch require signed-in Steam session with installed titles (`03-UAT.md` Test #3 `[pending]`). |

**Score:** 13/16 truths verified (3 present, behavior-unverified — all 3 are physical macOS Steam Big Picture / signed-in installed Steam library interactive checks tracked honestly as `[pending]` in `03-UAT.md`; **0 code gaps**).

### Required Artifacts

All 15 Phase 3 created/modified implementation, manifest, and test files exist on disk with pure LF line endings, contain substantive non-stub implementations, and are wired end-to-end (`gsd-tools query verify.artifacts` passed `15/15` entries across Plans `03-01` (`7/7`), `03-02` (`6/6`), and `03-03` (`2/2`), and `gsd-tools query verify.commits` confirmed all `6/6` task commits valid in git history):

| Artifact | Expected | Status | Details |
|----------|----------|--------|---------|
| `Packages/MacGameBar/Package.swift` | Links Apple first-party `ImageIO` into `MacGameBarMacOS` with zero third-party deps | ✓ VERIFIED | 55 lines; `dependencies: []`; `otool -L` confirms `ImageIO.framework` linked cleanly. |
| `Packages/MacGameBar/Sources/MacGameBarCore/Models/GameCatalogModels.swift` | Reusable `GameProvider`, `SteamLaunching`, `GameCatalogItem`, `GameEcosystem`, `GameArtworkReference`, `GameLaunchTarget` (`appID > 0` guard), `LaunchProgressState` | ✓ VERIFIED | 159 lines; Foundation-only; consumed across Core, MacOS, and UI targets. |
| `Packages/MacGameBar/Sources/MacGameBarCore/Steam/VDFParser.swift` | Zero-dependency Foundation-only recursive-descent Valve KeyValues parser with BOM, comments, escapes, unquoted tokens, and 64-level depth cap | ✓ VERIFIED | 261 lines; Foundation-only; 5/5 tests pass in `VDFParserTests`. |
| `Packages/MacGameBar/Sources/MacGameBarCore/Steam/SteamManifestParser.swift` | Multi-volume `libraryfolders.vdf` (modern + legacy), `appmanifest_*.acf` (`StateFlags & 4`), curated `SteamAppFilter`, multi-account `localconfig.vdf` `LastPlayed` merger & deterministic sort | ✓ VERIFIED | 482 lines; Foundation-only; 6/6 tests pass in `SteamManifestParserTests`. |
| `Packages/MacGameBar/Sources/MacGameBarCore/Steam/SteamArtworkLocator.swift` | 4-tier priority artwork resolver (modern hashed subfolders -> legacy flat -> local cache -> strict HTTPS Steam CDN) | ✓ VERIFIED | 200 lines; Foundation-only; 6/6 tests pass in `SteamArtworkLocatorTests`. |
| `Packages/MacGameBar/Sources/MacGameBarMacOS/Steam/ArtworkCacheService.swift` | Off-main-actor `ImageIO` thumbnail downsampling (max 600px), bounded `NSCache` (100 images / 50 MB), request coalescing, allowlisted HTTPS CDN disk cache (`<= 5 MB`) | ✓ VERIFIED | 258 lines; zero `SwiftUI`; wired into `AgentCoordinator` and `GameCoverCardView`. |
| `Packages/MacGameBar/Sources/MacGameBarMacOS/Steam/SteamGameProvider.swift` | Multi-volume `GameProvider` with 500ms debounced `DispatchSource` watchers, guaranteed `Darwin.close(fd)` cleanup, and `UserDefaults` local launch timestamps | ✓ VERIFIED | 341 lines; zero `SwiftUI`; wired into `AgentCoordinator`. |
| `Packages/MacGameBar/Sources/MacGameBarMacOS/Steam/SteamLauncherService.swift` | Resilient `SteamLaunching` for warm/cold Big Picture and validated `steam://rungameid/<AppID>` launching using modern `runningApp.activate()` | ✓ VERIFIED | 221 lines; zero `activateIgnoringOtherApps`; wired into `AgentCoordinator`. |
| `Packages/MacGameBar/Sources/MacGameBarMacOS/Windowing/OverlayPanelController.swift` | `1020x660` clamped compact size + `hide(restorePreviousApp: Bool = true)` launch focus handoff | ✓ VERIFIED | 243 lines; wired into `AgentCoordinator`. |
| `Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift` | Observable Steam state, watcher subscription, start/summon/`X` rescan, Recent promotion, generation-gated Big Picture & game launching | ✓ VERIFIED | 1025 lines; wired into `MacGameBarAppShell` & `CompactOverlayView`. |
| `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/GameCoverCardView.swift` | 10-foot `112x158pt` cover card with sync `NSCache` hit, cancellable `.task(id:)` async loading, deterministic FNV-1a typographic fallback, `Recent` badge, Steam blue `.couchFocusRing` | ✓ VERIFIED | 209 lines; zero `@FocusState`; rendered by `CompactOverlayView`. |
| `Packages/MacGameBar/Sources/MacGameBarUI/Overlay/CompactOverlayView.swift` | Live 3-zone dynamic `FocusGraph`, Steam Big Picture & Installed Steam Games cards, `ScrollViewReader` cover strip, focusable empty-state card (`steam.empty-rescan`), cold-start progress banner | ✓ VERIFIED | 970 lines; zero `@FocusState`; mounted via `NSHostingView(sizingOptions: [])` in `MacGameBarAppShell`. |
| `Packages/MacGameBar/Tests/MacGameBarCoreTests/{VDFParser,SteamManifestParser,SteamArtworkLocator}Tests.swift` | 17 new deterministic Swift Testing unit tests across 3 new suites | ✓ VERIFIED | 161 + 425 + 188 lines; all 17 new + 52 Phase 1–2 tests (69/69 across 14 suites) pass live on `macmini`. |

### Key Link Verification

All 10 end-to-end Phase 3 Swift wiring links verified directly by source inspection and live Swift 6.1.2 compilation:

| From | To | Via | Status | Details |
|------|----|-----|--------|---------|
| `SteamManifestParser.swift` | `VDFParser.swift` | Calls `VDFParser.parse` for `libraryfolders.vdf`, `appmanifest_*.acf`, and `localconfig.vdf` | ✓ WIRED | Verified `SteamManifestParser.swift` lines 117, 178, 237. |
| `SteamManifestParser.swift` | `SteamArtworkLocator.swift` | Calls `SteamArtworkLocator.resolveArtwork` for every filtered manifest in `discoverInstalledGames` | ✓ WIRED | Verified `SteamManifestParser.swift` lines 348–353. |
| `SteamManifestParser.swift` | `GameCatalogModels.swift` | Constructs sorted `GameCatalogItem` values with `.steamApp(appID:)` and `GameArtworkReference` | ✓ WIRED | Verified `SteamManifestParser.swift` lines 360–372. |
| `SteamGameProvider.swift` | `SteamManifestParser.swift` | Delegates off-main-actor scanning and library path resolution on `watcherQueue` | ✓ WIRED | Verified `SteamGameProvider.swift` lines 159–163, 266–269. |
| `SteamLauncherService.swift` | `GameCatalogModels.swift` | Uses `GameLaunchTarget.steamBigPictureURL`, `validatedSteamRunGameURL(appID:)`, and emits `LaunchProgressState` | ✓ WIRED | Verified `SteamLauncherService.swift` lines 47, 69, 124. |
| `AgentCoordinator.swift` | `SteamGameProvider.swift` | Subscribes to `updatesStream`, calls `startWatching()`/`stopWatching()`, `discoverGames()`, and `recordLocalLaunch(appID:at:)` | ✓ WIRED | Verified `AgentCoordinator.swift` lines 186–196, 225, 285, 366. |
| `AgentCoordinator.swift` | `SteamLauncherService.swift` & `OverlayPanelController.swift` | Routes `launcher.steam-big-picture` & `steam.game.<AppID>` to `launchBigPicture`/`launchGame` then calls `dismissOverlay(restorePreviousApp: false)` -> `overlayController.hide(restorePreviousApp: false)` | ✓ WIRED | Verified `AgentCoordinator.swift` lines 260–274, 307–410, 709–713, 768–794 & `OverlayPanelController.swift` lines 72–100. |
| `GameCoverCardView.swift` | `ArtworkCacheService.swift` | Checks `cachedImage(for:)` synchronously and awaits `loadImage(for:)` in cancellable `.task(id: game.artwork)` | ✓ WIRED | Verified `GameCoverCardView.swift` lines 32, 69–79. |
| `CompactOverlayView.swift` | `GameCoverCardView.swift` | Renders every `GameCatalogItem` in `visibleSteamGames` inside `ScrollViewReader` horizontal strip | ✓ WIRED | Verified `CompactOverlayView.swift` lines 705–736. |
| `CompactOverlayView.swift` | `AgentCoordinator.swift` | Observes `steamGames`, `isScanningSteamLibrary`, `isSteamInstalled`, `launchProgress`, `focusedNodeID`; syncs `FocusGraph` on `.onAppear`/`.onChange(of: coordinator.steamGames)` with `preservingFocus: true` | ✓ WIRED | Verified `CompactOverlayView.swift` lines 183–190, 214–225, 228–244, 650–739, 817–875. |

### Data-Flow Trace (Level 4)

| Artifact | Data Variable | Source | Produces Real Data | Status |
|----------|---------------|--------|--------------------|--------|
| `CompactOverlayView.swift` | `coordinator.steamGames` | `SteamGameProvider` (`watcherQueue` + `DispatchSource`) -> `SteamManifestParser.discoverInstalledGames` -> `AgentCoordinator.steamGames` | Yes (real multi-volume Steam VDF/ACF discovery + local launch timestamp persistence; graceful empty list on fresh Steam install) | ✓ FLOWING |
| `CompactOverlayView.swift` | `coordinator.isSteamInstalled` & `coordinator.isScanningSteamLibrary` | `SteamLauncherService.isSteamInstalled()` (`NSWorkspace` / `/Applications/Steam.app`) & `AgentCoordinator.refreshSteamLibrary` | Yes (live Steam install detection & active scan state) | ✓ FLOWING |
| `CompactOverlayView.swift` | `coordinator.launchProgress` | `AgentCoordinator.launchSteamBigPicture` / `launchSteamGame` -> `SteamLauncherService` generation-gated callbacks | Yes (real warm/cold launch progress transitions & failure messages) | ✓ FLOWING |
| `GameCoverCardView.swift` | `loadedImage` / `displayedImage` | `ArtworkCacheService` (`NSCache` -> `ImageIO` local thumbnail -> allowlisted HTTPS Steam CDN disk cache) | Yes (real downsampled cover art with deterministic FNV-1a typographic fallback when absent/offline) | ✓ FLOWING |

### Behavioral Spot-Checks (Live `ssh -o BatchMode=yes macmini`)

Executed live on `arm64`, `macOS 27.2.1` (`26B131`), `Apple Swift version 6.1.2`:

| Behavior | Command | Result | Status |
|----------|---------|--------|--------|
| Plist & Entitlements lint | `plutil -lint App/Info.plist App/MacGameBar.entitlements` | `App/Info.plist: OK`, `App/MacGameBar.entitlements: OK` (exit 0) | ✓ PASS |
| Full pure-Swift unit test suite (Phases 1–3) | `swift test --package-path Packages/MacGameBar` | `Test run with 69 tests passed after 0.010 seconds.` across all 14 suites (0 warnings, exit 0) | ✓ PASS |
| Executable product build | `swift build --package-path Packages/MacGameBar --product MacGameBar` | `Build of product 'MacGameBar' complete! (0.16s)` (0 warnings, exit 0) | ✓ PASS |
| `.app` bundle assembly & Hardened Runtime ad-hoc sign | `./scripts/dev-run.sh --build-only --adhoc` | Built & signed `dist/MacGameBar.app` (exit 0) | ✓ PASS |
| Code signature, Hardened Runtime & entitlement verification | `codesign --verify --verbose=2 dist/MacGameBar.app` + `codesign -dvv` + `codesign -d --entitlements - --xml` + `defaults read` | `valid on disk`, `satisfies its Designated Requirement`, `Mach-O thin (arm64)`, `flags=0x10002(adhoc,runtime)`, `Runtime Version=15.5.0`, `com.apple.security.app-sandbox = false` only, `LSUIElement=1`, `CFBundleIdentifier=com.macgamebar.MacGameBar`, `LSMinimumSystemVersion=15.0` | ✓ PASS |
| Framework linkage check | `otool -L dist/MacGameBar.app/Contents/MacOS/MacGameBar` | Links first-party `AppKit`, `CoreHaptics`, `GameController`, `IOKit`, `ImageIO`, `ServiceManagement` cleanly (exit 0) | ✓ PASS |
| Live `macmini` Steam environment inspection | `ls -d /Applications/Steam.app` & `ls -la ~/Library/Application Support/Steam/steamapps` | `/Applications/Steam.app` present; `steamapps/libraryfolders.vdf` exists with 0 `appmanifest_*.acf` titles installed yet | ✓ PASS |

### Security, Anti-Regression & Prohibition Audit

Static scan across all Swift sources (`Packages/MacGameBar/Sources`, `Packages/MacGameBar/Tests`, `App`):

| Invariant / Prohibition | Scan Result | Status |
|-------------------------|-------------|--------|
| Strict `appID > 0` validation on every `steam://rungameid/` URL | Sole production URL construction at `GameCatalogModels.swift:33–34` strictly guarded by `guard appID > 0 else { return nil }`; enforced by `SteamLauncherService.swift:124` and `AgentCoordinator.swift:355` | ✓ VERIFIED |
| Zero deprecated `activateIgnoringOtherApps` anywhere | 0 hits (`runningApp.activate()` & `NSApp.activate()` used exclusively) | ✓ VERIFIED |
| Zero `print()` statements in Swift sources | 0 hits (`os.Logger(subsystem: "com.macgamebar.MacGameBar", ...)` used exclusively) | ✓ VERIFIED |
| Zero SwiftUI `@FocusState` anywhere | 0 hits (100% driven by `FocusNavigationEngine` via `coordinator.focusedNodeID`) | ✓ VERIFIED |
| Foundation-only `MacGameBarCore` (zero AppKit/SwiftUI/ImageIO/GameController/IOKit/CoreHaptics/Darwin/OSLog/timers) | 0 hits | ✓ VERIFIED |
| Zero `SwiftUI` imports in `MacGameBarMacOS` | 0 hits | ✓ VERIFIED |
| Zero unguarded macOS 26 SDK APIs (`NSGlassEffectView` / `.glassEffect`) | 0 hits; compiles cleanly on Swift 6.1.2 `MacOSX15.5.sdk` | ✓ VERIFIED |
| Zero synchronous `NSImage(contentsOf:)` decoding inside `MacGameBarUI` | 0 hits (all decoding off `@MainActor` via `ArtworkCacheService` `ImageIO`) | ✓ VERIFIED |
| Allowlisted HTTPS CDN & size/decode validation in `ArtworkCacheService` | Strict `https` + `shared.fastly.steamstatic.com` host check, HTTP `200`, `<= 5 MB`, `CGImageSourceCreateThumbnailAtIndex` validation before atomic disk write | ✓ VERIFIED |
| Guaranteed `Darwin.close(fd)` in `SteamGameProvider` `DispatchSource` watchers | Verified `setCancelHandler { Darwin.close(fileDescriptor) }` + `stopWatching()`/`deinit`/race-guard cancellation | ✓ VERIFIED |
| Zero debt/stub markers (`TBD`, `FIXME`, `XXX`, `TODO`, `HACK`, `PLACEHOLDER`) & zero CRLF | 0 hits across all Swift sources; 0 raw CR bytes across all 15 Phase 3 files | ✓ VERIFIED |

*Note (ADR-550 D4):* All 9 `judgment`-tier prohibitions across Plans `03-01`..`03-03` passed automated static verification with 0 violations; human review remains recommended alongside the physical Mac mini Steam UAT checklist.

### Requirements Coverage

| Requirement | Source Plan(s) | Description | Status | Evidence |
|-------------|----------------|-------------|--------|----------|
| `STEAM-01` | `03-01`, `03-02`, `03-03` | Launch Steam Big Picture (or foreground an existing Big Picture window) with a single controller press, including a visible progress state during cold start | ? NEEDS HUMAN *(code/build ✓)* | `GameLaunchTarget.steamBigPictureURL`, `SteamLauncherService.launchBigPicture`, `OverlayPanelController.hide(restorePreviousApp: false)`, `AgentCoordinator.launchSteamBigPicture`, `CompactOverlayView.launchProgressOverlayBanner` verified; live cold/warm Steam Big Picture UAT pending `03-UAT.md` #1. |
| `STEAM-02` | `03-01`, `03-02`, `03-03` | Automatically discover installed Steam games across internal and external drives (`libraryfolders.vdf`, `appmanifest_*.acf` with `StateFlags & 4`), filter non-game tools/redistributables, and sort recently played games via `localconfig.vdf` | ? NEEDS HUMAN *(code/test ✓)* | `VDFParser`, `SteamManifestParser`, `SteamAppFilter`, `SteamGameProvider`, `CompactOverlayView`, and 11 unit tests (`VDFParserTests` 5/5 + `SteamManifestParserTests` 6/6) verified; live signed-in multi-drive Steam library UAT pending `03-UAT.md` #2. |
| `STEAM-03` | `03-01`, `03-02`, `03-03` | Local box art for discovered Steam games (`appcache/librarycache/` hashed & legacy layouts with CDN cache + clean typographic fallback) and one-press launch (`steam://rungameid/<AppID>`) | ? NEEDS HUMAN *(code/test ✓)* | `SteamArtworkLocator`, `SteamArtworkLocatorTests` (6/6), `ArtworkCacheService` (`ImageIO` 600px + bounded `NSCache`), `GameCoverCardView`, `SteamLauncherService.launchGame`, `GameLaunchTarget.validatedSteamRunGameURL` verified; live box-art & game launch UAT pending `03-UAT.md` #3. |

Orphaned Phase 3 requirements in `.planning/REQUIREMENTS.md`: **None (0 orphaned).**

### Anti-Patterns Found

| File | Line | Pattern | Severity | Impact |
|------|------|---------|----------|--------|
| *(none)* | — | Zero `TBD`/`FIXME`/`XXX`/`TODO`/`HACK`/`PLACEHOLDER`, zero `print()`, zero `@FocusState`, zero empty stubs | — | None |

### Human Verification Required

All 3 items below are persisted verbatim as `[pending]` in `.planning/phases/03-steam-library-discovery-artwork-one-press-launching/03-UAT.md` and require physical interaction on the Apple Silicon Mac mini (`macOS 27.2.1`) with `/Applications/Steam.app` signed in:

### 1. Cold-Start & Warm Steam Big Picture One-Press Launch & Foreground Handoff (`03-UAT.md` #1 — `STEAM-01`, `D-06`)

**Test:** With Steam completely quit on the Mac mini, summon MacGameBar via Xbox controller, focus **Steam Big Picture**, and press `A` once. Observe the cold-start progress banner and Steam activation. Then summon MacGameBar again while Steam is running and press `A` on **Steam Big Picture**.
**Expected:** Cold-start displays `"Starting Steam Big Picture..."`, launches `steam://open/bigpicture`, activates Steam into the foreground, and dismisses MacGameBar without restoring Finder/prior app focus back over Steam. Warm launch foregrounds Steam Big Picture immediately.
**Why human:** Requires live macOS `/Applications/Steam.app` cold-start lifecycle and WindowServer foreground activation verification.

### 2. Multi-Drive Steam Discovery, Live Watcher/Rescan, Empty State & Recent Sorting (`03-UAT.md` #2 — `STEAM-02`, `D-01`, `D-02`, `D-07`)

**Test:** Confirm the focusable `"No Installed Steam Games Found"` empty-state card on the fresh Steam install. Then sign into Steam, install games on internal and/or external `/Volumes/...` drives, and trigger `DispatchSource` updates or press `X` (`Rescan`).
**Expected:** Installed games appear automatically in `Steam Library` without non-game redistributables/tools/soundtracks, focus stays intact when the list updates, and recently played or locally launched titles sort first.
**Why human:** Current `macmini` Steam `steamapps` directory has zero installed games; requires a signed-in Steam account with live installed titles.

### 3. Live Steam Box Art Rendering, Offline Typographic Fallback & One-Press Game Launch (`03-UAT.md` #3 — `STEAM-03`, `D-04`, `D-05`, `D-06`)

**Test:** Browse discovered Steam games horizontally with D-pad/Left Stick in `CompactOverlayView`, inspect local `librarycache` / lazy CDN-cached cover art and offline typographic fallback tiles from couch distance, and press `A` once on an installed game.
**Expected:** Downsampled portrait cover art (`112x158pt`) renders crisply with unclipped Steam blue focus rings and center-anchored `ScrollViewReader` scrolling; offline fallback tiles are clear and readable; pressing `A` shows `"Launching <Title>..."`, invokes `steam://rungameid/<AppID>`, promotes the game to Recent, and dismisses MacGameBar cleanly so the launched game receives foreground focus.
**Why human:** Requires signed-in Steam client with installed games, real artwork assets, and live `steam://rungameid/` launch execution.

### Gaps Summary

**0 code, build, test, wiring, or security gaps found.** Every Phase 3 artifact (`15/15`), key link (`10/10`), Swift 6.1.2 build, `69/69` Swift Testing unit test across all 14 suites, `plutil -lint`, Hardened Runtime `codesign --verify --verbose=2` check, `ImageIO` linkage, and security/anti-regression invariant passed live verification on Apple Silicon `macmini`. Overall status is set strictly to `human_needed` solely because the 3 physical macOS Steam Big Picture / signed-in installed Steam library / box-art & `steam://rungameid/` interactive checks require hands-on Apple Silicon hardware execution with a signed-in Steam client and remain transparently tracked as `[pending]` in `03-UAT.md`.

---

_Verified: 2026-12-03T11:34:56Z_
_Verifier: the agent (gsd-verifier)_
