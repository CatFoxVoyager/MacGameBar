---
status: testing
phase: 05-unified-couch-hub-session-lifecycle-control
source: [05-01-PLAN.md, 05-02-PLAN.md, 05-03-PLAN.md]
started: "2026-12-03T12:53:00Z"
updated: "2026-12-03T12:53:00Z"
---

## Current Test

number: 1
name: Y Full-Screen Hub Expansion, LB/RB Tab Switching, 2D Grid Scrolling & B Collapse/Dismiss with Zero Space Switch (UI-03, D-03, D-04)
expected: |
  On the Apple Silicon Mac mini with an Xbox controller connected, summon MacGameBar over both the macOS desktop and an active full-screen app/game. Press `Y` (or activate the **Full-Screen Hub** shortcut tile) and confirm the SAME auxiliary `GameOverlayPanel` animates smoothly (`~0.22s`) to borderless overscan-safe screen bounds (`activeScreen.frame`) with **zero macOS Space switch**. Press `LB`/`RB` to cycle cleanly with wrap-around across **Continue Playing**, **Steam Library**, **Xbox Play**, and **Active Sessions**, traverse the 5-column cover-art grid and 2-column Active Sessions grid with D-pad and Left Stick confirming `ScrollViewReader` smoothly auto-scrolls off-screen cards into view, then press `B` once to collapse smoothly back to Compact Bar and `B` a second time to dismiss cleanly back to the underlying app.
awaiting: physical Mac mini couch controller session

## Tests

### 1. Y Full-Screen Hub Expansion, LB/RB Tab Switching, 2D Grid Scrolling & B Collapse/Dismiss with Zero Space Switch (UI-03, D-03, D-04)
expected: Pressing `Y` from Compact Bar animates the same auxiliary `GameOverlayPanel` smoothly into the 10-foot `FullScreenHubView` (`activeScreen.frame` with 24pt overscan padding) without triggering a macOS Space switch over desktop or native Full-Screen Spaces. Pressing `LB` and `RB` cycles cleanly with wrap-around across `Continue Playing`, `Steam Library`, `Xbox Play`, and `Active Sessions`. D-pad and Left Stick traverse the 5-column library `LazyVGrid` and 2-column Active Sessions `LazyVGrid` 1:1 with `ScrollViewReader` auto-scrolling focused cards cleanly. Pressing `B` once collapses smoothly back to Compact Bar, and pressing `B` again dismisses MacGameBar cleanly with zero ghost inputs.
result: [pending]

### 2. Multi-Session Tracking & One-Press Switching via Active Sessions Strip (Xbox Play <-> Steam Game) (SESS-01, SESS-02, UI-02, D-05, D-06)
expected: Launch an Xbox Play stream (Cloud Gaming or Remote Play) and an installed Steam game (testing native arm64, Rosetta 2, or Wine/CrossOver if available). Summon MacGameBar and verify both running sessions appear simultaneously in `ActiveSessionStripView` (both the Compact Bar horizontal strip and the Full-Screen Hub `Active Sessions` tab) with live indicator dots and unambiguous ecosystem badges. Focus either session card with the controller and press `A` once: MacGameBar hides cleanly and immediately activates/resumes the selected Xbox stream or Steam game without touching a keyboard or mouse. Repeat to switch back and forth between the Xbox stream and Steam game cleanly.
result: [pending]

### 3. Graceful Quit (`X` -> Cancel-Default Modal -> Confirm) + 5s Unresponsive Force-Quit Escalation & Steam Cloud Protection (SESS-03, D-05, D-06)
expected: Focus an active Steam game or Xbox stream in the Active Sessions strip and press `X`. Verify the focus-trapped **Quit** confirmation modal opens with focus strictly on **Cancel** by default (pressing `A` immediately or pressing `B` cancels cleanly without quitting). Re-open with `X`, move focus right to **Quit Game** / **End Stream**, and press `A` to confirm responsive graceful termination (`terminate()` / stream close). Next, test an unresponsive Steam game process (e.g., pause a launched game PID via `kill -STOP <game_pid>`): after confirming graceful Quit, wait 5 seconds and confirm MacGameBar escalates to the focus-trapped **Force Quit** confirmation modal defaulting focus strictly to **Cancel**. Confirming Force Quit terminates ONLY the game PID while `com.valvesoftware.steam` / `steam_osx` stays running uninterrupted so Steam Cloud sync completes cleanly.
result: [pending]

### 4. Natural Game / Stream Exit Auto-Returning to Compact Overlay (SESS-04, D-06)
expected: Launch an installed Steam game or Xbox Play stream from MacGameBar so the overlay hides cleanly. While playing (with MacGameBar hidden), exit the Steam game naturally via its in-game Quit menu—and separately close an active Xbox Play stream window—without pressing Xbox Guide or the fallback chord. Confirm MacGameBar automatically returns to the foreground in Compact Bar presentation displaying `"Returned to MacGameBar — <Title> closed"` with active controller focus so the couch user is never stranded on the macOS desktop.
result: [pending]

### 5. Live Controller Battery Indicator, Visible-Only Clock & Unified Continue Playing Row (UI-02, D-01, D-02)
expected: Connect an Xbox wireless controller and summon MacGameBar. Verify both the Compact Bar header and Full-Screen Hub header display the connected controller name, transport (`BT`/`USB`), live battery icon + percentage pill, live Active Sessions count pill (when sessions are active), and current local clock updating while visible. Dismiss MacGameBar and inspect Activity Monitor to confirm idle CPU returns to ~0% (verifying `TimelineView(.periodic(from: .now, by: 30))` is unmounted when hidden). Launch a mix of Steam games, Steam Big Picture, and Xbox Cloud/Remote Play and confirm the Compact Bar **Continue Playing** row merges recent Steam and Xbox Play items ordered strictly by most-recent launch timestamp descending (and falls back cleanly to Steam Big Picture + Xbox Cloud + Xbox Remote Play + alphabetical Steam games when history is empty).
result: [pending]

## Summary

total: 5
passed: 0
issues: 0
pending: 5
skipped: 0
blocked: 0

## Gaps
