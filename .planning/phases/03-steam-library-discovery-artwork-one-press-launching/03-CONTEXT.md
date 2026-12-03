# Phase 3: Steam Library Discovery, Artwork & One-Press Launching - Context

**Gathered:** 2026-12-03
**Status:** Ready for planning (autonomous smart-discuss)

<domain>
## Phase Boundary

Deliver pure-Swift multi-volume Steam library discovery (`VDFParser`, `SteamManifestParser` reading `libraryfolders.vdf`, `appmanifest_*.acf` with `StateFlags & 4` and non-game tool filtering, `localconfig.vdf` `LastPlayed` sorting), local + cached box-art resolution (`SteamArtworkLocator` supporting Steam's 2024/2025 hashed `appcache/librarycache/<AppID>/` subfolder layout, legacy flat layout, Steam CDN disk cache with `CGImageSource` thumbnail downsampling + bounded `NSCache`, and clean typographic fallback), resilient one-press Steam Big Picture launching & foreground activation with cold-start progress, and one-press direct game launching (`steam://rungameid/<AppID>`) integrated into MacGameBar's overlay (`STEAM-01`, `STEAM-02`, `STEAM-03`).

Out of scope for Phase 3: Xbox Cloud Gaming / Remote Play runners (Phase 4), Expandable 10-foot Full-Screen Hub & cross-ecosystem session switcher/force-quit escalation (Phase 5), and Onboarding Wizard / release packaging (Phase 6).

</domain>

<decisions>
## Implementation Decisions

### Pure-Swift Steam VDF/ACF Discovery & Recent Sorting (`STEAM-02`)
- **D-01:** Implement a zero-dependency recursive-descent Valve KeyValues (`VDFParser`) inside `MacGameBarCore` (Foundation-only, handles nested sections, quoted & unquoted keys/values, escaped quotes/backslashes, `//` line comments, and UTF-8 BOM safely) plus `SteamManifestParser` for `libraryfolders.vdf` (supporting both modern `"path"` format and legacy numeric path format across internal + external `/Volumes/...` SSDs), `appmanifest_<AppID>.acf`, and `userdata/<SteamID3>/config/localconfig.vdf` (`LastPlayed` timestamps).
- **D-02:** Filter discovered Steam entries deterministically: require `(StateFlags & 4) != 0` (fully installed), require non-empty `name` and `installdir`, and exclude well-known non-game Steam tools/redistributables (e.g., `228980` Steamworks Common Redistributables, Steam Linux Runtime / Proton / SteamVR / Soundtrack patterns via a curated `SteamAppFilter`), sorting by `lastPlayed` descending then alphabetically.
- **D-03:** Define a clean, reusable `GameProvider` / `GameCatalogItem` protocol & model inside `MacGameBarCore` (ready for Phase 4's `XboxPlayProvider` and Phase 5's unified Continue Playing / Full-Screen Hub without refactoring).

### Artwork Resolution, Downsampling & Caching (`STEAM-03`)
- **D-04:** Implement `SteamArtworkLocator` in `MacGameBarCore` supporting lookup priority: (1) Steam's modern hashed subfolder layout `appcache/librarycache/<AppID>/*library_600x900*.jpg` / `*library_capsule*.jpg` / `*header*.jpg`, (2) legacy flat layout `appcache/librarycache/<AppID>_library_600x900.jpg` / `<AppID>_header.jpg`, (3) local MacGameBar disk cache (`~/Library/Caches/com.macgamebar.MacGameBar/artwork/<AppID>.jpg`) populated lazily via HTTPS Steam CDN (`https://shared.fastly.steamstatic.com/store_item_assets/steam/apps/<AppID>/library_600x900.jpg` fallback `header.jpg`) when absent locally, and (4) clean typographic cover-art fallback tile in SwiftUI.
- **D-05:** Decode and downsample artwork off the main actor using `ImageIO` (`CGImageSourceCreateThumbnailAtIndex` capped to max pixel dimension e.g. 600px) cached in a bounded `NSCache` (e.g. 100 images / 50 MB limit) inside `MacGameBarMacOS` so 10-foot scrolling stays smooth at 60/120fps with low RAM.

### Resilient Steam Launching, Big Picture Activation & Live Watching (`STEAM-01`, `STEAM-03`)
- **D-06:** Implement `SteamLauncherService` in `MacGameBarMacOS`:
  - **Steam Big Picture (`STEAM-01`):** Detect whether `com.valvesoftware.steam` (`steam_osx`) is running via `NSRunningApplication.runningApplications(withBundleIdentifier:)`. If not running, emit a visible `"Starting Steam Big Picture..."` launch-progress state in the overlay, open `steam://open/bigpicture` via `NSWorkspace.shared.open(_:)`, poll for `steam_osx` launch/activation cleanly, and activate Steam (`runningApp.activate()` — NEVER deprecated `activateIgnoringOtherApps`) before dismissing the overlay. If already running, open `steam://open/bigpicture` and immediately foreground Steam.
  - **Direct Game Launch (`STEAM-03`):** Validate numeric positive `appID`, open `steam://rungameid/<AppID>` via `NSWorkspace.shared.open(_:)`, show brief launch-progress state, record local launch timestamp (so "Recent" updates immediately even before Steam flushes `localconfig.vdf`), and cleanly dismiss the overlay.
- **D-07:** Implement `SteamGameProvider` in `MacGameBarMacOS` watching `steamapps` folders asynchronously (using `DispatchSource.makeFileSystemObjectSource` / debounced scan on overlay open & folder change) and surfacing discovered Steam games + Steam Big Picture tile directly in `CompactOverlayView` (with a clean English empty state if Steam has no installed games yet, as observed on the fresh Mac mini Steam install).

</decisions>

<canonical_refs>
## Canonical References

- `.planning/PROJECT.md` — Core value, Apple Silicon macOS 15–27+, English-only v1.
- `.planning/REQUIREMENTS.md` — Phase 3 requirements (`STEAM-01`, `STEAM-02`, `STEAM-03`).
- `.planning/ROADMAP.md` — Phase 3 goal, `Mode: mvp`, and 3 observable success criteria.
- `.planning/research/SUMMARY.md` & `.planning/research/ARCHITECTURE.md` — `GameProvider` abstraction, pure-Swift VDF/ACF parser, hashed+legacy `librarycache` artwork layout, `CGImageSource` thumbnail downsampling.
- `.planning/research/PITFALLS.md` — Pitfall 7 (multi-volume `libraryfolders.vdf`, cold-start Steam delays, `StateFlags & 4`).
- `GEMINI.md` — Swift 6.1.2 / `MacOSX15.5.sdk` compatibility, zero external dependencies, Swift Testing, `os.Logger`, LF line endings.

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets (Verified from Phases 1–2)
- `Packages/MacGameBar/Sources/MacGameBarCore/` — Foundation-only core (`DomainModels.swift`, `NavigationModels.swift`, `FocusNavigationEngine.swift`, `AppStateMachine.swift`, `AgentServiceProtocols.swift`), 52/52 Swift Testing tests passing live on `ssh macmini`.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift` — `@MainActor @Observable` coordinator wiring triggers, overlay presentation, and focus navigation.
- `Packages/MacGameBar/Sources/MacGameBarUI/CompactOverlayView.swift` — 10-foot translucent overlay with focusable grid/strip zones and persistent `XboxGlyphPromptBar`.

### Live Mac Mini Observation
- `/Applications/Steam.app` is installed on `macmini`, while `~/Library/Application Support/Steam/steamapps` is currently empty/uninitialized — confirming that graceful empty-state UX plus rich checked-in VDF/ACF/librarycache test fixtures are essential.

</code_context>

<specifics>
## Specific Ideas

- Keep all Phase 3 code 100% compatible with **Apple Swift 6.1.2 CLT + `MacOSX15.5.sdk`** on `ssh macmini`.
- Validate `steam://rungameid/<AppID>` strictly against positive integer `AppID` (`Int > 0`) to prevent URL-scheme injection.

</specifics>

<deferred>
## Deferred Ideas

- 3-tier Steam game process attribution (`reaper`/Rosetta 2/CrossOver) & Force Quit escalation — explicitly scoped to Phase 5 (`SESS-01`..`SESS-04`).
- Expandable Full-Screen Library Hub cover-art grid — explicitly scoped to Phase 5 (`UI-03`).

</deferred>

---

*Phase: 03-steam-library-discovery-artwork-one-press-launching*
*Context gathered: 2026-12-03*
