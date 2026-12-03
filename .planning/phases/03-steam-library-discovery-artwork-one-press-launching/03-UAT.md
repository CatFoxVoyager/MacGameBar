---
status: testing
phase: 03-steam-library-discovery-artwork-one-press-launching
source: [03-01-PLAN.md, 03-02-PLAN.md, 03-03-PLAN.md]
started: "2026-12-03T11:34:56Z"
updated: "2026-12-03T11:34:56Z"
---

## Current Test

number: 1
name: Cold-Start & Warm Steam Big Picture One-Press Launch & Foreground Handoff (STEAM-01, D-06)
expected: |
  With Steam completely quit on the Apple Silicon Mac mini, summon MacGameBar with the Xbox controller, navigate to the Steam Big Picture card (showing "Ready"), and press A once. Verify the centered translucent launch progress banner ("Starting Steam Big Picture..." + "Waiting for Steam to start and take focus...") appears while Steam cold-starts, Steam Big Picture opens and comes cleanly to the foreground (without Finder or the previous app pulling focus back when MacGameBar dismisses), and pressing A on Steam Big Picture again while Steam is already running immediately foregrounds Big Picture cleanly.
awaiting: physical Mac mini Steam session

## Tests

### 1. Cold-Start & Warm Steam Big Picture One-Press Launch & Foreground Handoff (STEAM-01, D-06)
expected: With Steam quit, pressing `A` once on **Steam Big Picture** displays the high-contrast `"Starting Steam Big Picture..."` cold-start progress banner, launches `steam://open/bigpicture`, waits for `com.valvesoftware.steam` to appear, activates Steam into the foreground (`runningApp.activate()`), and dismisses MacGameBar via `hide(restorePreviousApp: false)` without restoring the prior frontmost app over Steam. Repeating with Steam already running immediately opens/foregrounds Big Picture cleanly.
result: [pending]

### 2. Multi-Drive Steam Discovery, Live Watcher/Rescan, Empty State & Recent Sorting (STEAM-02, D-01, D-02, D-07)
expected: On a fresh Steam install with zero installed titles (as currently observed on `macmini`), MacGameBar displays the focusable `"No Installed Steam Games Found"` empty-state card (`steam.empty-rescan`) so gamepad focus never stalls. After signing into Steam and installing one or more games (including optional external `/Volumes/...` SSD library), `DispatchSource` watching or pressing `X` (`Rescan`) automatically discovers only fully installed games (`StateFlags & 4`, excluding `228980` redistributables/tools/soundtracks), updates the `Steam Library` strip and count badge without losing focus, and sorts recently played or locally launched titles first.
result: [pending]

### 3. Live Steam Box Art Rendering, Offline Typographic Fallback & One-Press Game Launch (STEAM-03, D-04, D-05, D-06)
expected: Discovered Steam games render crisp 10-foot portrait cover art (`112x158pt`) loaded off-main-actor from `appcache/librarycache/` (hashed or legacy flat layout) or lazily cached from Steam CDN (`~/Library/Caches/com.macgamebar.MacGameBar/artwork/<AppID>.jpg`) with smooth horizontal `ScrollViewReader` focus tracking and no clipped focus rings; when artwork is unavailable/offline, the deterministic tinted typographic fallback tile renders legibly. Pressing `A` once on any game card displays `"Launching <Title>..."`, triggers `steam://rungameid/<AppID>`, immediately promotes the title to the front of Recent, and dismisses MacGameBar cleanly so the launched Steam game takes foreground focus.
result: [pending]

## Summary

total: 3
passed: 0
issues: 0
pending: 3
skipped: 0
blocked: 0

## Gaps
