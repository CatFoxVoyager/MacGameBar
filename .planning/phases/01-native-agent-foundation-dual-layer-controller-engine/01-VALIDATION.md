---
phase: "1"
slug: "native-agent-foundation-dual-layer-controller-engine"
status: validated
nyquist_compliant: true
wave_0_complete: true
created: "2026-12-03"
validated: "2026-12-03T10:27:33Z"
---

# Phase 1 — Validation Strategy

> Per-phase validation contract for feedback sampling during execution.

---

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | Swift Testing (`import Testing`, `Testing Library 124.4` bundled in Apple Swift 6.1.2 CLT) |
| **Config file** | `Packages/MacGameBar/Package.swift` — created in Wave 0 / Plan 1 |
| **Quick run command** | `ssh -o BatchMode=yes macmini 'cd ~/Developer/MacGameBar && swift test --package-path Packages/MacGameBar'` |
| **Full suite command** | `ssh -o BatchMode=yes macmini 'set -e; cd ~/Developer/MacGameBar; plutil -lint App/Info.plist App/MacGameBar.entitlements; swift test --package-path Packages/MacGameBar; swift build --package-path Packages/MacGameBar --product MacGameBar; ./scripts/dev-run.sh --build-only --adhoc; codesign --verify --verbose=2 dist/MacGameBar.app'` |
| **Estimated runtime** | ~0.2s incremental `swift test` (`0.001s` test execution for 35 tests on Apple M2) / ~10s full bundle build & verify |

---

## Sampling Rate

- **After every task commit:** Sync workspace via `tar`-over-SSH to `macmini:~/Developer/MacGameBar` and run `swift test --package-path Packages/MacGameBar`
- **After every plan wave:** Run full suite command (`plutil -lint`, `swift test`, `swift build --product MacGameBar`, `./scripts/dev-run.sh --build-only --adhoc`, `codesign --verify`) on `macmini`
- **Before `/gsd-verify-work`:** Full suite must be green on `macmini` (and CI workflow linted) + on-device hardware checklist tracked in `01-UAT.md`
- **Max feedback latency:** 15 seconds

---

## Per-Task Verification Map

| Task ID | Plan | Wave | Requirement | Threat Ref | Secure Behavior | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|------------|-----------------|-----------|-------------------|-------------|--------|
| 01-01-01 | 01 | 1 | AGENT-01, AGENT-02 | T-01-01, T-01-02, T-01-01-SC | Walking skeleton SwiftPM package (`dependencies: []`), immutable service protocols (`ControllerInputServing`, `PermissionsChecking`, `LoginItemManaging`), eager `.accessory` MenuBarExtra shell, and smoke tests | unit + build | `swift test --package-path Packages/MacGameBar --filter AgentStateTests && swift build --package-path Packages/MacGameBar --product MacGameBar` | ✅ | ✅ green |
| 01-01-02 | 01 | 1 | AGENT-01, AGENT-02 | T-01-01, T-01-02 | Bounded 50-entry `TriggerLogBuffer`, safe curated `FallbackChordPreset` persistence fallback, and opt-in OFF `LoginItemManaging` state coordination | unit | `swift test --package-path Packages/MacGameBar --filter "AgentStateTests\|DiagnosticLogTests\|LoginItemCoordinatorTests"` | ✅ | ✅ green |
| 01-02-01 | 02 | 2 | AGENT-01, AGENT-02 | T-01-03, T-01-04 | Least-privilege non-sandboxed Hardened Runtime (`app-sandbox = false` only), valid `LSUIElement = true` & `com.macgamebar.MacGameBar`, MIT `LICENSE`, `.gitignore` excluding key/cert material, and XcodeGen `project.yml` | plist smoke | `plutil -lint App/Info.plist App/MacGameBar.entitlements` | ✅ | ✅ green |
| 01-02-02 | 02 | 2 | AGENT-01, AGENT-02 | T-01-03, T-01-04, T-01-05, T-01-02-SC | LibreSSL 3.3.6 `setup-dev-cert.sh` cleans up `.key`/`.p12` via `trap`, quoted strict bash scripts, pinned GitHub Actions CI, and Hardened Runtime signed `dist/MacGameBar.app` | bundle + script | `bash -n scripts/*.sh && ./scripts/dev-run.sh --build-only --adhoc && codesign --verify --verbose=2 dist/MacGameBar.app` | ✅ | ✅ green |
| 01-03-01 | 03 | 2 | INPUT-01 | T-01-06, T-01-03-SC | Pure clock-injected `GuideDeduplicator` (50ms) and `TriggerEngine` Guide `<500ms` short vs `>=500ms` single-fire long press with zero background timers | unit | `swift test --package-path Packages/MacGameBar --filter "TriggerEngineTests\|DualSourceDeduplicationTests"` | ✅ | ✅ green |
| 01-03-02 | 03 | 2 | INPUT-02, AGENT-03 | T-01-06, T-01-07, T-01-03-SC | Per-controller 250ms curated fallback chord presets (zero cross-controller contamination), multi-controller active handoff, and disconnect/`systemDidWake` flush | unit | `swift test --package-path Packages/MacGameBar` | ✅ | ✅ green |
| 01-04-01 | 04 | 3 | INPUT-01, INPUT-02, AGENT-03 | T-01-08, T-01-09, T-01-04-SC | Passive `IOHIDManager` uses strictly `kIOHIDOptionsTypeNone` (never seizes), never matches keyboard usage pages, filters Consumer `0x0C`/`0x0223` to Xbox VID `0x045E`/gamepads, releases context in cancel handler, and re-arms cleanly on `NSWorkspace.didWakeNotification` | compile + unit | `swift build --package-path Packages/MacGameBar --target MacGameBarMacOS && swift test --package-path Packages/MacGameBar` | ✅ | ✅ green |
| 01-04-02 | 04 | 3 | AGENT-01, AGENT-02, AGENT-03, INPUT-01, INPUT-02 | T-01-10, T-01-04-SC | `LoginItemService` (`SMAppService.mainApp` opt-in OFF, live status), `PermissionsService` (`kIOHIDRequestTypeListenEvent` only + System Settings deep-links), `DiagnosticFeedbackService` (no `UNUserNotificationCenter`), and full `AgentCoordinator` wiring | compile + unit | `swift test --package-path Packages/MacGameBar && swift build --package-path Packages/MacGameBar --product MacGameBar` | ✅ | ✅ green |
| 01-05-01 | 05 | 4 | AGENT-01, AGENT-02, AGENT-03, INPUT-01, INPUT-02 | T-01-11, T-01-05-SC | Rich English `MenuBarExtra(.window)` popover, `SettingsView`, adaptive SF Symbol icon, official System Settings deep-links only, and full signed `dist/MacGameBar.app` verification | full suite + bundle | `plutil -lint App/Info.plist App/MacGameBar.entitlements && swift test --package-path Packages/MacGameBar && ./scripts/dev-run.sh --build-only --adhoc && codesign --verify --verbose=2 dist/MacGameBar.app` | ✅ | ✅ green |
| 01-05-02 | 05 | 4 | AGENT-01, AGENT-02, AGENT-03, INPUT-01, INPUT-02 | T-01-08, T-01-10, T-01-11 | On-device macOS 27.2.1 Apple Silicon hardware verification: persistent `MacGameBarDev` TCC, BLE 5.x + USB-C Guide presses, 250ms `View + Menu` chord, silent sleep/wake reconnect, and `/Applications` Launch at Login reboot | manual hardware UAT | *(deferred to physical Mac mini session — tracked as 5 `[pending]` items in `01-UAT.md`)* | N/A | ⬜ pending (`01-UAT.md`) |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

---

## Wave 0 Requirements

- [x] `Packages/MacGameBar/Package.swift` — SwiftPM multi-target manifest (`swift-tools-version: 6.0`, `platforms: [.macOS(.v15)]`, targets: `MacGameBarCore`, `MacGameBarMacOS`, `MacGameBarUI`, `MacGameBarApp`, `MacGameBarCoreTests`) (Plan `01-01`)
- [x] `Packages/MacGameBar/Sources/MacGameBarCore/Models/DomainModels.swift`, `AgentDiagnostics.swift`, and `Protocols/AgentServiceProtocols.swift` — pure-Swift domain models & immutable service protocols (Plan `01-01`)
- [x] `Packages/MacGameBar/Tests/MacGameBarCoreTests/` — all 8 Swift Testing suites (`AgentStateTests`, `DiagnosticLogTests`, `LoginItemCoordinatorTests` in Plan `01-01`; `TriggerEngineTests`, `DualSourceDeduplicationTests`, `FallbackChordTests`, `MultiControllerTrackerTests`, `ReconnectResilienceTests` in Plan `01-03`) — **35/35 tests passing**
- [x] `App/Info.plist`, `App/MacGameBar.entitlements`, `App/MacGameBarApp.swift`, `project.yml`, `LICENSE`, `.gitignore` (Plan `01-02`)
- [x] `scripts/setup-dev-cert.sh`, `scripts/dev-run.sh` (with `--build-only` and `--adhoc`), `scripts/tcc-reset.sh`, `.github/workflows/ci.yml` (Plan `01-02`)

---

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Test Instructions |
|----------|-------------|------------|-------------------|
| Menu-bar-only presence (`LSUIElement = true`, no Dock icon) & persistent TCC across local rebuilds | AGENT-01 | Requires interactive macOS WindowServer & Keychain Always-Trust setup on physical Mac mini | 1) Run `./scripts/setup-dev-cert.sh`, trust `MacGameBarDev` in Keychain Access. 2) Run `./scripts/dev-run.sh`, verify menu-bar-only icon (no Dock/Cmd+Tab). 3) Grant Input Monitoring, rebuild via `./scripts/dev-run.sh`, verify permission stays granted without re-prompting. *(Tracked in `01-UAT.md` #1)* |
| Opt-in Launch at Login across reboot/logout | AGENT-02 | Requires `/Applications` install and real macOS login-session restart | Copy signed `dist/MacGameBar.app` to `/Applications/MacGameBar.app`, launch, verify toggle defaults OFF, enable Launch at Login (approve in System Settings if `.requiresApproval`), log out & back in, confirm MacGameBar auto-starts silently. *(Tracked in `01-UAT.md` #5)* |
| Bluetooth 5.x (`0x0C`/`0x0223`) & USB-C Xbox Guide short/long press from background apps | INPUT-01 | Requires physical Xbox Wireless Controller hardware over BLE 5.x & USB-C on macOS 27.2.1 | Focus Finder/Safari, enable Diagnostic Sound in popover; short-press Guide (<500ms) → verify `guideShortPress` logged once; hold Guide (~700ms) → verify `guideLongPress` logged once at ~500ms; repeat via USB-C cable and verify transport badge shows `USB`. *(Tracked in `01-UAT.md` #2)* |
| 250ms `View + Menu` fallback chord under macOS/Steam Guide contention & preset switching | INPUT-02 | Requires physical controller while macOS Game Controllers shortcut / Steam is active | Quick-tap View+Menu (<250ms) → verify zero trigger; hold View+Menu (~300ms) with Finder/Steam frontmost → verify `fallbackChord (View + Menu)` fires; switch preset to `LB + RB + Menu` and `Disabled` in Settings and confirm behavior. *(Tracked in `01-UAT.md` #3)* |
| Mac sleep/wake and Bluetooth controller power-cycle reconnect without app restart | AGENT-03 | Requires physical Bluetooth sleep/power-off and macOS Sleep/Wake cycle | Power off Xbox pad (6s hold) → verify silent outline icon; power back on → verify filled icon + immediate Guide/chord trigger; Sleep & wake Mac mini → verify Guide + `View + Menu` still trigger without restarting MacGameBar. *(Tracked in `01-UAT.md` #4)* |

---

## Validation Sign-Off

- [x] All tasks have `<automated>` verify or Wave 0 dependencies
- [x] Sampling continuity: no 3 consecutive tasks without automated verify
- [x] Wave 0 covers all MISSING references
- [x] No watch-mode flags
- [x] Feedback latency < 15s
- [x] `nyquist_compliant: true` set in frontmatter

**Approval:** validated (all automated Nyquist checks green — 35/35 tests, `plutil -lint`, `swift build`, `codesign --verify` on live `macmini`; 5 physical hardware checks tracked as `[pending]` in `01-UAT.md`)
