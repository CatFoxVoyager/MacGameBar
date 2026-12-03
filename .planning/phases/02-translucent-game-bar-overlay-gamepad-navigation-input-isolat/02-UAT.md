---
status: testing
phase: 02-translucent-game-bar-overlay-gamepad-navigation-input-isolat
source: [02-01-PLAN.md, 02-02-PLAN.md, 02-03-PLAN.md]
started: "2026-12-03T11:01:42Z"
updated: "2026-12-03T11:01:42Z"
---

## Current Test

number: 1
name: Full-Screen Space Overlay Z-Order & Metal Direct-to-Display Restoration (UI-01, D-01, D-02, D-03, D-04)
expected: |
  Summoning MacGameBar over desktop, a native macOS Full-Screen Space (e.g., Safari or native fullscreen app), and a borderless/fullscreen Metal game floats the translucent HUD centered on the active screen with zero macOS Space switch (even if Settings was previously opened). Dismissing via B, Guide, or Escape orders out the panel cleanly (`orderOut(nil)`), returns focus to the previous frontmost app/game, and restores full Direct-to-Display Metal frame pacing with no residual hitch or flicker.
awaiting: physical Mac mini hardware session

## Tests

### 1. Full-Screen Space Overlay Z-Order & Metal Direct-to-Display Restoration (UI-01, D-01, D-02, D-03, D-04)
expected: Summoning MacGameBar via Xbox Guide, `View + Menu`, or MenuBar "Show Game Bar Overlay" floats the translucent dark HUD over desktop, native macOS Full-Screen Spaces, and a live Metal game without triggering a macOS Space switch (including after opening Settings). Dismissing via `B`, Guide, or Escape cleanly removes the panel (`orderOut(nil)`), restores focus to the underlying app/game, and preserves Direct-to-Display Metal frame pacing. Enabling **Elevated Overlay Level (.screenSaver)** in Settings raises the panel above aggressive fullscreen Metal windows if needed.
result: [pending]

### 2. Physical Xbox Controller 100% Spatial Navigation, Repeat & Modal Focus Trap (INPUT-03, D-05, D-06)
expected: Using only a physical Xbox controller (zero keyboard/mouse), navigate Active Session strip and 2x2 Quick Launchers grid with D-pad and Left Stick (slight stick drift stays ignored, near-cardinal tilts move cleanly without diagonal hops, holding a direction repeats smoothly after ~400ms at ~100ms intervals), cycle sections with `LB`/`RB`, toggle Compact Bar <-> Expanded Hub with `Y` (and collapse with `B`), press `A`/`X` to open the confirmation modal (defaulting focus to Cancel), verify D-pad/stick/`LB`/`RB` stay strictly trapped inside the modal, and confirm pressing `B` or Confirm restores exact prior focus without dismissing the overlay.
result: [pending]

### 3. Zero Ghost Inputs & 120ms Input Drain Guard Under Live Gameplay (INPUT-04, D-02, D-03, D-06)
expected: While a live game or gamepad-listening app is active in the foreground, press Guide or `View + Menu` to summon MacGameBar, navigate across tiles, open and dismiss the confirmation modal, and dismiss the overlay with `B` (including rapid button presses during open/close transitions). Verify zero D-pad, stick, `A`, `B`, `X`, `Y`, or bumper presses leak into the underlying game/app while the overlay is open or during the ~120ms open/close drain windows, and verify normal gameplay input resumes cleanly immediately after dismissal.
result: [pending]

### 4. 10-Foot Readability, Persistent Xbox Glyphs & Audio/Haptic Focus Feedback (UI-04, D-07, D-08)
expected: From couch viewing distance (8-10 feet), verify dark `NSVisualEffectView(.hudWindow)` translucency, unmistakable 106% scale accent focus rings, accurate controller telemetry + live clock in the header, and context-sensitive bottom Xbox glyph bar (`[A]`, `[B]`, `[X]`, `[Y]`) updating dynamically as focus moves between tiles, Expanded Hub, and confirmation modals. Confirm subtle `NSSound` focus/confirm/back ticks and Bluetooth Xbox controller `CoreHaptics` transient pulses play when enabled (default ON), gracefully no-op over USB-C without lag/crash, and silence immediately when toggled OFF in Settings (persisting across app relaunch).
result: [pending]

## Summary

total: 4
passed: 0
issues: 0
pending: 4
skipped: 0
blocked: 0

## Gaps
