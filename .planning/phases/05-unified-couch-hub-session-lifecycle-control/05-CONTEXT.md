# Phase 5: Unified Couch Hub & Session Lifecycle Control - Context

**Gathered:** 2026-12-03
**Status:** Ready for planning (autonomous smart-discuss)

<domain>
## Phase Boundary

Deliver the complete unified Steam + Xbox couch gaming dashboard in the compact overlay (controller status/battery, live clock, Active Sessions strip, unified "Continue Playing" row merging recent Steam and Xbox Play sessions, quick Xbox & Steam shortcuts), the smooth `Y`-button Expandable 10-Foot Full-Screen Library Hub (animating the auxiliary `NSPanel` to `activeScreen.frame` without any macOS Space switch, `LazyVGrid` cover-art browsing, `B` collapse/dismiss), 3-tier Steam game process attribution across native arm64, Rosetta 2, and Wine/CrossOver titles alongside tracked Xbox streams, one-press session switching/resuming, safe Quit (`terminate()`) escalating after 5s timeout to a focus-trapped controller-confirmed Force Quit modal (defaulting to Cancel, never terminating `steam_osx` / preserving Steam Cloud sync), and automatic focus return to MacGameBar when a launched game or Xbox stream exits (`UI-02`, `UI-03`, `SESS-01`, `SESS-02`, `SESS-03`, `SESS-04`).

Out of scope for Phase 5: Guided First-Run Onboarding Wizard, Sparkle auto-updates, notarized DMG & Homebrew Cask release pipeline (Phase 6).

</domain>

<decisions>
## Implementation Decisions

### Unified Cross-Ecosystem Catalog & "Continue Playing" (`UI-02`)
- **D-01:** Implement pure-Swift `UnifiedLibraryService` in `MacGameBarCore` merging discovered Steam games (with `localconfig.vdf` + local launch timestamps) and Xbox Play entries (`Xbox Cloud Gaming`, `Xbox Remote Play` with their recorded launch history timestamps) into a single deterministic **Continue Playing** row ordered by most-recent launch timestamp descending (defaulting to Steam Big Picture + Xbox Cloud + Xbox Remote Play when no history exists yet), plus full library filter tabs for the Full-Screen Hub (`All`, `Steam`, `Xbox Play`, `Active`).
- **D-02:** Display live status telemetry in the Compact Overlay header and Full-Screen Hub header: connected controller badge + live battery percentage pill (`GCController.battery` from `ControllerSnapshot`), current formatted local clock (updating only while overlay is visible — 0% idle timer CPU when hidden!), and live Active Sessions count.

### Expandable 10-Foot Full-Screen Library Hub (`UI-03`)
- **D-03:** Implement `OverlayPanelController.setPresentation(_:)` animating the SAME auxiliary `GameOverlayPanel` smoothly between compact bar bounds (`~1020x660` centered on active screen) and borderless screen-filling `activeScreen.frame` (overscan-safe inner padding, **NEVER calling `toggleFullScreen(_:)`**, zero Space switching!), with active-screen bounds clamping on display change / wake.
- **D-04:** Build `FullScreenHubView` in `MacGameBarUI` toggled via `Y` from the Compact Overlay (and collapsed back to Compact Bar or dismissed cleanly via `B` per `AppStateMachine`), featuring `LB`/`RB` category tabs (`Continue Playing`, `Steam Library`, `Xbox Play`, `Active Sessions`), a TV-readable 10-foot `LazyVGrid` cover-art grid powered by the exact same `FocusNavigationEngine` (2D grid up/down/left/right traversal + `ScrollViewReader` auto-scrolling), and persistent `XboxGlyphPromptBar`.

### 3-Tier Session Attribution & Protected Steam Process Safety (`SESS-01`, `SESS-02`, `SESS-03`)
- **D-05:** Implement pure-Swift `SessionLifecycleEngine` & `SteamProcessAttributionPolicy` in `MacGameBarCore` defining:
  - `ActiveGameSession` model (session ID, title, ecosystem `.steam`/`.xboxCloud`/`.xboxRemotePlay`, tracked PID / bundle ID, optional Steam `appID`, launch timestamp, `canForceQuit`, `isProtectedHelper`).
  - **Strict `steam_osx` Cloud-Sync Protection:** `ProtectedProcessPolicy` explicitly forbids ever terminating or force-quitting `com.valvesoftware.steam` / `steam_osx` / `steamwebhelper` when quitting a Steam game (only Steam Big Picture itself can be minimized/closed cleanly without killing the background Steam daemon!).
  - **3-Tier Steam Attribution:** (1) `NSRunningApplication.bundleURL` / executable path located inside the game's `installdir` OR `reaper SteamLaunch AppId=<id>` / `libproc` child PID matching, (2) foreground activation delta (`NSWorkspace.didActivateApplicationNotification` within launch window, excluding `com.macgamebar.MacGameBar` and `com.valvesoftware.steam`), and (3) `CGWindowListCopyWindowInfo` on-screen window fallback for Rosetta 2 / Wine / CrossOver (`wine64-preloader` / `wineserver` wrapper windows).
- **D-06:** Implement `SessionManagerService` in `MacGameBarMacOS` combining active Xbox stream sessions (from `ChromiumAppModeSessionRunner` / `WKWebViewSessionRunner` / `GreenlightSidecarRunner`) and live Steam game sessions (via `NSWorkspace` launch/activate/terminate observers + 3-tier attribution):
  - **One-Press Switch / Resume (`SESS-02`):** Selecting an active session in the Active Sessions strip hides MacGameBar (`hide(restorePreviousApp: false)`) and activates that session's target `NSRunningApplication` (`activate()`) or `WKWebView` window cleanly.
  - **Safe Quit Escalation (`SESS-03`):** Pressing `X` on an active session opens a focus-trapped **Quit confirmation modal** (default focus on **Cancel**!). Confirming calls graceful `terminate()` (or closes `WKWebView` cleanly), polls for exit up to **5 seconds**; if still alive after 5s, escalates to a focus-trapped **Force Quit** confirmation modal (default focus on **Cancel**!) that invokes `forceTerminate()` ONLY on the verified non-protected game/stream PID (never `steam_osx`).
  - **Auto-Return on Exit (`SESS-04`):** Observe `NSWorkspace.didTerminateApplicationNotification` (and `WKWebViewSessionRunner` / `Process` termination callbacks); whenever a tracked launched game or Xbox stream exits while MacGameBar is hidden, automatically summon MacGameBar back to the foreground so the couch user is never stranded on the macOS desktop!

</decisions>

<canonical_refs>
## Canonical References

- `.planning/PROJECT.md` — 100% controller-driven zero-keyboard/mouse couch loop, dual overlay + expandable full-screen hub.
- `.planning/REQUIREMENTS.md` — Phase 5 requirements (`UI-02`, `UI-03`, `SESS-01`, `SESS-02`, `SESS-03`, `SESS-04`).
- `.planning/ROADMAP.md` — Phase 5 goal, `Mode: mvp`, and 5 observable success criteria.
- `.planning/research/SUMMARY.md` & `.planning/research/ARCHITECTURE.md` — Auxiliary `NSPanel` screen-frame expansion (never `toggleFullScreen`), 3-tier Steam attribution, `SessionOrchestrator` lifecycle.
- `.planning/research/PITFALLS.md` — Pitfall 4 (never `toggleFullScreen`, active-screen wake clamping) & Pitfall 7 (`steam_osx` PID drift, preserving Steam Cloud sync).
- `GEMINI.md` — Swift 6.1.2 / `MacOSX15.5.sdk` compatibility, zero deprecated APIs, zero `print()`, Swift Testing, LF line endings.

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets (Verified from Phases 1–4)
- `Packages/MacGameBar/Sources/MacGameBarCore/Engine/FocusNavigationEngine.swift` & `AppStateMachine.swift` — Already support `.fullScreenHub` presentation mode, 2D grid navigation, `LB`/`RB` tab cycling, `Y` expand toggle, `B` collapse/dismiss, and strict modal focus trapping!
- `Packages/MacGameBar/Sources/MacGameBarCore/Models/GameCatalogModels.swift` & `XboxPlayModels.swift` — Existing `GameCatalogItem`, `GameEcosystem`, `XboxActiveStreamSession`, and `LaunchProgressState`.
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Overlay/OverlayPanelController.swift` — Auxiliary `GameOverlayPanel` ready for smooth `activeScreen.frame` expansion (`setPresentation`).
- `Packages/MacGameBar/Sources/MacGameBarUI/Components/GameCoverCardView.swift`, `FocusRingModifier.swift`, `XboxGlyphPromptBar.swift`, `OverlayConfirmationModalView.swift` — Reusable 10-foot UI building blocks for both Compact Bar and Full-Screen Hub.

</code_context>

<specifics>
## Specific Ideas

- Keep all Phase 5 code 100% compatible with **Apple Swift 6.1.2 CLT + `MacOSX15.5.sdk`** on `ssh macmini`.
- Keep the live header clock powered by a lightweight SwiftUI `TimelineView(.periodic(from: .now, by: 30))` rendered ONLY inside the visible overlay view hierarchy so zero timers tick when the panel is ordered out.

</specifics>

<deferred>
## Deferred Ideas

- Guided First-Run Onboarding Wizard & Sparkle/notarized DMG/Homebrew Cask release pipeline — Phase 6 (`ONBD-01`, `ONBD-02`).

</deferred>

---

*Phase: 05-unified-couch-hub-session-lifecycle-control*
*Context gathered: 2026-12-03*
