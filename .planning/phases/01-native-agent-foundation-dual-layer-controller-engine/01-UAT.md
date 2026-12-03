---
status: testing
phase: 01-native-agent-foundation-dual-layer-controller-engine
source: [01-05-PLAN.md]
started: "2026-12-03T10:22:00Z"
updated: "2026-12-03T10:22:00Z"
---

## Current Test

number: 1
name: Persistent Local Dev Certificate & Menu-Bar Agent (AGENT-01, D-09)
expected: |
  setup-dev-cert.sh creates MacGameBarDev; after setting Always Trust (Code Signing) in Keychain Access, dev-run.sh launches MacGameBar strictly in the menu bar (no Dock / Cmd+Tab icon) and Input Monitoring TCC stays Granted across rebuilds.
awaiting: physical Mac mini hardware session

## Tests

### 1. Persistent Local Dev Certificate & Menu-Bar Agent (AGENT-01, D-09)
expected: MacGameBar runs solely in menu bar (outline icon when idle), Input Monitoring persists across `./scripts/dev-run.sh` rebuilds when signed with `MacGameBarDev`.
result: [pending]

### 2. Bluetooth 5.x (0x0C/0x0223) & USB-C Guide Button Capture (INPUT-01, D-06, D-07)
expected: Short Guide press (<500ms) logs `Guide Short` once; long hold (>=500ms) logs `Guide Long` once at ~500ms; USB-C shows `USB` badge and triggers from background app; 2nd controller takes `Active` on press.
result: [pending]

### 3. Configurable 250ms Fallback Chord Under Contention (INPUT-02, D-04, D-05)
expected: Quick tap `View + Menu` (<250ms) does not fire; ~300ms hold fires `Chord: View + Menu` even when Finder/Steam is focused; switching presets (`LB + RB + Menu`, `Disabled`) updates behavior live.
result: [pending]

### 4. Silent Sleep/Wake & Bluetooth Power-Cycle Reconnect (AGENT-03, D-08)
expected: Powering off controller reverts icon silently to outline; powering back on or waking Mac mini from Sleep automatically re-attaches Guide & chord triggers without restarting MacGameBar.
result: [pending]

### 5. Opt-In Launch at Login Reboot Test (AGENT-02, D-03)
expected: Installed in `/Applications/MacGameBar.app`, Launch at Login defaults OFF; enabling it (and approving in System Settings if `.requiresApproval`) auto-starts MacGameBar silently after logout/reboot.
result: [pending]

## Summary

total: 5
passed: 0
issues: 0
pending: 5
skipped: 0
blocked: 0

## Gaps
