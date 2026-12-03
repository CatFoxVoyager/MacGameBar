---
phase: 06-guided-onboarding-wizard-open-source-release-packaging
verified: 2026-12-03T13:32:35Z
status: human_needed
score: 16/19 must-haves verified
covered_files:
  - ".github/workflows/ci.yml"
  - ".github/workflows/release.yml"
  - ".planning/phases/06-guided-onboarding-wizard-open-source-release-packaging/06-01-PLAN.md"
  - ".planning/phases/06-guided-onboarding-wizard-open-source-release-packaging/06-01-SUMMARY.md"
  - ".planning/phases/06-guided-onboarding-wizard-open-source-release-packaging/06-02-PLAN.md"
  - ".planning/phases/06-guided-onboarding-wizard-open-source-release-packaging/06-02-SUMMARY.md"
  - ".planning/phases/06-guided-onboarding-wizard-open-source-release-packaging/06-03-PLAN.md"
  - ".planning/phases/06-guided-onboarding-wizard-open-source-release-packaging/06-03-SUMMARY.md"
  - "App/Info.plist"
  - "Packages/MacGameBar/Sources/MacGameBarCore/Models/AgentDiagnostics.swift"
  - "Packages/MacGameBar/Sources/MacGameBarCore/Onboarding/OnboardingModels.swift"
  - "Packages/MacGameBar/Sources/MacGameBarCore/Onboarding/OnboardingStateMachine.swift"
  - "Packages/MacGameBar/Sources/MacGameBarCore/Protocols/AgentServiceProtocols.swift"
  - "Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift"
  - "Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/PermissionsService.swift"
  - "Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/UpdateService.swift"
  - "Packages/MacGameBar/Sources/MacGameBarMacOS/Windowing/OnboardingWindowController.swift"
  - "Packages/MacGameBar/Sources/MacGameBarUI/MacGameBarAppShell.swift"
  - "Packages/MacGameBar/Sources/MacGameBarUI/MenuBarPopoverView.swift"
  - "Packages/MacGameBar/Sources/MacGameBarUI/Onboarding/OnboardingWizardView.swift"
  - "Packages/MacGameBar/Sources/MacGameBarUI/SettingsView.swift"
  - "Packages/MacGameBar/Tests/MacGameBarCoreTests/OnboardingStateMachineTests.swift"
  - "README.md"
  - "packaging/homebrew/macgamebar.rb"
  - "project.yml"
  - "scripts/release-dmg.sh"
covered_digest: "v4:sha256:9a6b9e9b7bca42ce740f892afc841390ed8f04c6f3c983c30d1d17b222da895b"
behavior_unverified: 3
overrides_applied: 0
behavior_unverified_items:
  - truth: "SC-1 (Physical Mac mini First-Run Guided Onboarding Wizard, Live 1.5s Permission Transitions & Re-Run Entry Points): On first run, the Onboarding Wizard auto-launches, flags non-/Applications placement vs green check in /Applications, live-polls Input Monitoring and Accessibility every 1.5s without app restart (cancelling immediately on close), walks through macOS Game Controllers and Steam conflict checklists, toggles Launch at Login, and re-opens cleanly from Menu Bar and Settings"
    test: "On the Apple Silicon Mac mini (with onboarding UserDefaults cleared and MACGAMEBAR_SKIP_ONBOARDING unset), launch MacGameBar from dist/MacGameBar.app first to verify auto-launch and amber /Applications warning + Open /Applications button, then toggle Input Monitoring and Accessibility in System Settings while the wizard stays open to verify live 1.5s status transitions without restarting MacGameBar, complete the Game Controllers & Steam checklist and Launch at Login step, click Finish Setup, confirm idle CPU drops to ~0% after closing, and re-open from Menu Bar (Setup Wizard...) and Settings (Re-run Setup Wizard...) (06-UAT.md Tests #1–#3)"
    expected: "Wizard opens automatically in a centered 680x560 window, displays amber move guidance outside /Applications and green checkmark inside /Applications, reflects Input Monitoring and Accessibility grants within ~1.5s without restart (activating passive HID monitoring automatically), persists conflict acknowledgments and completion across relaunch, stops polling immediately on close, and returns silently to menu-bar accessory mode."
    why_human: "Requires physical macOS WindowServer GUI rendering, live System Settings TCC grant transitions, Activity Monitor idle CPU observation after window close, and interactive UserDefaults persistence checks (tracked as [pending] in 06-UAT.md)."
  - truth: "SC-2a (Physical Mac mini DMG Drag-to-Applications Install & Clean Launch): User opens dist/MacGameBar-0.1.0-arm64.dmg in Finder, drags MacGameBar.app into /Applications, clears ad-hoc quarantine if applicable, and launches MacGameBar cleanly from /Applications"
    test: "Open dist/MacGameBar-0.1.0-arm64.dmg on the Apple Silicon Mac mini in Finder, drag MacGameBar.app onto the /Applications symlink, eject the DMG, clear quarantine for the ad-hoc build if prompted (xattr -cr /Applications/MacGameBar.app), and launch /Applications/MacGameBar.app confirming Step 1 of the Setup Wizard shows the green 'Installed in Applications' state and the menu-bar icon & controller overlay operate cleanly (06-UAT.md Test #4)"
    expected: "DMG mounts cleanly in Finder with MacGameBar.app and /Applications symlink; dragging into /Applications copies cleanly; launching from /Applications reports 'Installed in Applications' with green checkmark and full agent functionality."
    why_human: "Requires physical Finder DMG mount/drag interaction and live GUI launch from /Applications on the Apple Silicon Mac mini (tracked as [pending] in 06-UAT.md)."
  - truth: "SC-2b (Production Public Release: GitHub Actions macos-26 XcodeGen + Sparkle 2.10.1 Build, Developer ID Signing, Apple notarytool Notarization & Sparkle EdDSA Appcast): Tagging a GitHub Release with Apple Developer ID, notarytool, and Sparkle EdDSA secrets produces a notarized DMG, signed appcast.xml, and Sparkle-enabled MacGameBar.app"
    test: "When ready to publish publicly, generate a Sparkle EdDSA keypair, commit SUPublicEDKey to App/Info.plist, configure DEVELOPER_ID_CERT_P12 / DEVELOPER_ID_CERT_PASSWORD / DEVELOPER_ID_IDENTITY / APPLE_ID / APPLE_TEAM_ID / APPLE_APP_PASSWORD / SPARKLE_ED_KEY in GitHub Actions Secrets, push tag v0.1.0 (or dispatch release.yml), and verify the downloaded DMG passes Gatekeeper without xattr -cr and Settings -> Check for Updates uses Sparkle (06-UAT.md Test #5)"
    expected: "GitHub Actions macos-26 release workflow builds with Sparkle.framework embedded, signs with Developer ID (--options runtime --timestamp), notarizes and staples the DMG via notarytool/stapler, signs appcast.xml with sparkle:edSignature, and publishes DMG + SHA256SUMS.txt + appcast.xml to GitHub Releases."
    why_human: "Requires paid Apple Developer ID signing credentials, live Apple notary service round-trip, Sparkle EdDSA production keypair, and GitHub Actions macos-26 runner execution (tracked as [pending] in 06-UAT.md; NEVER fabricated)."
human_verification:
  - test: "First-Run Onboarding Auto-Launch, /Applications Warning vs Green Check & Re-Run Entry Points (06-UAT.md #1, ONBD-01, D-01, D-02, D-03)"
    expected: "Fresh launch auto-presents the centered 680x560 OnboardingWizardView; running from dist/ shows amber warning + Open /Applications; running from /Applications shows green checkmark; Menu Bar 'Setup Wizard…' and Settings 'Re-run Setup Wizard…' reopen cleanly without erasing conflict acknowledgments."
    why_human: "Requires live macOS WindowServer GUI session and UserDefaults first-run state verification on the Apple Silicon Mac mini."
  - test: "Live 1.5s Input Monitoring & Accessibility Permission Polling Without Restart + Zero Idle Polling CPU on Close (06-UAT.md #2, ONBD-01, D-02, D-03)"
    expected: "Clicking Request Access and Open System Settings for Input Monitoring and Accessibility opens the right macOS Settings panes; toggling permissions updates wizard status pills to green Granted within ~1.5s without restarting MacGameBar (and refreshes passive HID monitoring); closing the wizard cancels polling immediately and returns silently to menu-bar accessory mode."
    why_human: "Requires live macOS TCC permission toggle transitions and Activity Monitor idle observation on the Mac mini."
  - test: "Guide Button Conflicts Checklist, Launch at Login Toggle & Completion Persistence (06-UAT.md #3, ONBD-01, D-02, D-03)"
    expected: "Open Game Controllers Settings deep-link works; macOS and Steam conflict acknowledgment checkboxes persist across relaunch; Launch at Login switch updates SMAppService.mainApp (showing approval helper if .requiresApproval); Finish Setup persists hasCompletedOnboarding=true so subsequent launches start silently in the menu bar."
    why_human: "Requires live macOS System Settings deep-link, SMAppService registration, and interactive relaunch verification."
  - test: "Drag-to-Applications Installation from dist/MacGameBar-0.1.0-arm64.dmg on Mac mini (06-UAT.md #4, ONBD-02, D-04)"
    expected: "Opening dist/MacGameBar-0.1.0-arm64.dmg in Finder shows MacGameBar.app and Applications symlink; dragging to /Applications and launching cleanly passes codesign/launch checks and reports Installed in Applications."
    why_human: "Requires physical Finder DMG mount/drag and interactive app launch from /Applications."
  - test: "Optional / Public Release: Tagged GitHub Release with Developer ID + notarytool + Sparkle EdDSA Secrets (06-UAT.md #5, ONBD-02, D-04)"
    expected: "Pushing a v*.*.* tag with configured Apple Developer ID, notarytool, and Sparkle EdDSA secrets builds via XcodeGen with embedded Sparkle 2.10.1, signs/notarizes/staples the DMG, signs appcast.xml with sparkle:edSignature, and passes Gatekeeper cleanly on macOS."
    why_human: "Requires live Apple Developer ID credentials, Apple notary service, Sparkle EdDSA production keypair, and GitHub Actions macos-26 execution."
---

# Phase 6: Guided Onboarding Wizard & Open-Source Release Packaging Verification Report

**Phase Goal:** First-time users can complete macOS permission and Guide-conflict setup effortlessly, and maintainers can build, test, sign, notarize, and ship MacGameBar releases cleanly.
**Verified:** 2026-12-03T13:32:35Z
**Status:** `human_needed` *(0 blocking gaps; 1 non-blocking packaging script warning noted in `scripts/release-dmg.sh:226-235`; all 16 automated code/test/wiring/invariant/build/codesign/DMG/checksum/appcast truths and 103/103 Swift Testing unit tests across 21 suites passed live on Apple Silicon `macmini`; 5 interactive Mac mini GUI & public release UAT checks remain `[pending]` in `06-UAT.md`)*
**Re-verification:** No — initial verification

## Goal Achievement

### Observable Truths

| # | Truth | Status | Evidence |
|---|-------|--------|----------|
| 1 | `OnboardingModels` defines `OnboardingStep` (`.installLocation`, `.permissions`, `.conflicts`, `.launchAtLogin`), `InstallLocationCategory`, `InstallLocationStatus`, `AccessibilityStatus`, `UpdateCheckCapability`, `OnboardingReadinessSummary`, and `OnboardingSnapshot` in pure Foundation-only Swift | ✓ VERIFIED | Inspected `Packages/MacGameBar/Sources/MacGameBarCore/Onboarding/OnboardingModels.swift` lines 1–197 (`import Foundation` only; all types `Sendable`; `OnboardingSnapshot.readiness` delegates to `OnboardingReadinessPolicy.evaluate(self)`). |
| 2 | `InstallLocationPolicy.evaluate(bundlePath:homeDirectory:)` normalizes trailing slashes and parent segments, accepts `/Applications/` and `~/Applications/`, rejects prefix spoofing and `..` traversal, and flags `/Volumes/` DMG mounts, `~/Downloads/`, `dist/`, and `.build/` paths with actionable move guidance without ever modifying bundles on disk | ✓ VERIFIED | Inspected `Packages/MacGameBar/Sources/MacGameBarCore/Onboarding/OnboardingStateMachine.swift` lines 3–105 (`URL(fileURLWithPath:).standardizedFileURL.path`, exact prefix checks, zero `FileManager` writes); 3 dedicated `@Test` cases in `OnboardingStateMachineTests.swift` lines 16–158 passed live on `macmini`. |
| 3 | `OnboardingReadinessPolicy` distinguishes required Input Monitoring from optional Accessibility and Launch at Login, surfaces `.requiresApproval` explicitly, and keeps `canComplete == true` so optional items never trap wizard completion | ✓ VERIFIED | Inspected `OnboardingStateMachine.swift` lines 107–176; verified in `OnboardingStateMachineTests.swift` lines 160–226 passing live on `macmini`. |
| 4 | `OnboardingStateMachine` deterministically drives bounded 4-step navigation, conflict acknowledgments, completion, and non-destructive rerun resets without AppKit or SwiftUI dependencies | ✓ VERIFIED | Inspected `OnboardingStateMachine.swift` lines 178–241; verified in `OnboardingStateMachineTests.swift` lines 228–298 passing live on `macmini`. *(Info note: `AgentCoordinator` currently manages `onboardingStep` and `settings` directly while consuming `InstallLocationPolicy` and `OnboardingReadinessPolicy`.)* |
| 5 | `AgentSettings` persists `hasCompletedOnboarding`, `macOSConflictAcknowledged`, and `steamConflictAcknowledged` (all defaulting to `false`) while preserving 100% Phase 1–5 initializer compatibility, and `ApplicationInstallLocation` delegates to `InstallLocationPolicy` | ✓ VERIFIED | Inspected `Packages/MacGameBar/Sources/MacGameBarCore/Models/AgentDiagnostics.swift` lines 39–91; verified in `OnboardingStateMachineTests.swift` lines 300–331 and existing Phase 1–5 tests (103/103 pass). |
| 6 | `PermissionsChecking` adds `accessibilityStatus()`, `requestAccessibilityAccess()`, `openAccessibilitySettings()`, and `openApplicationsFolder()` with safe default extension methods alongside the new `UpdateChecking` protocol | ✓ VERIFIED | Inspected `Packages/MacGameBar/Sources/MacGameBarCore/Protocols/AgentServiceProtocols.swift` lines 29–57; verified in `OnboardingStateMachineTests.swift` lines 332–340. |
| 7 | `PermissionsService` checks Accessibility via `AXIsProcessTrusted()`, prompts safely via `AXIsProcessTrustedWithOptions` using Swift 6 concurrency-safe `"AXTrustedCheckOptionPrompt" as CFString` (zero `kAXTrustedCheckOptionPrompt`, zero force-unwraps, zero warnings), opens Accessibility Settings (primary + fallback URLs), and opens `/Applications` via `NSWorkspace` | ✓ VERIFIED | Inspected `Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/PermissionsService.swift` lines 1–113 (line 83: `[("AXTrustedCheckOptionPrompt" as CFString): true] as CFDictionary`; 0 hits of `kAXTrustedCheckOptionPrompt`; compiles with 0 warnings on Swift 6.1.2). |
| 8 | `UpdateService` conforms to `UpdateChecking`, conditionally wraps Sparkle `SPUStandardUpdaterController` strictly under `#if canImport(Sparkle)` for XcodeGen Release builds, and falls back to opening static HTTPS `https://github.com/macgamebar/macgamebar/releases` via `NSWorkspace` in SwiftPM CLT builds | ✓ VERIFIED | Inspected `Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/UpdateService.swift` lines 1–76 (isolated `#if canImport(Sparkle)`, static `releasesURL`, zero unvalidated input interpolation). |
| 9 | `OnboardingWindowController` hosts `OnboardingWizardView` in a centered `680x560` titled `NSWindow`, activates strictly via modern `NSApp.activate()` (never deprecated `activateIgnoringOtherApps`), and returns silently to menu-bar `.accessory` operation on close via idempotent `NSWindowDelegate` cleanup | ✓ VERIFIED | Inspected `Packages/MacGameBar/Sources/MacGameBarMacOS/Windowing/OnboardingWindowController.swift` lines 1–123 (`targetSize = 680x560`, `NSApp.activate()` at line 42, `isPresented` guard at line 113, `NSApp.setActivationPolicy(.accessory)` at lines 117–119). |
| 10 | `AgentCoordinator` runs a cancellable 1.5-second permission/login-item polling `Task` strictly while the onboarding window is visible (cancelled immediately on window close and `stop()`), automatically refreshes passive HID monitoring when Input Monitoring transitions to `.granted`, auto-launches on first run unless `MACGAMEBAR_SKIP_ONBOARDING=1`, and persists onboarding flags in `UserDefaults` | ✓ VERIFIED | Inspected `Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift` lines 20–22, 243–298, 368–371, 403–405, 439–500, 1031–1041, 1717–1742 (`Task.sleep(for: .milliseconds(1500))` gated by `self.isOnboardingWindowVisible`, cancelled in `handleOnboardingWindowClosed()`, `closeOnboardingWizard()`, and `stop()`). |
| 11 | `OnboardingWizardView` delivers the 4-step English wizard (Install Location, live-polled Permissions with Privacy First note, macOS & Steam Guide Conflicts checklist, Launch at Login & Ready + live controller detection) wired in `MacGameBarAppShell` prior to `coordinator.start()`, with `Setup Wizard…` in `MenuBarPopoverView` and Accessibility, `Re-run Setup Wizard…`, and `Check for Updates…` in `SettingsView` | ✓ VERIFIED | Inspected `OnboardingWizardView.swift` (766 lines), `MacGameBarAppShell.swift` (lines 51–56), `MenuBarPopoverView.swift` (lines 266–283, 339–341), and `SettingsView.swift` (lines 171–189, 229–251, 390–415); zero `@FocusState`, zero macOS 26-only APIs, English `LocalizedStringKey` literals throughout. |
| 12 | `App/Info.plist` adds valid Sparkle keys (`SUFeedURL`, `SUEnableAutomaticChecks`, `SUPublicEDKey` public-key placeholder) and `project.yml` declares `Sparkle` (`from: 2.10.1`, `embed: true`) on the `MacGameBar` app target while `Packages/MacGameBar/Package.swift` remains strictly zero-dependency (`dependencies: []`) | ✓ VERIFIED | Inspected `App/Info.plist` lines 31–36, `project.yml` lines 11–13 & 46–48, `Packages/MacGameBar/Package.swift` line 16 (`dependencies: []`), and verified `plutil -lint` + `ruby -ryaml` live on `macmini`. |
| 13 | `scripts/release-dmg.sh` (`100755`, Unix LF) builds/signs/verifies `MacGameBar.app`, packages a drag-to-Applications DMG (`create-dmg` or native `hdiutil` fallback with `hdiutil verify`), supports `notarytool` + `stapler`, writes `SHA256SUMS.txt`, and generates `xmllint`-validated Sparkle `appcast.xml`; `packaging/homebrew/macgamebar.rb` defines a valid Apple Silicon `>= :sequoia` Homebrew Cask passing `ruby -c` | ✓ VERIFIED | Inspected `scripts/release-dmg.sh` (369 lines, git mode `100755`, LF-only) and `packaging/homebrew/macgamebar.rb` (23 lines); `bash -n` and `ruby -c` passed on `macmini`. *(Non-blocking warning on optional `create-dmg` argument at lines 226–235 documented in Anti-Patterns Found below; stock `hdiutil` path verified live by mounting DMG.)* |
| 14 | `.github/workflows/release.yml` (`macos-26`, `v*.*.*` & `workflow_dispatch`, isolated temporary Keychain with `if: always()` cleanup, conditional Developer ID/notarization or ad-hoc prerelease fallback), `.github/workflows/ci.yml` (`[main, master]`, `bash -n`, `ruby -c`, YAML, `swift test`, CLT + XcodeGen), and comprehensive English `README.md` are complete and valid | ✓ VERIFIED | Inspected `.github/workflows/release.yml` (200 lines), `.github/workflows/ci.yml` (61 lines), and `README.md` (212 lines); YAML parsed cleanly via `ruby -ryaml` on `macmini`; zero hardcoded secrets/credentials. |
| 15 | All Phase 6 security, anti-regression, encoding, and prohibition invariants pass across all 79 Swift files and all 20 Phase 6 files (0 `@FocusState`, 0 `activateIgnoringOtherApps`, 0 `NSGlassEffectView`/`.glassEffect()`, 0 `print()`, 0 `kIOHIDOptionsTypeSeizeDevice`, 0 `kAXTrustedCheckOptionPrompt`, 0 App Sandbox `<true/>`, 0 hardcoded secrets/keys, 0 third-party deps in `Package.swift`, 0 CRLF/BOM, 0 debt/stub markers, Foundation-only `MacGameBarCore`, 0 `SwiftUI` in `MacGameBarMacOS`, visible-only 1.5s onboarding polling) | ✓ VERIFIED | Automated PowerShell static scan across all 79 Swift files and all 20 Phase 6 files confirmed 0 violations on every check (`CRLF: 0`, `BOM: 0`, `Hardcoded secret pattern hits: 0`, `App Sandbox <true/> hits: 0`, `Package.swift dependencies: []` confirmed). |
| 16 | Live remote verification on `ssh -o BatchMode=yes macmini` (`arm64`, `macOS 27.2.1`, `Apple Swift 6.1.2`) passes `plutil -lint`, `bash -n`, `ruby -c`, YAML parse, `swift test` (**103/103** across 21 suites), `swift build --product MacGameBar`, `codesign --verify --deep --strict --verbose=2 dist/MacGameBar.app`, `hdiutil verify dist/MacGameBar-0.1.0-arm64.dmg`, mounted DMG root/signature inspection, `shasum -a 256 -c`, and `xmllint --noout dist/appcast.xml` | ✓ VERIFIED | Executed live via `ssh -o BatchMode=yes macmini`: every command exited `0` — `103/103` tests passed in `0.010s` (0 warnings), `MacGameBar` built in `0.17s` (0 warnings), `dist/MacGameBar.app` valid on disk (`flags=0x10002(adhoc,runtime)`, `Mach-O thin (arm64)`, `com.apple.security.app-sandbox = false` only, Apple first-party frameworks only via `otool -L`), `dist/MacGameBar-0.1.0-arm64.dmg` (`1,844,041` bytes) `VALID` with root `MacGameBar.app` (codesign verified) + `Applications -> /Applications`, `SHA256SUMS.txt` (`9b8c9964...`) `OK`, and `dist/appcast.xml` `XMLLINT_OK`. |
| 17 | **SC-1 (Physical Mac mini First-Run Onboarding Wizard, Live 1.5s Permission Transitions & Re-Run Flow — `ONBD-01`):** Interactive first-run auto-launch, `/Applications` warning vs check, live 1.5s Input Monitoring & Accessibility status transitions without restart, conflict checklist, Launch at Login, and Menu Bar / Settings re-run | ⚠️ PRESENT_BEHAVIOR_UNVERIFIED | All Core policies (6/6 tests), `PermissionsService`, `OnboardingWindowController`, `AgentCoordinator`, and `OnboardingWizardView` verified in code & signed bundle; live WindowServer GUI, TCC toggles, and idle CPU observation require physical Mac mini UAT (`06-UAT.md` Tests #1–#3 `[pending]`). |
| 18 | **SC-2a (Physical Mac mini DMG Drag-to-Applications Install & Launch — `ONBD-02`):** Mounting `dist/MacGameBar-0.1.0-arm64.dmg` in Finder, dragging `MacGameBar.app` into `/Applications`, and launching cleanly | ⚠️ PRESENT_BEHAVIOR_UNVERIFIED | `dist/MacGameBar-0.1.0-arm64.dmg` passed `hdiutil verify`, mounted inspection (`MacGameBar.app` + `Applications -> /Applications`), inner `.app` `codesign --verify --deep --strict`, and `shasum -a 256 -c`; interactive Finder drag-to-Applications & launch requires physical Mac mini UAT (`06-UAT.md` Test #4 `[pending]`). |
| 19 | **SC-2b (Public Production Release: GitHub Actions `macos-26` XcodeGen+Sparkle Build, Developer ID Signing, Apple `notarytool` Notarization & Sparkle EdDSA — `ONBD-02`):** Tagged GitHub Release with production signing/notarization/Sparkle secrets | ⚠️ PRESENT_BEHAVIOR_UNVERIFIED | `project.yml` Sparkle `2.10.1` (`embed: true`), `scripts/release-dmg.sh`, `.github/workflows/release.yml`, `packaging/homebrew/macgamebar.rb`, and `README.md` verified; real Developer ID signing, Apple `notarytool`/`stapler`, Sparkle EdDSA signing, and `macos-26` CI runner execution await maintainer production release (`06-UAT.md` Test #5 `[pending]`). |

**Score:** 16/19 truths verified (3 present, behavior-unverified — all 3 are physical Mac mini interactive GUI / public release UAT checks tracked honestly as `[pending]` in `06-UAT.md`; **0 blocking gaps**).

### Required Artifacts

All 20 Phase 6 created/modified code, test, packaging, workflow, and documentation files exist on disk with pure Unix LF line endings (0 CRLF, 0 UTF-8 BOM), contain substantive non-stub implementations, and passed `gsd-tools query verify.artifacts` (`20/20`: Plan `06-01` `5/5`, Plan `06-02` `8/8`, Plan `06-03` `7/7`), and `gsd-tools query verify.commits` confirmed all `6/6` task commits valid in git history (`80daedc`, `d3b6cea`, `2067a29`, `ba1c17b`, `a494e60`, `6baa71f`):

| Artifact | Expected | Status | Details |
|----------|----------|--------|---------|
| `Packages/MacGameBar/Sources/MacGameBarCore/Onboarding/OnboardingModels.swift` | Pure-Swift `OnboardingStep`, `InstallLocationCategory`, `InstallLocationStatus`, `AccessibilityStatus`, `UpdateCheckCapability`, `OnboardingReadinessSummary`, `OnboardingSnapshot` | ✓ VERIFIED | 197 lines; Foundation-only; consumed across Core, MacOS, and UI targets. |
| `Packages/MacGameBar/Sources/MacGameBarCore/Onboarding/OnboardingStateMachine.swift` | Pure-Swift `InstallLocationPolicy`, `OnboardingReadinessPolicy`, and `OnboardingStateMachine` | ✓ VERIFIED | 241 lines; Foundation-only; 6/6 tests pass in `OnboardingStateMachineTests`; policies wired into `AgentCoordinator` & `OnboardingWizardView`. |
| `Packages/MacGameBar/Sources/MacGameBarCore/Models/AgentDiagnostics.swift` | Extended `AgentSettings` (`hasCompletedOnboarding`, `macOSConflictAcknowledged`, `steamConflictAcknowledged`) + `ApplicationInstallLocation` delegation | ✓ VERIFIED | 133 lines; 100% backward-compatible with Phase 1–5 callers. |
| `Packages/MacGameBar/Sources/MacGameBarCore/Protocols/AgentServiceProtocols.swift` | Extended `PermissionsChecking` (with safe default extension methods) and `UpdateChecking` protocol | ✓ VERIFIED | 70 lines; implemented by `PermissionsService` and `UpdateService`. |
| `Packages/MacGameBar/Tests/MacGameBarCoreTests/OnboardingStateMachineTests.swift` | Swift Testing suite for install-location paths, traversal/spoofing rejection, readiness policy, state machine lifecycle, settings compatibility, and protocol defaults | ✓ VERIFIED | 341 lines; 6/6 tests pass live on `macmini`. |
| `Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/PermissionsService.swift` | `AXIsProcessTrusted()`, Swift 6 safe `AXIsProcessTrustedWithOptions`, Accessibility Settings deep-links, and `/Applications` launcher | ✓ VERIFIED | 113 lines; zero `kAXTrustedCheckOptionPrompt`, zero force-unwraps, 0 warnings. |
| `Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/UpdateService.swift` | Conditional `#if canImport(Sparkle)` `SPUStandardUpdaterController` adapter + static HTTPS GitHub Releases fallback | ✓ VERIFIED | 76 lines; cleanly compiles in CLT without Sparkle and activates Sparkle in XcodeGen builds. |
| `Packages/MacGameBar/Sources/MacGameBarMacOS/Windowing/OnboardingWindowController.swift` | Centered `680x560` titled `NSWindow` controller using modern `NSApp.activate()` and idempotent `NSWindowDelegate` close cleanup | ✓ VERIFIED | 123 lines; zero `activateIgnoringOtherApps`; returns to `.accessory` on close. |
| `Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift` | Visible-only 1.5s onboarding polling `Task`, `MACGAMEBAR_SKIP_ONBOARDING=1` guard, `UserDefaults` persistence, HID auto-refresh on grant, and onboarding/update actions | ✓ VERIFIED | 1881 lines; polling strictly tied to `isOnboardingWindowVisible` and cancelled on close/`stop()`. |
| `Packages/MacGameBar/Sources/MacGameBarUI/Onboarding/OnboardingWizardView.swift` | 4-step English SwiftUI onboarding wizard with sidebar stepper, live-polled permissions, Privacy First note, conflict checklist, Launch at Login, and controller detection | ✓ VERIFIED | 766 lines; zero `@FocusState`, zero macOS 26-only APIs, `LocalizedStringKey` literals throughout. |
| `Packages/MacGameBar/Sources/MacGameBarUI/MacGameBarAppShell.swift` | Registers `OnboardingWizardView` via `coordinator.configureOnboardingContent` prior to `coordinator.start()` | ✓ VERIFIED | 102 lines; `NSHostingView` with `sizingOptions = []`. |
| `Packages/MacGameBar/Sources/MacGameBarUI/MenuBarPopoverView.swift` | Adds `Setup Wizard…` action button with attention badge dot | ✓ VERIFIED | 371 lines; calls `coordinator.openOnboardingWizard()`. |
| `Packages/MacGameBar/Sources/MacGameBarUI/SettingsView.swift` | Adds Accessibility status/actions plus `Setup & Updates` section (`Re-run Setup Wizard…`, `Check for Updates…`, update channel label) | ✓ VERIFIED | 416 lines; wired to `AgentCoordinator`. |
| `App/Info.plist` | Sparkle `SUEnableAutomaticChecks`, `SUFeedURL`, and documented `SUPublicEDKey` public-key placeholder | ✓ VERIFIED | 38 lines; passes `plutil -lint` on `macmini`. |
| `project.yml` | Declares `Sparkle` (`from: 2.10.1`, `embed: true`) on `MacGameBar` target while `Package.swift` remains zero-dependency | ✓ VERIFIED | 48 lines; parses cleanly via `ruby -ryaml`. |
| `scripts/release-dmg.sh` | Executable (`100755`, LF) Release `arm64` build, sign, `codesign --verify`, DMG, `notarytool`/`stapler`, `SHA256SUMS.txt`, and `appcast.xml` script | ✓ VERIFIED | 369 lines; passes `bash -n`; live `--adhoc --skip-notarize` DMG verified on `macmini` *(1 non-blocking `create-dmg` arg warning — see Anti-Patterns Found)*. |
| `packaging/homebrew/macgamebar.rb` | Apple Silicon `macos: ">= :sequoia"` Homebrew Cask formula with `app` and `zap` stanzas | ✓ VERIFIED | 23 lines; passes `ruby -c` on `macmini`. |
| `.github/workflows/release.yml` | `macos-26` GitHub Actions release workflow for `v*.*.*` & `workflow_dispatch` with isolated Keychain cleanup and ad-hoc prerelease fallback | ✓ VERIFIED | 200 lines; parses cleanly via `ruby -ryaml`; zero hardcoded secrets. |
| `.github/workflows/ci.yml` | Updated CI workflow (`[main, master]`) with `release-dmg.sh` `bash -n`, Homebrew Cask `ruby -c`, and YAML checks | ✓ VERIFIED | 61 lines; parses cleanly via `ruby -ryaml`. |
| `README.md` | Comprehensive English open-source user, onboarding, button map, architecture, dev workflow, release packaging, and MIT license documentation | ✓ VERIFIED | 212 lines; accurate, complete, zero placeholder gaps. |

### Key Link Verification

All 11 declared Phase 6 wiring links verified directly by source inspection and live compilation/execution:

| From | To | Via | Status | Details |
|------|----|-----|--------|---------|
| `OnboardingStateMachine.swift` | `OnboardingModels.swift` | Evaluates `InstallLocationStatus`, `AccessibilityStatus`, and `OnboardingSnapshot` to produce `OnboardingReadinessSummary` and step transitions | ✓ WIRED | Verified `OnboardingStateMachine.swift:3-241` and `OnboardingModels.swift:102,107,195`. |
| `AgentDiagnostics.swift` | `OnboardingStateMachine.swift` | `ApplicationInstallLocation.isInstalledInApplications` delegates to `InstallLocationPolicy.evaluate`; `AgentSettings` stores onboarding flags | ✓ WIRED | Verified `AgentDiagnostics.swift:48-50,63-65,81-91`. |
| `AgentServiceProtocols.swift` | `OnboardingModels.swift` | `PermissionsChecking` returns `AccessibilityStatus` and `UpdateChecking` exposes `UpdateCheckCapability` | ✓ WIRED | Verified `AgentServiceProtocols.swift:34,41,55`. |
| `AgentCoordinator.swift` | `OnboardingWindowController.swift` | Presents/closes `680x560` wizard window and ties the cancellable 1.5s polling `Task` strictly to `isOnboardingWindowVisible` and `onWindowClosed` | ✓ WIRED | Verified `AgentCoordinator.swift:403-405,439-461,1717-1742` and `OnboardingWindowController.swift:33-56,112-122`. |
| `AgentCoordinator.swift` | `PermissionsService.swift` | Polls `inputMonitoringStatus()` and `accessibilityStatus()` every 1.5s while visible and forwards Accessibility/System Settings/`/Applications` calls | ✓ WIRED | Verified `AgentCoordinator.swift:484-496,1031-1041` and `PermissionsService.swift:78-112`. |
| `AgentCoordinator.swift` | `UpdateService.swift` | Exposes `updateCheckCapability` and delegates `checkForUpdates()` to Sparkle or GitHub Releases fallback | ✓ WIRED | Verified `AgentCoordinator.swift:140-142,221,498-500` and `UpdateService.swift:30-59`. |
| `MacGameBarAppShell.swift` | `OnboardingWizardView.swift` | Registers `NSHostingView(rootView: OnboardingWizardView(coordinator:))` (`sizingOptions = []`) via `configureOnboardingContent` prior to `coordinator.start()` | ✓ WIRED | Verified `MacGameBarAppShell.swift:51-56`. |
| `project.yml` | `UpdateService.swift` | Links & embeds `Sparkle 2.10.1` in XcodeGen Release builds activating `#if canImport(Sparkle)` `SPUStandardUpdaterController` | ✓ WIRED | Verified `project.yml:11-13,46-48` and `UpdateService.swift:5-7,17-75`. |
| `scripts/release-dmg.sh` | `App/Info.plist` | Reads/stamps version & minimum OS metadata from `App/Info.plist` and packages `MacGameBar.app`, `MacGameBar-VERSION-arm64.dmg`, `SHA256SUMS.txt`, and `appcast.xml` | ✓ WIRED | Verified `scripts/release-dmg.sh:8,126-132,185-188,289` and live `macmini` output. |
| `.github/workflows/release.yml` | `scripts/release-dmg.sh` | Invokes `scripts/release-dmg.sh` in signed/notarized or ad-hoc fallback mode and publishes generated DMG, checksums, and appcast | ✓ WIRED | Verified `.github/workflows/release.yml:126-149,157-200`. |
| `.github/workflows/ci.yml` | `packaging/homebrew/macgamebar.rb` & `scripts/release-dmg.sh` | Runs `ruby -c packaging/homebrew/macgamebar.rb`, `bash -n scripts/release-dmg.sh`, and `ruby -ryaml` on every push and PR | ✓ WIRED | Verified `.github/workflows/ci.yml:16-25`. |

### Data-Flow Trace (Level 4)

| Artifact | Data Variable | Source | Produces Real Data | Status |
|----------|---------------|--------|--------------------|--------|
| `OnboardingWizardView.swift` | `coordinator.installLocationStatus` | `Bundle.main.bundlePath` & `NSHomeDirectory()` -> `InstallLocationPolicy.evaluate` -> `AgentCoordinator.installLocationStatus` | Yes (evaluates actual running `.app` bundle path on launch) | ✓ FLOWING |
| `OnboardingWizardView.swift` & `SettingsView.swift` | `coordinator.permissionsStatus`, `coordinator.accessibilityStatus`, `coordinator.loginItemStatus` | `PermissionsService` (`IOHIDCheckAccess`, `AXIsProcessTrusted`) + `LoginItemService` (`SMAppService.mainApp.status`) polled every 1.5s strictly while wizard is visible | Yes (live macOS TCC & ServiceManagement statuses; auto-refreshes HID on Input Monitoring grant) | ✓ FLOWING |
| `OnboardingWizardView.swift` | `coordinator.settings.macOSConflictAcknowledged` & `steamConflictAcknowledged` | `UserDefaults` (`com.macgamebar.onboarding.*`) <-> `AgentCoordinator` | Yes (persisted across launches and reflected in `onboardingSnapshot.readiness`) | ✓ FLOWING |
| `SettingsView.swift` | `coordinator.updateCheckCapability` | `UpdateService.capability` (`#if canImport(Sparkle)` `.sparkle` vs `.gitHubReleasesFallback`) | Yes (reflects actual compile-time linkage honestly) | ✓ FLOWING |

### Behavioral Spot-Checks (Live `ssh -o BatchMode=yes macmini`)

Executed live on `arm64`, `macOS 27.2.1` (`26B131`), `Apple Swift version 6.1.2`:

| Behavior | Command | Result | Status |
|----------|---------|--------|--------|
| Plist & Entitlements lint | `plutil -lint App/Info.plist App/MacGameBar.entitlements` | `App/Info.plist: OK`, `App/MacGameBar.entitlements: OK` (exit 0) | ✓ PASS |
| Shell script syntax check | `bash -n scripts/setup-dev-cert.sh scripts/dev-run.sh scripts/tcc-reset.sh scripts/release-dmg.sh` | `BASH_OK` (exit 0) | ✓ PASS |
| Homebrew Cask syntax check | `ruby -c packaging/homebrew/macgamebar.rb` | `Syntax OK` (exit 0) | ✓ PASS |
| YAML manifest validation | `ruby -ryaml -e 'ARGV.each { \|f\| YAML.load_file(f) }; puts "YAML_OK"' project.yml .github/workflows/ci.yml .github/workflows/release.yml` | `YAML_OK` (exit 0) | ✓ PASS |
| Full pure-Swift unit test suite (Phases 1–6) | `swift test --package-path Packages/MacGameBar` | `Test run with 103 tests passed after 0.010 seconds.` across all 21 suites (6 new Phase 6 tests in `OnboardingStateMachineTests`; 0 warnings, exit 0) | ✓ PASS |
| Executable product build | `swift build --package-path Packages/MacGameBar --product MacGameBar` | `Build of product 'MacGameBar' complete! (0.17s)` (0 warnings, exit 0) | ✓ PASS |
| Code signature, Hardened Runtime, entitlements & `Info.plist` | `codesign --verify --deep --strict --verbose=2 dist/MacGameBar.app` + `codesign -dvv` + `codesign -d --entitlements - --xml` + `defaults read` | `valid on disk`, `satisfies its Designated Requirement`, `Mach-O thin (arm64)`, `flags=0x10002(adhoc,runtime)`, `Runtime Version=15.5.0`, `com.apple.security.app-sandbox = false` only, `CFBundleIdentifier=com.macgamebar.MacGameBar`, `CFBundleShortVersionString=0.1.0`, `LSUIElement=1`, `LSMinimumSystemVersion=15.0`, `SUFeedURL`, `SUEnableAutomaticChecks=1`, `SUPublicEDKey=REPLACE_WITH_SPARKLE_PUBLIC_ED25519_KEY` (exit 0) | ✓ PASS |
| Framework linkage check | `otool -L dist/MacGameBar.app/Contents/MacOS/MacGameBar` | Links Apple first-party frameworks (`AppKit`, `ApplicationServices`, `SwiftUI`, `CoreHaptics`, `GameController`, `IOKit`, `ImageIO`, `Network`, `ServiceManagement`, `WebKit`, etc.) with zero third-party frameworks (exit 0) | ✓ PASS |
| DMG integrity & mounted layout verification | `hdiutil verify dist/MacGameBar-0.1.0-arm64.dmg` + `hdiutil attach` mount inspection + inner `.app` `codesign --verify --deep --strict --verbose=2` | `checksum of "dist/MacGameBar-0.1.0-arm64.dmg" is VALID` (`1,844,041` bytes); mounted DMG root contains `MacGameBar.app` (valid code signature) + `Applications -> /Applications` symlink (exit 0) | ✓ PASS |
| SHA-256 checksum & Sparkle appcast XML validation | `(cd dist && shasum -a 256 -c SHA256SUMS.txt)` + `xmllint --noout dist/appcast.xml` | `MacGameBar-0.1.0-arm64.dmg: OK` (`9b8c9964591480bf3256fd1ae98409b20761165f58d6ee4f7f647dc33c683c72`), `XMLLINT_OK`, valid RSS 2.0 + Sparkle enclosure (`length="1844041"`, `sparkle:shortVersionString="0.1.0"`, `sparkle:minimumSystemVersion="15.0"`) (exit 0) | ✓ PASS |

### Security, Anti-Regression & Prohibition Audit

Static scan across all 79 Swift files and all 20 Phase 6 files:

| Invariant / Prohibition | Scan Result | Status |
|-------------------------|-------------|--------|
| Zero SwiftUI `@FocusState` anywhere | 0 hits | ✓ VERIFIED |
| Zero deprecated `activateIgnoringOtherApps` anywhere | 0 hits (`NSApp.activate()` used in `OnboardingWindowController.swift:42`) | ✓ VERIFIED |
| Zero unguarded macOS 26 SDK APIs (`NSGlassEffectView` / `.glassEffect()`) | 0 hits | ✓ VERIFIED |
| Zero `print()` statements in Swift sources | 0 hits (`os.Logger` used exclusively) | ✓ VERIFIED |
| Zero `kIOHIDOptionsTypeSeizeDevice` anywhere | 0 hits | ✓ VERIFIED |
| Zero `kAXTrustedCheckOptionPrompt` Swift 6 concurrency hazard | 0 hits (`"AXTrustedCheckOptionPrompt" as CFString` used in `PermissionsService.swift:83`) | ✓ VERIFIED |
| Zero App Sandbox (`com.apple.security.app-sandbox = false` only) | 0 `<true/>` hits in `App/MacGameBar.entitlements`; confirmed in signed bundle entitlements | ✓ VERIFIED |
| Zero hardcoded credentials, passwords, or private signing keys | 0 hits across all 20 Phase 6 files; secrets passed via workflow `env:` with temporary Keychain `if: always()` cleanup | ✓ VERIFIED |
| Zero third-party dependencies in `Packages/MacGameBar/Package.swift` | Confirmed `dependencies: []` (Sparkle `2.10.1` scoped exclusively to `project.yml`) | ✓ VERIFIED |
| Foundation-only `MacGameBarCore` & zero `SwiftUI` in `MacGameBarMacOS` | 0 forbidden imports in `MacGameBarCore`; 0 `SwiftUI` imports in `MacGameBarMacOS` | ✓ VERIFIED |
| Visible-only 1.5s onboarding polling (0% idle background CPU when closed) | `onboardingPollTask` sleeps `1500ms` strictly while `isOnboardingWindowVisible == true` and cancels in `handleOnboardingWindowClosed()`, `closeOnboardingWizard()`, and `stop()` (`AgentCoordinator.swift:403,458,1717-1742`) | ✓ VERIFIED |
| Unix LF without UTF-8 BOM & zero debt/stub markers | 0 CRLF, 0 UTF-8 BOM across all 20 Phase 6 files; 0 `TBD`/`FIXME`/`XXX`/`TODO`/`HACK`/`PLACEHOLDER` hits across all 79 Swift files | ✓ VERIFIED |

*Note (ADR-550 D4):* All 9 `judgment`-tier prohibitions across Plans `06-01`..`06-03` passed automated static verification with 0 violations; human review remains recommended alongside the physical Mac mini & release UAT checklist.

### Requirements Coverage

| Requirement | Source Plan(s) | Description | Status | Evidence |
|-------------|----------------|-------------|--------|----------|
| `ONBD-01` | `06-01`, `06-02` | User is guided on first run through an onboarding wizard with live-polled System Settings deep-links for Input Monitoring and Accessibility permissions, `/Applications` install check, and step-by-step checklist to disable macOS Game Controllers and Steam Guide-button conflicts | ? NEEDS HUMAN *(code/test/build ✓)* | `OnboardingModels`, `InstallLocationPolicy`, `OnboardingReadinessPolicy`, `OnboardingStateMachine` (6/6 tests), `PermissionsService` Accessibility + `/Applications`, `OnboardingWindowController`, `AgentCoordinator` visible-only 1.5s polling & first-run auto-launch, and 4-step `OnboardingWizardView` + Menu Bar/Settings re-run wired and built cleanly; live Mac mini GUI & TCC UAT pending `06-UAT.md` #1–#3. |
| `ONBD-02` | `06-01`, `06-02`, `06-03` | Maintainers and contributors can build and run pure-Swift unit tests (`MacGameBarCore`) cleanly via XcodeGen + GitHub Actions macOS Apple Silicon CI, sign locally with a persistent dev certificate (preventing TCC CDHash resets), and package releases with Sparkle auto-updates, notarized DMG, and Homebrew Cask | ? NEEDS HUMAN *(code/test/build/DMG ✓)* | `UpdateService` (`#if canImport(Sparkle)` + GitHub Releases fallback), `App/Info.plist` Sparkle keys, `project.yml` Sparkle `2.10.1` (`embed: true`), zero-dependency `Package.swift`, `scripts/release-dmg.sh`, `packaging/homebrew/macgamebar.rb`, `.github/workflows/ci.yml`, `.github/workflows/release.yml`, `README.md`, and live `macmini` DMG/SHA256SUMS/appcast verification all passed; Finder DMG drag-install and production Developer ID/notarytool/Sparkle release UAT pending `06-UAT.md` #4–#5. |

Orphaned Phase 6 requirements in `.planning/REQUIREMENTS.md`: **None (0 orphaned).**

### Anti-Patterns Found

| File | Line | Pattern | Severity | Impact |
|------|------|---------|----------|--------|
| `scripts/release-dmg.sh` | 226–235 | Optional `create-dmg` branch passes `"$STAGING_DIR/MacGameBar.app"` as `<source_folder>` while `$STAGING_DIR` also contains an `Applications` symlink | ⚠️ Warning | In `create-dmg/create-dmg`, the positional `<source_folder>` argument copies its *contents* into the DMG root, so passing `MacGameBar.app` directly when `create-dmg` is installed can copy `Contents/` into the DMG root instead of `MacGameBar.app`. Does NOT affect stock `macmini` or `macos-26` GitHub Actions runners (where `create-dmg` is not installed and the verified `hdiutil create -srcfolder "$STAGING_DIR"` path produces a valid `MacGameBar.app` + `Applications -> /Applications` DMG, confirmed by live mount). Fix before enabling `create-dmg` by passing a dedicated directory containing only `MacGameBar.app` (letting `--app-drop-link` create the symlink) or setting `MACGAMEBAR_USE_HDIUTIL=1`. |
| `Packages/MacGameBar/Sources/MacGameBarCore/Onboarding/OnboardingStateMachine.swift` | 178–241 | `OnboardingStateMachine` struct exercised only in `OnboardingStateMachineTests` while `AgentCoordinator` tracks `onboardingStep` and `settings` directly | ℹ️ Info | Non-blocking; `InstallLocationPolicy` and `OnboardingReadinessPolicy` in the same file are actively wired into `AgentCoordinator` and `OnboardingWizardView`, and step navigation behavior matches identically. |
| `App/Info.plist` & `packaging/homebrew/macgamebar.rb` | 35–36 / 7 | Expected pre-release placeholders (`REPLACE_WITH_SPARKLE_PUBLIC_ED25519_KEY`, `sha256 :no_check`) | ℹ️ Info | Intentional and clearly documented in `README.md` and formula comments for maintainers to replace when cutting the first signed public GitHub Release. |

### Human Verification Required

See `.planning/phases/06-guided-onboarding-wizard-open-source-release-packaging/06-UAT.md` for the 5 structured `[pending]` manual UAT checks covering:
1. First-run Onboarding Wizard auto-launch, `/Applications` amber warning vs green checkmark, and Menu Bar / Settings re-run flow (`ONBD-01`).
2. Live 1.5s Input Monitoring & Accessibility status transitions without app restart, automatic passive HID activation, and zero idle polling CPU on window close (`ONBD-01`).
3. macOS Game Controllers & Steam Guide-button conflict checklist persistence, Launch at Login (`SMAppService.mainApp`), and Finish Setup persistence (`ONBD-01`).
4. Dragging `MacGameBar.app` from `dist/MacGameBar-0.1.0-arm64.dmg` into `/Applications` and launching cleanly on the Apple Silicon Mac mini (`ONBD-02`).
5. *(Optional / Public Release)* Tagging a GitHub Release (`v0.1.0`) with Apple Developer ID, `notarytool`, and Sparkle EdDSA secrets configured when ready to publish publicly (`ONBD-02`).

### Gaps Summary

**0 blocking gaps found.** Every automated requirement, pure-Swift unit test (`103/103` across 21 suites), static security/encoding/prohibition invariant, code signature check, mounted DMG layout verification, SHA-256 checksum check, and Sparkle `appcast.xml` validation passed live on Apple Silicon `macmini`. Phase 6 awaits only the physical Mac mini GUI & release UAT checks recorded honestly as `[pending]` in `06-UAT.md` (status: `human_needed`).

---

_Verified: 2026-12-03T13:32:35Z_
_Verifier: the agent (gsd-verifier)_
