---
status: testing
phase: 04-xbox-play-cloud-gaming-remote-play-guide-arbitration
source: [04-01-PLAN.md, 04-02-PLAN.md, 04-03-PLAN.md]
started: "2026-12-03T12:08:20Z"
updated: "2026-12-03T12:08:20Z"
---

## Current Test

number: 1
name: Xbox Cloud Gaming Chromeless Full-Screen Launch, Persistent Microsoft OAuth & Controller/Rumble Passthrough (XBOX-01, D-01, D-02, D-03)
expected: |
  On the Apple Silicon Mac mini with an Xbox controller connected, summon MacGameBar, focus **Xbox Cloud Gaming** (displaying resolved runtime badge `WebKit` when no Chromium browser is installed, or `Edge`/`Chrome` when installed), and press `A` once. Complete Microsoft OAuth/MFA sign-in (verifying popup authentication preserves `window.opener` and returns focus cleanly to `xbox.com/play`), verify chromeless screen-filling full-screen playback with autoplay audio and full controller + rumble passthrough inside a game stream, then quit MacGameBar and reboot macOS to confirm Microsoft sign-in persists automatically without re-authenticating.
awaiting: physical Mac mini Xbox Play session

## Tests

### 1. Xbox Cloud Gaming Chromeless Full-Screen Launch, Persistent Microsoft OAuth & Controller/Rumble Passthrough (XBOX-01, D-01, D-02, D-03)
expected: Pressing `A` once on **Xbox Cloud Gaming** launches `https://www.xbox.com/play` directly into a chromeless full-screen session (`WKWebViewSessionRunner` borderless key-capable window on the zero-Chromium Mac mini, or isolated `ChromiumAppModeSessionRunner` `--app --start-fullscreen --user-data-dir=~/Library/Application Support/MacGameBar/XboxProfile` when Edge/Chrome is installed). Microsoft OAuth/MFA sign-in completes cleanly (no broken popups), audio plays without requiring a click, Xbox controller input and rumble pass through to cloud gameplay, and Microsoft sign-in persists across app restarts and full macOS reboot.
result: [pending]

### 2. Xbox Remote Play Local Network Privacy Prompt, Sleep-Wake Diagnostics & Chromeless Console Stream (XBOX-02, D-05, D-08)
expected: Pressing `A` on **Xbox Remote Play** (or `X` for `Check Network`) probes the local network via `RemotePlayDiagnosticsService` (`NWBrowser` per Apple TN3179) and triggers macOS 15+ Local Network permission using `NSLocalNetworkUsageDescription`. When Local Network access is denied, `RemotePlayDiagnosticBannerView` appears with controller-navigable `Open Local Network Settings`, `Retry`, and `Dismiss` actions (zero `@FocusState`). When the console is unreachable, `Retry`, `Launch Anyway`, and `Dismiss` work purely by controller. With Local Network allowed and a home Xbox in Sleep power mode, MacGameBar displays the wake status (`15–30s`), wakes the console, and opens `https://www.xbox.com/remoteplay` into a chromeless full-screen controller-ready stream with rumble passthrough.
result: [pending]

### 3. Pluggable Streaming Runtime Selection (`Auto` -> Built-in WebKit Fallback, Chromium App Mode & Optional Greenlight Sidecar) (XBOX-03, D-01, D-02, D-03, D-04, D-08)
expected: Open **Settings → Xbox Play**. On the current zero-Chromium Mac mini, `Auto (Recommended)` displays Active Runtime `Built-in WebKit` and Detected Browsers `None installed — using Built-in WebKit`, while Compact Overlay tiles display the `WebKit` badge. After installing Microsoft Edge or Google Chrome (or optional `/Applications/Greenlight.app`) and clicking `Refresh`, `Auto (Recommended)` automatically upgrades to `<Browser> (App Mode)` with isolated `0o700` `~/Library/Application Support/MacGameBar/XboxProfile`, and explicit switching between `Auto`, `Chromium App Mode`, `Built-in WebKit`, and `Greenlight` persists across restarts with clear fallback messaging when a requested runtime is absent.
result: [pending]

### 4. In-Stream Context-Aware Guide Button Arbitration & 4.5s First-Launch Hint Badge (XBOX-04, D-06, D-07)
expected: Upon entering an active Xbox Cloud Gaming or Xbox Remote Play stream for the first time (with `Show Xbox Stream Guide Hint` enabled), a passive top-center `.nonactivatingPanel` HUD badge (`"Xbox Stream Controls"` / `"Short Guide: Xbox Dashboard  •  Hold Guide or View + Menu: MacGameBar"`) appears for `4.5s` without stealing focus from the stream. While the Xbox stream is active and MacGameBar is hidden, a **short Xbox Guide press (`<500ms`)** passes through cleanly to open the in-stream Xbox Dashboard (MacGameBar does NOT appear), while **holding Guide (`>=500ms`)** or pressing **`View + Menu` (250ms)** summons MacGameBar over the stream showing live Active Session status (`Live` pill + arbitration reminder). Pressing Guide or `B` while MacGameBar is visible dismisses cleanly back into the active Xbox stream, and toggling `Show Xbox Stream Guide Hint` or clicking `Preview Hint Badge` in Settings behaves as expected.
result: [pending]

## Summary

total: 4
passed: 0
issues: 0
pending: 4
skipped: 0
blocked: 0

## Gaps
