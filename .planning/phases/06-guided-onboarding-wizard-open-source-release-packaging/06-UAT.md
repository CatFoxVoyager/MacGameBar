---
status: testing
phase: 06-guided-onboarding-wizard-open-source-release-packaging
source: [06-01-PLAN.md, 06-02-PLAN.md, 06-03-PLAN.md]
started: "2026-12-03T13:32:35Z"
updated: "2026-12-03T13:32:35Z"
---

## Current Test

number: 1
name: First-Run Onboarding Wizard Auto-Launch, /Applications Warning vs Check & Re-Run Entry Points (ONBD-01, D-01, D-02, D-03)
expected: |
  On the Apple Silicon Mac mini, reset onboarding state (`defaults delete com.macgamebar.MacGameBar com.macgamebar.onboarding.hasCompletedOnboarding` if previously set) and ensure `MACGAMEBAR_SKIP_ONBOARDING` is unset. Launch `dist/MacGameBar.app` (outside `/Applications`) and verify the centered `680x560` **MacGameBar Setup** wizard opens automatically on Step 1 (**Install Location**) showing the current bundle path, an amber **Move MacGameBar to Applications** warning banner, and a working **Open /Applications** button that opens `/Applications` in Finder. Later, when launched from `/Applications/MacGameBar.app`, confirm Step 1 displays the green **Installed in Applications** checkmark card instead. Confirm **Setup Wizard…** in the Menu Bar popover and **Re-run Setup Wizard…** in Settings reopen the wizard cleanly at Step 1 without erasing previously acknowledged conflict toggles.
awaiting: physical Mac mini GUI session

## Tests

### 1. First-Run Onboarding Wizard Auto-Launch, `/Applications` Warning vs Check & Re-Run Entry Points (ONBD-01, D-01, D-02, D-03)
expected: With `com.macgamebar.onboarding.hasCompletedOnboarding` cleared and `MACGAMEBAR_SKIP_ONBOARDING` unset, launching `dist/MacGameBar.app` automatically opens the centered `680x560` **MacGameBar Setup** window on Step 1 showing the amber outside-`/Applications` warning card and a working **Open /Applications** button. Launching `/Applications/MacGameBar.app` shows the green **Installed in Applications** checkmark card. Clicking **Setup Wizard…** in the Menu Bar popover or **Re-run Setup Wizard…** in Settings re-opens the wizard cleanly at Step 1 while preserving prior conflict acknowledgments. Launching with `MACGAMEBAR_SKIP_ONBOARDING=1` suppresses first-run auto-presentation cleanly.
result: [pending]

### 2. Live 1.5s Input Monitoring & Accessibility Permission Polling Without Restart + Zero Idle CPU on Close (ONBD-01, D-02, D-03)
expected: Advance to Step 2 (**macOS Permissions**) and confirm the Privacy First note card and `"Checking live every 1.5s"` indicator are visible. Click **Request Access** and **Open System Settings** for both **Input Monitoring (Required)** and **Accessibility (Recommended)** and confirm macOS opens the respective Privacy & Security panes. Toggle **Input Monitoring** and **Accessibility** ON for MacGameBar in System Settings while keeping the wizard window open: confirm both status badges transition live to green **Granted** within ~1.5 seconds without restarting MacGameBar, and verify passive Xbox Guide HID monitoring becomes active immediately upon Input Monitoring grant. Close the wizard window (via red close button or `Finish Setup`) and confirm MacGameBar returns silently to menu-bar `.accessory` mode (no Dock icon) and Activity Monitor shows idle CPU returning to ~0% (confirming the 1.5s polling `Task` cancelled cleanly).
result: [pending]

### 3. Guide Button Conflicts Checklist, Launch at Login (`SMAppService.mainApp`) & Completion Persistence (ONBD-01, D-02, D-03)
expected: Advance to Step 3 (**Guide Button Conflicts**), click **Open Game Controllers Settings**, verify System Settings opens the Game Controllers pane, and toggle both the macOS Game Controllers shortcut and Steam Controller Guide Chord acknowledgment checkboxes. Advance to Step 4 (**Launch at Login & Ready**), toggle **Launch MacGameBar at Login** (confirming inline `.requiresApproval` helper & **Open Login Items Settings** button appear if macOS requires approval), verify the live **Xbox Controller Detection** card updates when an Xbox controller connects/disconnects, and click **Finish Setup**. Quit and relaunch MacGameBar: confirm it starts silently in the menu bar without re-opening the wizard automatically (`hasCompletedOnboarding == true`), and confirm reopening the wizard via Settings still retains both conflict acknowledgment checkboxes.
result: [pending]

### 4. Drag-to-Applications Installation from `dist/MacGameBar-0.1.0-arm64.dmg` & Clean Launch (ONBD-02, D-04)
expected: On the Apple Silicon Mac mini, double-click `dist/MacGameBar-0.1.0-arm64.dmg` in Finder. Confirm the mounted volume opens cleanly showing **MacGameBar.app** alongside the **Applications** symlink. Drag **MacGameBar.app** onto **Applications**, eject the DMG volume, clear the Gatekeeper quarantine flag for the local ad-hoc build if prompted (`xattr -cr /Applications/MacGameBar.app`), and launch `/Applications/MacGameBar.app`. Verify Step 1 of the Setup Wizard reports green **Installed in Applications**, Settings → **Check for Updates…** opens the GitHub Releases fallback cleanly in the CLT build, and summoning the Game Bar overlay with an Xbox controller works normally.
result: [pending]

### 5. (Optional / Public Release) Tagged GitHub Release with Developer ID, `notarytool` Notarization & Sparkle EdDSA Secrets (ONBD-02, D-04)
expected: When ready to publish a public release: (a) generate a Sparkle EdDSA keypair via `generate_keys` and replace `SUPublicEDKey` in `App/Info.plist` with the public key, (b) configure `DEVELOPER_ID_CERT_P12`, `DEVELOPER_ID_CERT_PASSWORD`, `DEVELOPER_ID_IDENTITY`, `APPLE_ID`, `APPLE_TEAM_ID`, `APPLE_APP_PASSWORD`, and `SPARKLE_ED_KEY` in GitHub Actions Secrets (note: if enabling `create-dmg` locally, pass a dedicated folder containing only `MacGameBar.app` or set `MACGAMEBAR_USE_HDIUTIL=1` per the warning in `06-VERIFICATION.md`), (c) push tag `v0.1.0` (or run `.github/workflows/release.yml` via `workflow_dispatch`). Confirm the `macos-26` workflow builds `MacGameBar.app` via XcodeGen with embedded `Sparkle.framework`, signs with Developer ID (`--options runtime --timestamp`), notarizes and staples the DMG via `xcrun notarytool`/`stapler`, signs `appcast.xml` with `sparkle:edSignature`, and publishes `MacGameBar-0.1.0-arm64.dmg`, `SHA256SUMS.txt`, and `appcast.xml`. Download the published DMG on a clean Apple Silicon Mac, confirm Gatekeeper opens it without `xattr -cr`, and confirm **Settings → Check for Updates…** invokes Sparkle (`Sparkle Auto-Updater`).
result: [pending]

## Summary

total: 5
passed: 0
issues: 0
pending: 5
skipped: 0
blocked: 0

## Gaps
