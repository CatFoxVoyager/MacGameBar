---
phase: 01-native-agent-foundation-dual-layer-controller-engine
verified: 2026-12-03T10:27:33Z
status: human_needed
score: 14/19 must-haves verified
covered_files:
  - ".github/workflows/ci.yml"
  - ".gitignore"
  - ".planning/phases/01-native-agent-foundation-dual-layer-controller-engine/01-01-PLAN.md"
  - ".planning/phases/01-native-agent-foundation-dual-layer-controller-engine/01-01-SUMMARY.md"
  - ".planning/phases/01-native-agent-foundation-dual-layer-controller-engine/01-02-PLAN.md"
  - ".planning/phases/01-native-agent-foundation-dual-layer-controller-engine/01-02-SUMMARY.md"
  - ".planning/phases/01-native-agent-foundation-dual-layer-controller-engine/01-03-PLAN.md"
  - ".planning/phases/01-native-agent-foundation-dual-layer-controller-engine/01-03-SUMMARY.md"
  - ".planning/phases/01-native-agent-foundation-dual-layer-controller-engine/01-04-PLAN.md"
  - ".planning/phases/01-native-agent-foundation-dual-layer-controller-engine/01-04-SUMMARY.md"
  - ".planning/phases/01-native-agent-foundation-dual-layer-controller-engine/01-05-PLAN.md"
  - ".planning/phases/01-native-agent-foundation-dual-layer-controller-engine/01-05-SUMMARY.md"
  - "App/Info.plist"
  - "App/MacGameBar.entitlements"
  - "App/MacGameBarApp.swift"
  - "LICENSE"
  - "Packages/MacGameBar/Package.swift"
  - "Packages/MacGameBar/Sources/MacGameBarApp/MacGameBarApp.swift"
  - "Packages/MacGameBar/Sources/MacGameBarCore/Engine/GuideDeduplicator.swift"
  - "Packages/MacGameBar/Sources/MacGameBarCore/Engine/MonotonicClock.swift"
  - "Packages/MacGameBar/Sources/MacGameBarCore/Engine/TriggerEngine.swift"
  - "Packages/MacGameBar/Sources/MacGameBarCore/Models/AgentDiagnostics.swift"
  - "Packages/MacGameBar/Sources/MacGameBarCore/Models/DomainModels.swift"
  - "Packages/MacGameBar/Sources/MacGameBarCore/Protocols/AgentServiceProtocols.swift"
  - "Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift"
  - "Packages/MacGameBar/Sources/MacGameBarMacOS/Input/DualGamepadAdapter.swift"
  - "Packages/MacGameBar/Sources/MacGameBarMacOS/Input/GCControllerSource.swift"
  - "Packages/MacGameBar/Sources/MacGameBarMacOS/Input/IOHIDPassiveSource.swift"
  - "Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/DiagnosticFeedbackService.swift"
  - "Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/LoginItemService.swift"
  - "Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/PermissionsService.swift"
  - "Packages/MacGameBar/Sources/MacGameBarUI/Components/ControllerStatusRow.swift"
  - "Packages/MacGameBar/Sources/MacGameBarUI/Components/TriggerLogListView.swift"
  - "Packages/MacGameBar/Sources/MacGameBarUI/MacGameBarAppShell.swift"
  - "Packages/MacGameBar/Sources/MacGameBarUI/MenuBarPopoverView.swift"
  - "Packages/MacGameBar/Sources/MacGameBarUI/SettingsView.swift"
  - "Packages/MacGameBar/Tests/MacGameBarCoreTests/AgentStateTests.swift"
  - "Packages/MacGameBar/Tests/MacGameBarCoreTests/DiagnosticLogTests.swift"
  - "Packages/MacGameBar/Tests/MacGameBarCoreTests/DualSourceDeduplicationTests.swift"
  - "Packages/MacGameBar/Tests/MacGameBarCoreTests/FallbackChordTests.swift"
  - "Packages/MacGameBar/Tests/MacGameBarCoreTests/LoginItemCoordinatorTests.swift"
  - "Packages/MacGameBar/Tests/MacGameBarCoreTests/MultiControllerTrackerTests.swift"
  - "Packages/MacGameBar/Tests/MacGameBarCoreTests/ReconnectResilienceTests.swift"
  - "Packages/MacGameBar/Tests/MacGameBarCoreTests/TriggerEngineTests.swift"
  - "project.yml"
  - "scripts/dev-run.sh"
  - "scripts/setup-dev-cert.sh"
  - "scripts/tcc-reset.sh"
covered_digest: "v4:sha256:ca869a0f2dfa7a81df1f21eb90ebb33e4770f7a3fe627d94448ef29a824f5a34"
behavior_unverified: 5
overrides_applied: 0
behavior_unverified_items:
  - truth: "SC-1 (Hardware/GUI): User launches MacGameBar on macOS 27.2.1 desktop and sees only a menu-bar icon (no Dock / Cmd+Tab icon) with persistent MacGameBarDev Input Monitoring TCC across local rebuilds"
    test: "Run ./scripts/setup-dev-cert.sh, trust MacGameBarDev (Always Trust for Code Signing) in Keychain Access, launch ./scripts/dev-run.sh, grant Input Monitoring, and rebuild via ./scripts/dev-run.sh (01-UAT.md Test #1)"
    expected: "MacGameBar appears solely in the menu bar (outline icon when idle, no Dock or Cmd+Tab entry) and Input Monitoring stays Granted across rebuilds without re-prompting"
    why_human: "Requires interactive macOS WindowServer GUI and Keychain Always-Trust interaction on physical Apple Silicon Mac mini (tracked as [pending] in 01-UAT.md)"
  - truth: "SC-2 (Hardware/Reboot): User installs MacGameBar.app in /Applications, toggles Launch at Login ON, approves in System Settings if .requiresApproval, logs out/reboots, and MacGameBar auto-starts silently ready for controller input"
    test: "Copy signed dist/MacGameBar.app to /Applications/MacGameBar.app, confirm Launch at Login defaults OFF, toggle ON, approve if prompted, and log out/reboot (01-UAT.md Test #5)"
    expected: "MacGameBar starts automatically in the menu bar after login and responds immediately to controller triggers without clicking the menu bar"
    why_human: "Requires physical /Applications installation and real macOS login-session restart / reboot (tracked as [pending] in 01-UAT.md)"
  - truth: "SC-3 (Hardware/BLE & USB-C): User presses Xbox Guide over physical Bluetooth 5.x (Consumer Page 0x0C/0x0223) or USB-C from any foreground app on macOS 27.2.1 and MacGameBar reliably detects short (<500ms) and long (>=500ms) triggers"
    test: "Connect Xbox Wireless Controller over BLE 5.x and USB-C, focus Finder/Safari, enable Diagnostic Sound, short-press Guide (<500ms), hold Guide (~700ms), and inspect Last Trigger + debug OSLog (01-UAT.md Test #2)"
    expected: "Short press logs Guide Short once (<500ms); hold logs Guide Long once at ~500ms with no release duplicate; USB-C shows USB badge and triggers from background app"
    why_human: "Requires physical Xbox Wireless Controller hardware over Bluetooth 5.x and USB-C on macOS 27.2.1 (tracked as [pending] in 01-UAT.md)"
  - truth: "SC-4 (Hardware/Contention): User presses the configurable 250ms fallback chord (default View + Menu) while macOS Game Controllers shortcut or Steam is active, and MacGameBar triggers cleanly"
    test: "With Finder/Steam focused, quick-tap View+Menu (<250ms), then hold View+Menu (~300ms), then switch Settings presets to LB+RB+Menu and Disabled (01-UAT.md Test #3)"
    expected: "Quick tap produces zero trigger; ~300ms hold logs Chord: View + Menu; preset changes take effect live"
    why_human: "Requires physical Xbox controller input under live macOS 27.2.1 / Steam foreground contention (tracked as [pending] in 01-UAT.md)"
  - truth: "SC-5 (Hardware/Sleep-Wake): User powers off/on a Bluetooth Xbox controller and puts the Mac mini to Sleep/Wake, and MacGameBar silently re-attaches controller input without restarting"
    test: "Hold Guide 6s to power off controller, power back on, then Sleep and wake Mac mini and press Guide + View+Menu (01-UAT.md Test #4)"
    expected: "Icon transitions outline <-> filled silently with zero macOS notification banners; Guide and View+Menu trigger immediately after reconnect and wake without restarting MacGameBar"
    why_human: "Requires physical Bluetooth power-cycle and macOS Sleep/Wake cycle on Apple Silicon Mac mini (tracked as [pending] in 01-UAT.md)"
human_verification:
  - test: "Persistent Local Dev Certificate & Menu-Bar Agent (01-UAT.md #1, AGENT-01, D-09)"
    expected: "setup-dev-cert.sh creates MacGameBarDev; after setting Always Trust (Code Signing) in Keychain Access, dev-run.sh launches MacGameBar strictly in the menu bar (no Dock / Cmd+Tab icon) and Input Monitoring TCC stays Granted across rebuilds."
    why_human: "Requires interactive macOS WindowServer GUI and Keychain Always-Trust setup on physical Apple Silicon Mac mini."
  - test: "Bluetooth 5.x (0x0C/0x0223) & USB-C Guide Button Capture (01-UAT.md #2, INPUT-01, D-06, D-07)"
    expected: "Short Guide press (<500ms) logs Guide Short once; long hold (>=500ms) logs Guide Long once at ~500ms; USB-C shows USB badge and triggers from background app; 2nd controller takes Active on press."
    why_human: "Requires physical Xbox Wireless Controller hardware over BLE 5.x and USB-C on macOS 27.2.1 (including verifying USB-C HID usage telemetry)."
  - test: "Configurable 250ms Fallback Chord Under Contention (01-UAT.md #3, INPUT-02, D-04, D-05)"
    expected: "Quick tap View + Menu (<250ms) does not fire; ~300ms hold fires Chord: View + Menu even when Finder/Steam is focused; switching presets (LB + RB + Menu, Disabled) updates behavior live."
    why_human: "Requires physical Xbox controller input under live macOS 27.2.1 / Steam foreground Guide contention."
  - test: "Silent Sleep/Wake & Bluetooth Power-Cycle Reconnect (01-UAT.md #4, AGENT-03, D-08)"
    expected: "Powering off controller reverts icon silently to outline; powering back on or waking Mac mini from Sleep automatically re-attaches Guide & chord triggers without restarting MacGameBar."
    why_human: "Requires physical Bluetooth power-cycle and real macOS Sleep/Wake cycle on the Mac mini."
  - test: "Opt-In Launch at Login Reboot Test (01-UAT.md #5, AGENT-02, D-03)"
    expected: "Installed in /Applications/MacGameBar.app, Launch at Login defaults OFF; enabling it (and approving in System Settings if .requiresApproval) auto-starts MacGameBar silently after logout/reboot."
    why_human: "Requires physical /Applications installation and real macOS logout/reboot session verification."
---

# Phase 1: Native Agent Foundation & Dual-Layer Controller Engine Verification Report

**Phase Goal:** MacGameBar runs silently as a native macOS login agent that reliably detects Xbox Guide and fallback chord triggers across Bluetooth 5.x, USB-C, and sleep/wake cycles.
**Verified:** 2026-12-03T10:27:33Z
**Status:** `human_needed` *(0 code/build/test/security gaps; all 14 automated truths and 35/35 Swift Testing unit tests passed live on Apple Silicon `macmini`; 5 physical Xbox controller / macOS sleep / reboot hardware checks remain `[pending]` in `01-UAT.md`)*
**Re-verification:** No — initial verification

## Goal Achievement

### Observable Truths

| # | Truth | Status | Evidence |
|---|-------|--------|----------|
| 1 | SwiftPM workspace (`Packages/MacGameBar/Package.swift`) compiles cleanly on Apple Swift 6.1.2 CLT (`MacOSX15.5.sdk`) with `swift-tools-version: 6.0`, `platforms: [.macOS(.v15)]`, and `dependencies: []` | ✓ VERIFIED | Live `ssh macmini`: `swift build --package-path Packages/MacGameBar --product MacGameBar` exited `0` (`0.15s`, 0 warnings); `Package.swift` lines 1–53 inspected directly. |
| 2 | `MacGameBarAppDelegate` sets `NSApp.setActivationPolicy(.accessory)` and calls `coordinator.start()` eagerly in `applicationDidFinishLaunching(_:)`, mounting `MenuBarExtra(.window)` and `Settings` | ✓ VERIFIED | Inspected `MacGameBarAppShell.swift` lines 14–42 (`setActivationPolicy(.accessory)`, `coordinator.start()`, `coordinator.stop()`) and both `App/MacGameBarApp.swift` & `Sources/MacGameBarApp/MacGameBarApp.swift`. |
| 3 | Pure-Swift domain contracts define curated 5-preset `FallbackChordPreset` with `.viewMenu` fallback, bounded 50-entry `TriggerLogBuffer`, opt-in OFF `LoginItemStateController`, and immutable service protocols (`ControllerInputServing`, `PermissionsChecking`, `LoginItemManaging`) with zero non-Foundation imports | ✓ VERIFIED | Inspected `DomainModels.swift`, `AgentDiagnostics.swift`, `AgentServiceProtocols.swift`; static scan confirmed 0 non-Foundation imports in `MacGameBarCore`; `AgentStateTests` (4), `DiagnosticLogTests` (4), `LoginItemCoordinatorTests` (4) all passed live on `macmini`. |
| 4 | `App/Info.plist` and `App/MacGameBar.entitlements` pass `plutil -lint` with `LSUIElement=true`, `CFBundleIdentifier=com.macgamebar.MacGameBar`, `LSMinimumSystemVersion=15.0`, and least-privilege non-sandboxed Hardened Runtime (`com.apple.security.app-sandbox=false` only) | ✓ VERIFIED | Live `ssh macmini`: `plutil -lint` returned `OK` for both; `codesign -d --entitlements - --xml dist/MacGameBar.app` emitted exclusively `<key>com.apple.security.app-sandbox</key><false/>`; `defaults read` returned `LSUIElement=1`, `CFBundleIdentifier=com.macgamebar.MacGameBar`, `LSMinimumSystemVersion=15.0`. |
| 5 | `project.yml`, `LICENSE` (MIT), `.gitignore`, `scripts/{setup-dev-cert,dev-run,tcc-reset}.sh`, and `.github/workflows/ci.yml` assemble & sign Hardened Runtime `dist/MacGameBar.app` cleanly without committing `.xcodeproj` or key/cert files | ✓ VERIFIED | Live `ssh macmini`: `bash -n scripts/*.sh` exit 0, `ruby -ryaml` parsed `project.yml` & `ci.yml`, `./scripts/dev-run.sh --build-only --adhoc` & `codesign --verify --verbose=2 dist/MacGameBar.app` passed (`flags=0x10002(adhoc,runtime)`, `Mach-O thin (arm64)`); 0 forbidden files in `git ls-files`; all scripts `100755` LF. |
| 6 | Guide short press (`<500ms`, e.g. `120ms`/`499ms`) emits `.guideShortPress` once, while `>=500ms` emits `.guideLongPress` once at `500ms` and suppresses release & 6s power-off repeats | ✓ VERIFIED | Inspected `TriggerEngine.swift` lines 91–143 & 210–226; `TriggerEngineTests` (5/5 tests) passed live on `macmini`. |
| 7 | Dual-source (`GCController` + `IOHIDManager`) Guide deliveries within 50ms coalesce into one logical press/release with `gcController` ID preference, while either source alone still triggers cleanly | ✓ VERIFIED | Inspected `GuideDeduplicator.swift` lines 24–81; `DualSourceDeduplicationTests` (5/5 tests covering 49ms/50ms/51ms boundaries + single-source fallbacks) passed live on `macmini`. |
| 8 | All 5 curated `FallbackChordPreset` options require a 250ms per-controller simultaneous hold, reject `<250ms` quick taps, fire once until release, reset on mid-hold preset switch, and prevent cross-controller contamination | ✓ VERIFIED | Inspected `TriggerEngine.swift` lines 145–173 & 228–255; `FallbackChordTests` (6/6 tests, 4-preset parameterized) passed live on `macmini`. |
| 9 | Any connected Xbox controller can trigger MacGameBar and becomes `activeControllerID` with no Player 1 lock | ✓ VERIFIED | Inspected `TriggerEngine.swift` lines 108, 115, 243 and `AgentCoordinator.swift` lines 204, 283–314; `MultiControllerTrackerTests` (3/3 tests) passed live on `macmini`. |
| 10 | Controller disconnect and `.systemDidWake` flush all pending Guide/chord holds and deduplicator state with zero phantom triggers and clean post-wake re-arm | ✓ VERIFIED | Inspected `TriggerEngine.swift` lines 175–197; `ReconnectResilienceTests` (4/4 tests) passed live on `macmini`. |
| 11 | `GCControllerSource` sets `GCController.shouldMonitorBackgroundEvents = true`, uses dedicated serial `handlerQueue`, disables `buttonHome` system gesture where permitted, binds all 5 chord buttons, reports battery, and rescans on wake | ✓ VERIFIED | Inspected `GCControllerSource.swift` lines 41, 109–132, 198–239; compiled cleanly with 0 warnings on Swift 6.1.2 `MacOSX15.5.sdk`. |
| 12 | `IOHIDPassiveSource` opens strictly passively (`kIOHIDOptionsTypeNone`), schedules on GCD with cancel-handler-safe context release, checks `IOHIDCheckAccess(.listenEvent)` passively, matches only Gamepad/Multi-Axis & Consumer `0x0C`/`0x0223` filtered to Xbox/gamepads (zero keyboard usage), and logs Microsoft `0x045E` `.debug` telemetry | ✓ VERIFIED | Inspected `IOHIDPassiveSource.swift` lines 115–201 & 204–353; static scan confirmed 0 `kIOHIDOptionsTypeSeizeDevice` and 0 keyboard usage pages; compiled cleanly with 0 warnings. |
| 13 | `DualGamepadAdapter`, `LoginItemService` (`SMAppService.mainApp`), `PermissionsService` (`IOHIDCheckAccess`/`RequestAccess` + System Settings deep-links), `DiagnosticFeedbackService`, and `AgentCoordinator` conform verbatim to immutable protocols and wire signals -> `TriggerEngine` -> on-demand deadline `Task` (zero idle polling, zero `UNUserNotificationCenter`) | ✓ VERIFIED | Inspected `DualGamepadAdapter.swift`, `LoginItemService.swift`, `PermissionsService.swift`, `DiagnosticFeedbackService.swift`, `AgentCoordinator.swift`; compiled cleanly with 0 warnings; static scan confirmed 0 `UNUserNotificationCenter` / `SMLoginItemSetEnabled` / `print()`. |
| 14 | `MenuBarPopoverView`, `SettingsView`, `ControllerStatusRow`, `TriggerLogListView`, and `MacGameBarAppShell` render live controller cards, TCC status + actions, Launch at Login + `.requiresApproval` & `/Applications` banners, 50-entry trigger log, diagnostic toggles, 5-preset picker, Game Controller Shortcuts link, and adaptive SF Symbols in English localizable strings | ✓ VERIFIED | Inspected all 5 `MacGameBarUI` source files; zero unguarded macOS 26 symbols; compiled & bundled into verified signed `dist/MacGameBar.app`. |
| 15 | **SC-1 (Physical Hardware):** Launching `MacGameBar.app` on macOS 27.2.1 desktop shows only a menu-bar icon (no Dock / Cmd+Tab) and retains `MacGameBarDev` Input Monitoring TCC across rebuilds | ⚠️ PRESENT_BEHAVIOR_UNVERIFIED | Code & signed bundle verified (`LSUIElement=1`, `.accessory`, `setup-dev-cert.sh` + `dev-run.sh`), but interactive macOS WindowServer & Keychain Always-Trust check requires physical Mac mini session (`01-UAT.md` Test #1 `[pending]`). |
| 16 | **SC-2 (Physical Hardware):** Installing in `/Applications`, toggling Launch at Login ON (`SMAppService.mainApp`), and rebooting/re-logging auto-starts MacGameBar ready for controller input | ⚠️ PRESENT_BEHAVIOR_UNVERIFIED | `LoginItemService` + `LoginItemCoordinatorTests` verified, but real `/Applications` login-session restart / reboot requires physical Mac mini interaction (`01-UAT.md` Test #5 `[pending]`). |
| 17 | **SC-3 (Physical Hardware):** Pressing Xbox Guide over physical Bluetooth 5.x (`0x0C`/`0x0223`) or USB-C from any foreground app on macOS 27.2.1 reliably triggers `guideShortPress` / `guideLongPress` | ⚠️ PRESENT_BEHAVIOR_UNVERIFIED | `GCControllerSource` + `IOHIDPassiveSource` + `TriggerEngine` verified & unit-tested, but physical BLE 5.x & USB-C hardware delivery on macOS 27.2.1 requires physical Xbox controller (`01-UAT.md` Test #2 `[pending]`). |
| 18 | **SC-4 (Physical Hardware):** Pressing 250ms `View + Menu` (and switching presets) triggers cleanly under live macOS Game Controllers shortcut / Steam foreground contention | ⚠️ PRESENT_BEHAVIOR_UNVERIFIED | All 5 presets & 250ms boundaries verified in `FallbackChordTests` + wired in `GCControllerSource`/`SettingsView`, but live contention requires physical controller (`01-UAT.md` Test #3 `[pending]`). |
| 19 | **SC-5 (Physical Hardware):** Power-cycling a Bluetooth Xbox controller and waking the Mac mini from Sleep silently re-attaches controller input without restarting MacGameBar | ⚠️ PRESENT_BEHAVIOR_UNVERIFIED | `NSWorkspace.didWakeNotification` handling + `ReconnectResilienceTests` verified, but real Bluetooth sleep & macOS Sleep/Wake cycle requires physical hardware (`01-UAT.md` Test #4 `[pending]`). |

**Score:** 14/19 truths verified (5 present, behavior-unverified — all 5 are physical Mac mini / Xbox controller hardware checks tracked honestly as `[pending]` in `01-UAT.md`; **0 code gaps**).

### Required Artifacts

All 38 unique implementation, config, script, CI, and test files exist on disk, contain substantive non-stub implementations, and are wired end-to-end (`gsd-tools query verify.artifacts` passed 40/40 entries across Plans `01-01`..`01-05`):

| Artifact | Expected | Status | Details |
|----------|----------|--------|---------|
| `Packages/MacGameBar/Package.swift` | Swift 6.0 / macOS 15+ manifest, `dependencies: []`, 5 targets | ✓ VERIFIED | 53 lines; builds arm64 `MacGameBar` + runs 35 tests cleanly. |
| `Packages/MacGameBar/Sources/MacGameBarCore/Models/DomainModels.swift` | Foundation-only `Sendable` domain models + 5-preset `FallbackChordPreset` | ✓ VERIFIED | 238 lines; Foundation-only; tested by `AgentStateTests` & `DiagnosticLogTests`. |
| `Packages/MacGameBar/Sources/MacGameBarCore/Models/AgentDiagnostics.swift` | `MenuBarIconState`, 50-entry `TriggerLogBuffer`, `AgentSettings`, `ApplicationInstallLocation`, `LoginItemStateController` | ✓ VERIFIED | 114 lines; Foundation-only; tested by `AgentStateTests`, `DiagnosticLogTests`, `LoginItemCoordinatorTests`. |
| `Packages/MacGameBar/Sources/MacGameBarCore/Protocols/AgentServiceProtocols.swift` | Immutable `ControllerInputServing`, `PermissionsChecking`, `LoginItemManaging` protocols | ✓ VERIFIED | 35 lines; Foundation-only; conformed verbatim by `MacGameBarMacOS`. |
| `Packages/MacGameBar/Sources/MacGameBarCore/Engine/MonotonicClock.swift` | `MonotonicClock` + `SystemMonotonicClock` | ✓ VERIFIED | 18 lines; Foundation-only (`systemUptime` + `Date()`). |
| `Packages/MacGameBar/Sources/MacGameBarCore/Engine/GuideDeduplicator.swift` | 50ms cross-source Guide press/release coalescer | ✓ VERIFIED | 82 lines; Foundation-only; 5 tests pass in `DualSourceDeduplicationTests`. |
| `Packages/MacGameBar/Sources/MacGameBarCore/Engine/TriggerEngine.swift` | Pure clock-injected trigger state machine (zero timers/sleeps) | ✓ VERIFIED | 284 lines; Foundation-only; 18 tests pass across 4 suites. |
| `Packages/MacGameBar/Sources/MacGameBarMacOS/Input/GCControllerSource.swift` | Background `GCController` monitor + serial `handlerQueue` + 5 chord buttons | ✓ VERIFIED | 303 lines; wired into `DualGamepadAdapter`. |
| `Packages/MacGameBar/Sources/MacGameBarMacOS/Input/IOHIDPassiveSource.swift` | Passive GCD `IOHIDManager` (`0x0C`/`0x0223`, `kIOHIDOptionsTypeNone`) | ✓ VERIFIED | 353 lines; cancel-handler release; zero keyboard matching; wired into `DualGamepadAdapter`. |
| `Packages/MacGameBar/Sources/MacGameBarMacOS/Input/DualGamepadAdapter.swift` | `ControllerInputServing` uniting GC + HID + `NSWorkspace.didWakeNotification` | ✓ VERIFIED | 185 lines; wired into `AgentCoordinator`. |
| `Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/LoginItemService.swift` | `LoginItemManaging` wrapping `SMAppService.mainApp` | ✓ VERIFIED | 53 lines; live status reads; wired into `AgentCoordinator`. |
| `Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/PermissionsService.swift` | `PermissionsChecking` wrapping `IOHIDCheckAccess`/`RequestAccess` + Settings URLs | ✓ VERIFIED | 70 lines; wired into `AgentCoordinator`. |
| `Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/DiagnosticFeedbackService.swift` | AppKit `NSSound` + `.nonactivatingPanel` 1.5s test banner | ✓ VERIFIED | 166 lines; zero `UNUserNotificationCenter`; wired into `AgentCoordinator`. |
| `Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift` | `@MainActor @Observable` coordinator wiring `DualGamepadAdapter` -> `TriggerEngine` | ✓ VERIFIED | 374 lines; single on-demand cancellable deadline `Task`; `UserDefaults` persistence. |
| `Packages/MacGameBar/Sources/MacGameBarUI/MacGameBarAppShell.swift` | `MacGameBarAppDelegate` (`.accessory`, eager `start()`) + `MacGameBarRootScene` | ✓ VERIFIED | 62 lines; mounts `MenuBarPopoverView`, `SettingsView`, adaptive SF Symbol icon. |
| `Packages/MacGameBar/Sources/MacGameBarUI/MenuBarPopoverView.swift` | Rich English `MenuBarExtra(.window)` popover | ✓ VERIFIED | 329 lines; live bindings to all `AgentCoordinator` observables & actions. |
| `Packages/MacGameBar/Sources/MacGameBarUI/SettingsView.swift` | Grouped macOS Settings `Form` | ✓ VERIFIED | 154 lines; curated 5-preset picker, diagnostics, Input Monitoring & Game Controller deep-links, Launch at Login. |
| `Packages/MacGameBar/Sources/MacGameBarUI/Components/ControllerStatusRow.swift` | Controller name, transport badge, battery SF Symbol/%, Active pill | ✓ VERIFIED | 108 lines; rendered by `MenuBarPopoverView`. |
| `Packages/MacGameBar/Sources/MacGameBarUI/Components/TriggerLogListView.swift` | Bounded rolling Last Trigger log + Clear action | ✓ VERIFIED | 151 lines; rendered by `MenuBarPopoverView`. |
| `Packages/MacGameBar/Sources/MacGameBarApp/MacGameBarApp.swift` & `App/MacGameBarApp.swift` | Thin `@main` entry points (SwiftPM CLT & XcodeGen) | ✓ VERIFIED | 11 lines each; wire `MacGameBarAppDelegate` & `MacGameBarRootScene`. |
| `App/Info.plist`, `App/MacGameBar.entitlements`, `project.yml`, `LICENSE`, `.gitignore` | Bundle metadata, Hardened Runtime entitlements, XcodeGen spec, MIT License | ✓ VERIFIED | Validated via `plutil -lint`, `ruby -ryaml`, `defaults read`, and `codesign`. |
| `scripts/setup-dev-cert.sh`, `scripts/dev-run.sh`, `scripts/tcc-reset.sh`, `.github/workflows/ci.yml` | Persistent LibreSSL 3.3.6 cert helper, CLT bundle assembler/signer, TCC reset, `macos-26` CI | ✓ VERIFIED | `bash -n` exit 0, `100755` LF, `dev-run.sh --build-only --adhoc` & `codesign --verify` passed live. |
| `Packages/MacGameBar/Tests/MacGameBarCoreTests/*.swift` (8 suites) | 35 deterministic Swift Testing unit tests | ✓ VERIFIED | 35/35 tests passed in `0.001s` live on `macmini`. |

### Key Link Verification

| From | To | Via | Status | Details |
|------|----|-----|--------|---------|
| `MacGameBarApp.swift` (SwiftPM & XcodeGen) | `MacGameBarAppShell.swift` | `@NSApplicationDelegateAdaptor(MacGameBarAppDelegate.self)` + `MacGameBarRootScene(coordinator:)` | ✓ WIRED | Verified by direct code inspection & Swift 6.1.2 `MacGameBar` product build. |
| `MacGameBarAppShell.swift` | `AgentCoordinator.swift` | `applicationDidFinishLaunching` calls `coordinator.start()`; `applicationWillTerminate` calls `coordinator.stop()`; `MenuBarExtra` label reads `coordinator.menuBarIconState` | ✓ WIRED | Verified lines 14–60 of `MacGameBarAppShell.swift`. |
| `MacGameBarAppShell.swift` | `MenuBarPopoverView.swift` & `SettingsView.swift` | `MenuBarExtra` mounts `MenuBarPopoverView(coordinator:)`; `Settings` scene mounts `SettingsView(coordinator:)` | ✓ WIRED | Verified lines 32–42 of `MacGameBarAppShell.swift`. |
| `MenuBarPopoverView.swift` & `SettingsView.swift` | `AgentCoordinator.swift` | Reads live `@Observable` properties (`connectedControllers`, `permissionsStatus`, `loginItemStatus`, `triggerLog`, `settings`) and invokes coordinator mutations & deep-link actions | ✓ WIRED | Verified direct bindings and `.onAppear { coordinator.refreshSystemStatuses() }`. |
| `AgentCoordinator.swift` | `DualGamepadAdapter.swift` & `TriggerEngine.swift` | Consumes `inputService.signalStream` & `controllersStream`, invokes `triggerEngine.handle`/`tick`, schedules single cancellable `deadlineTask`, records `TriggerEvent` | ✓ WIRED | Verified lines 59–114 & 228–281 of `AgentCoordinator.swift`. |
| `DualGamepadAdapter.swift` | `GCControllerSource.swift` & `IOHIDPassiveSource.swift` | Merges both signal streams, correlates HID transport hints with GCController snapshots, handles `NSWorkspace.didWakeNotification` | ✓ WIRED | Verified lines 45–184 of `DualGamepadAdapter.swift`. |
| `scripts/dev-run.sh` | `App/Info.plist` & `App/MacGameBar.entitlements` | Copies `Info.plist`, writes `PkgInfo`, signs with `--options runtime --entitlements` and verifies via `codesign --verify --verbose=2` | ✓ WIRED | Verified live execution on `ssh macmini`. |
| `project.yml` | `Packages/MacGameBar/Package.swift` | Local package reference linking `MacGameBarCore`, `MacGameBarMacOS`, `MacGameBarUI` | ✓ WIRED | Verified YAML syntax and matching target/product names. |

### Data-Flow Trace (Level 4)

| Artifact | Data Variable | Source | Produces Real Data | Status |
|----------|---------------|--------|--------------------|--------|
| `MenuBarPopoverView.swift` | `coordinator.connectedControllers` | `GCController.controllers()` + `IOHIDPassiveSource.transportHints()` via `DualGamepadAdapter.controllersStream` | Yes (real macOS GameController & IOKit HID inventory) | ✓ FLOWING |
| `MenuBarPopoverView.swift` | `coordinator.permissionsStatus` | `IOHIDCheckAccess(kIOHIDRequestTypeListenEvent)` via `PermissionsService` | Yes (real TCC query) | ✓ FLOWING |
| `MenuBarPopoverView.swift` & `SettingsView.swift` | `coordinator.loginItemStatus` | `SMAppService.mainApp.status` via `LoginItemService` (uncached live read) | Yes (real ServiceManagement status) | ✓ FLOWING |
| `TriggerLogListView.swift` | `coordinator.triggerLog.entries` | `DualGamepadAdapter.signalStream` -> `TriggerEngine` -> `AgentCoordinator.recordDiagnosticTrigger` | Yes (real trigger events, capped at 50 newest-first) | ✓ FLOWING |
| `SettingsView.swift` | `coordinator.settings.fallbackChordPreset` | `UserDefaults.standard` validated via `FallbackChordPreset(persistedRawValue:)` -> `triggerEngine.setFallbackChordPreset` | Yes (persisted & live-applied) | ✓ FLOWING |

### Behavioral Spot-Checks (Live `ssh -o BatchMode=yes macmini`)

Executed live on `arm64`, `macOS 27.2.1` (`26B131`), `Apple Swift version 6.1.2`:

| Behavior | Command | Result | Status |
|----------|---------|--------|--------|
| Plist & Entitlements lint | `plutil -lint App/Info.plist App/MacGameBar.entitlements` | `App/Info.plist: OK`, `App/MacGameBar.entitlements: OK` (exit 0) | ✓ PASS |
| Shell script syntax check | `bash -n scripts/setup-dev-cert.sh scripts/dev-run.sh scripts/tcc-reset.sh` | Exit 0 (`BASH_SYNTAX_OK`) | ✓ PASS |
| YAML syntax validation | `ruby -ryaml -e 'YAML.load_file("project.yml"); YAML.load_file(".github/workflows/ci.yml")'` | Exit 0 (`YAML_OK`) | ✓ PASS |
| Core pure-Swift unit test suite | `swift test --package-path Packages/MacGameBar` | `Test run with 35 tests passed after 0.001 seconds.` across all 8 suites (0 warnings, exit 0) | ✓ PASS |
| Executable product build | `swift build --package-path Packages/MacGameBar --product MacGameBar` | `Build of product 'MacGameBar' complete! (0.15s)` (0 warnings, exit 0) | ✓ PASS |
| `.app` bundle assembly & Hardened Runtime ad-hoc sign | `./scripts/dev-run.sh --build-only --adhoc` | Built & signed `dist/MacGameBar.app` (exit 0) | ✓ PASS |
| Code signature, Hardened Runtime & entitlement verification | `codesign --verify --verbose=2 dist/MacGameBar.app` + `codesign -dvv` + `codesign -d --entitlements - --xml` | `valid on disk`, `satisfies its Designated Requirement`, `Mach-O thin (arm64)`, `flags=0x10002(adhoc,runtime)`, `com.apple.security.app-sandbox = false` only, `LSUIElement=1`, `CFBundleIdentifier=com.macgamebar.MacGameBar` | ✓ PASS |

### Security, Threat & Prohibition Audit

Static scan across all Swift, plist, entitlement, script, YAML, and git index files:

| Invariant / Prohibition | Scan Result | Status |
|-------------------------|-------------|--------|
| Zero `kIOHIDOptionsTypeSeizeDevice` (strictly `kIOHIDOptionsTypeNone`) | 0 hits (`IOHIDPassiveSource.swift` passes `IOOptionBits(kIOHIDOptionsTypeNone)` throughout) | ✓ VERIFIED |
| Zero keyboard HID usage matching (`kHIDUsage_GD_Keyboard` / `Keypad` / `KeyboardOrKeypad`) | 0 hits; matched only Gamepad, Multi-Axis, Consumer+VID `0x045E`, Consumer `0x0223` | ✓ VERIFIED |
| Zero App Sandbox (`com.apple.security.app-sandbox = true`) & zero relaxed Hardened Runtime keys | 0 hits; signed bundle embeds strictly `app-sandbox = false` | ✓ VERIFIED |
| Zero deprecated APIs (`SMLoginItemSetEnabled`, `activateIgnoringOtherApps`) | 0 hits (`SMAppService.mainApp` and `NSApp.activate()` used) | ✓ VERIFIED |
| Zero `print()` calls in Swift sources | 0 hits (`os.Logger(subsystem: "com.macgamebar.MacGameBar", ...)` used exclusively) | ✓ VERIFIED |
| Zero `UNUserNotificationCenter` usage | 0 hits (Phase 1 reconnects are completely silent per D-08) | ✓ VERIFIED |
| Zero unguarded macOS 26 SDK symbols (`NSGlassEffectView` / `.glassEffect`) | 0 hits; compiles cleanly on `MacOSX15.5.sdk` | ✓ VERIFIED |
| Zero non-Foundation imports or timers/sleeps in `MacGameBarCore` | 0 hits | ✓ VERIFIED |
| Zero committed `.xcodeproj`, `.pbxproj`, `.p12`, `.key`, `.crt` files | 0 hits in `git ls-files`; excluded in `.gitignore` | ✓ VERIFIED |
| Zero `MainActor.assumeIsolated` off-main hazards | 0 hits | ✓ VERIFIED |
| Zero debt/stub markers (`TBD`, `FIXME`, `XXX`, `TODO`, `HACK`, `PLACEHOLDER`) | 0 hits | ✓ VERIFIED |

*Note (ADR-550 D4):* All 10 `judgment`-tier prohibitions across Plans `01-01`..`01-05` passed automated static verification with 0 violations; human review remains recommended alongside the physical Mac mini UAT checklist.

### Requirements Coverage

| Requirement | Source Plan(s) | Description | Status | Evidence |
|-------------|----------------|-------------|--------|----------|
| `AGENT-01` | `01-01`, `01-02`, `01-04`, `01-05` | Silent menu-bar agent (`LSUIElement`, no Dock icon) with settings, controller status, and Quit | ? NEEDS HUMAN *(code/build ✓)* | `Info.plist` (`LSUIElement=1`), `.accessory` policy, `MenuBarPopoverView`, `SettingsView`, signed `dist/MacGameBar.app` verified; desktop GUI & `MacGameBarDev` TCC persistence pending `01-UAT.md` #1. |
| `AGENT-02` | `01-01`, `01-02`, `01-04`, `01-05` | Opt-in Launch at Login (`SMAppService.mainApp`) | ? NEEDS HUMAN *(code/build ✓)* | `LoginItemService`, `LoginItemStateController`, `LoginItemCoordinatorTests` (4/4 pass), UI `.requiresApproval` & `/Applications` banners verified; physical `/Applications` reboot pending `01-UAT.md` #5. |
| `AGENT-03` | `01-03`, `01-04`, `01-05` | Automatic silent reconnect across macOS sleep/wake & Bluetooth controller power-on | ? NEEDS HUMAN *(code/build ✓)* | `DualGamepadAdapter` (`NSWorkspace.didWakeNotification`), `TriggerEngine` flush, `ReconnectResilienceTests` (4/4 pass) verified; physical BT power-cycle & Mac sleep/wake pending `01-UAT.md` #4. |
| `INPUT-01` | `01-03`, `01-04`, `01-05` | Summon/dismiss via Xbox Guide over Bluetooth 5.x (`0x0C`/`0x0223`) or USB-C | ? NEEDS HUMAN *(code/build ✓)* | `GCControllerSource`, `IOHIDPassiveSource`, `GuideDeduplicator`, `TriggerEngine`, 10/10 Guide/dedup unit tests verified; physical BLE 5.x & USB-C capture pending `01-UAT.md` #2. |
| `INPUT-02` | `01-03`, `01-04`, `01-05` | Configurable fallback gamepad chord (default `View + Menu`, 250ms) under Guide contention | ? NEEDS HUMAN *(code/build ✓)* | All 5 curated `FallbackChordPreset` options, 250ms per-controller isolation, `FallbackChordTests` (6/6 pass), `SettingsView` picker verified; physical contention test pending `01-UAT.md` #3. |

Orphaned Phase 1 requirements in `.planning/REQUIREMENTS.md`: **None (0 orphaned).**

### Anti-Patterns Found

| File | Line | Pattern | Severity | Impact |
|------|------|---------|----------|--------|
| *(none)* | — | Zero `TBD`/`FIXME`/`XXX`/`TODO`/`HACK`/`PLACEHOLDER`, zero `print()`, zero empty stubs | — | None |

### Human Verification Required

All 5 items below are tracked verbatim as `[pending]` in `.planning/phases/01-native-agent-foundation-dual-layer-controller-engine/01-UAT.md` and require physical interaction with the Apple Silicon Mac mini (`macOS 27.2.1`) and an Xbox Wireless Controller:

### 1. Persistent Local Dev Certificate & Menu-Bar Agent (`01-UAT.md` #1 — `AGENT-01`, `D-09`)

**Test:** Run `./scripts/setup-dev-cert.sh` on the Mac mini, mark `MacGameBarDev` as **Always Trust (Code Signing)** in Keychain Access, run `./scripts/dev-run.sh`, grant **Input Monitoring**, then rebuild and relaunch via `./scripts/dev-run.sh`.
**Expected:** MacGameBar runs solely in the menu bar (outline icon when idle, no Dock or Cmd+Tab icon) and Input Monitoring remains **Granted** across rebuilds without re-prompting.
**Why human:** Requires interactive macOS WindowServer GUI and Keychain Always-Trust authorization.

### 2. Bluetooth 5.x (`0x0C`/`0x0223`) & USB-C Guide Button Capture (`01-UAT.md` #2 — `INPUT-01`, `D-06`, `D-07`)

**Test:** Pair/connect physical Xbox Wireless Controller over Bluetooth 5.x, enable **Diagnostic Sound** (and optionally **Test Banner**), focus Finder/Safari, short-press Guide (`<500ms`), hold Guide (`~700ms`), then connect via USB-C cable and repeat (checking `log stream --level debug --predicate 'subsystem == "com.macgamebar.MacGameBar"'` if USB Guide usage differs).
**Expected:** Icon switches to filled gamepad with transport badge (`BLE`/`BT`/`USB`) and battery %; short press logs `Guide Short` once (`<500ms`); hold logs `Guide Long` once at `~500ms` with zero release duplicate; 2nd controller takes `Active` on press.
**Why human:** Requires physical Xbox controller BLE 5.x & USB-C hardware on macOS 27.2.1.

### 3. Configurable 250ms Fallback Chord Under Contention (`01-UAT.md` #3 — `INPUT-02`, `D-04`, `D-05`)

**Test:** With Finder or Steam focused, quick-tap `View + Menu` (`<250ms`), then hold `View + Menu` (`~300ms`), then switch presets in **Settings** (`LB + RB + Menu`, `Disabled`, back to `View + Menu`).
**Expected:** Quick tap produces zero trigger; `~300ms` hold logs `Chord: View + Menu`; preset changes apply live.
**Why human:** Requires physical Xbox controller input under live macOS 27.2.1 / Steam foreground contention.

### 4. Silent Sleep/Wake & Bluetooth Power-Cycle Reconnect (`01-UAT.md` #4 — `AGENT-03`, `D-08`)

**Test:** Hold Guide 6 seconds to power off the Bluetooth Xbox controller, power it back on, then put the Mac mini to Sleep, wake it, and press Guide and `View + Menu`.
**Expected:** Icon reverts silently to outline (zero OS notification popups) on power-off, flips back to filled on reconnect, and Guide + `View + Menu` trigger immediately after power-cycle and Sleep/Wake without restarting MacGameBar.
**Why human:** Requires physical Bluetooth hardware power-cycle and macOS Sleep/Wake cycle.

### 5. Opt-In Launch at Login Reboot Test (`01-UAT.md` #5 — `AGENT-02`, `D-03`)

**Test:** Copy signed `dist/MacGameBar.app` to `/Applications/MacGameBar.app`, launch, verify **Launch at Login** defaults OFF, enable it (approving in System Settings -> Login Items if `.requiresApproval` appears), log out & back in (or reboot).
**Expected:** MacGameBar starts automatically and silently in the menu bar and immediately accepts controller triggers with zero mouse clicks.
**Why human:** Requires physical `/Applications` installation and real macOS logout/reboot session restart.

### Gaps Summary

**0 code, build, test, wiring, or security gaps found.** Every automated artifact, Swift 6.1.2 build, `35/35` Swift Testing unit test across all 8 suites, `plutil -lint`, `bash -n`, YAML check, Hardened Runtime `codesign --verify --verbose=2` check, and security/threat invariant passed live verification. Overall status is set strictly to `human_needed` solely because the 5 physical Xbox controller / macOS desktop / Sleep-Wake / Login Items reboot checks require hands-on hardware execution and remain transparently tracked as `[pending]` in `01-UAT.md`.

---

_Verified: 2026-12-03T10:27:33Z_
_Verifier: the agent (gsd-verifier)_
