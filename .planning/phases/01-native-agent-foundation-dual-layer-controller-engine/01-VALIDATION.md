---
phase: "1"
slug: "native-agent-foundation-dual-layer-controller-engine"
status: draft
nyquist_compliant: false
wave_0_complete: false
created: "2026-12-03"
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
| **Full suite command** | `ssh -o BatchMode=yes macmini 'set -e; cd ~/Developer/MacGameBar; plutil -lint App/Info.plist App/MacGameBar.entitlements; swift test --package-path Packages/MacGameBar; swift build --package-path Packages/MacGameBar --product MacGameBar; ./scripts/dev-run.sh --build-only; codesign --verify --verbose=2 dist/MacGameBar.app'` |
| **Estimated runtime** | ~5 seconds (incremental `swift test` on Apple M2) / ~15 seconds (full bundle build & verify) |

---

## Sampling Rate

- **After every task commit:** Sync workspace via `tar`-over-SSH to `macmini:~/Developer/MacGameBar` and run `swift test --package-path Packages/MacGameBar`
- **After every plan wave:** Run full suite command (`plutil -lint`, `swift test`, `swift build --product MacGameBar`, `./scripts/dev-run.sh --build-only`, `codesign --verify`) on `macmini`
- **Before `/gsd-verify-work`:** Full suite must be green on `macmini` (and CI workflow linted) + on-device hardware checklist verified
- **Max feedback latency:** 15 seconds

---

## Per-Task Verification Map

| Task ID | Plan | Wave | Requirement | Threat Ref | Secure Behavior | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|------------|-----------------|-----------|-------------------|-------------|--------|
| 01-01-01 | 01 | 1 | AGENT-01 | T-01-04 | Non-sandboxed Hardened Runtime (`app-sandbox = false` only, no `allow-unsigned-executable-memory` or `disable-library-validation`), valid `LSUIElement = true` & `com.macgamebar.MacGameBar` | bundle smoke | `plutil -lint App/Info.plist App/MacGameBar.entitlements` | ❌ W0 | ⬜ pending |
| 01-01-02 | 01 | 1 | AGENT-01, AGENT-02 | T-01-03 | Persisted `UserDefaults` values validate against curated `FallbackChordPreset` enum; `LoginItemManaging` defaults opt-in OFF | unit | `swift test --package-path Packages/MacGameBar --filter "DiagnosticLogTests\|AgentStateTests\|LoginItemCoordinatorTests"` | ❌ W0 | ⬜ pending |
| 01-02-01 | 02 | 1 | INPUT-01, INPUT-02, AGENT-03 | T-01-01, T-01-02 | Pure-Swift `TriggerEngine` enforces 50ms dual-source dedup, `<500ms`/`>=500ms` Guide press, 250ms curated fallback chord, multi-controller active handoff, and disconnect/wake flush | unit | `swift test --package-path Packages/MacGameBar --filter "TriggerEngineTests\|DualSourceDeduplicationTests\|FallbackChordTests\|MultiControllerTrackerTests\|ReconnectResilienceTests"` | ❌ W0 | ⬜ pending |
| 01-03-01 | 03 | 2 | INPUT-01, INPUT-02, AGENT-03 | T-01-01, T-01-02 | Passive `IOHIDManager` uses strictly `kIOHIDOptionsTypeNone` (never seizes), never matches keyboard usage page, filters Consumer `0x0C`/`0x0223` to Xbox VID `0x045E`/gamepads, and re-arms cleanly on `NSWorkspace.didWakeNotification` | compile + unit | `swift build --package-path Packages/MacGameBar --product MacGameBar` | ❌ W0 | ⬜ pending |
| 01-03-02 | 03 | 2 | AGENT-01, AGENT-02 | T-01-04, T-01-05 | `MacGameBar.app` builds, bundles, and passes `codesign --verify --verbose=2` with `--options runtime`; `setup-dev-cert.sh` cleans up temporary `.key`/`.p12` via `trap` | bundle + script | `./scripts/dev-run.sh --build-only && codesign --verify --verbose=2 dist/MacGameBar.app` | ❌ W0 | ⬜ pending |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

---

## Wave 0 Requirements

- [ ] `Packages/MacGameBar/Package.swift` — SwiftPM multi-target manifest (`swift-tools-version: 6.0`, `platforms: [.macOS(.v15)]`, targets: `MacGameBarCore`, `MacGameBarMacOS`, `MacGameBarUI`, `MacGameBarApp`, `MacGameBarCoreTests`)
- [ ] `Packages/MacGameBar/Tests/MacGameBarCoreTests/` — Swift Testing suites (`TriggerEngineTests`, `DualSourceDeduplicationTests`, `FallbackChordTests`, `MultiControllerTrackerTests`, `ReconnectResilienceTests`, `DiagnosticLogTests`, `LoginItemCoordinatorTests`)
- [ ] `App/Info.plist`, `App/MacGameBar.entitlements`, `project.yml`, `LICENSE`, `.gitignore`
- [ ] `scripts/setup-dev-cert.sh`, `scripts/dev-run.sh` (with `--build-only` and `--adhoc`), `scripts/tcc-reset.sh`, `.github/workflows/ci.yml`

---

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Test Instructions |
|----------|-------------|------------|-------------------|
| Menu-bar-only presence (`LSUIElement = true`, no Dock icon) & persistent TCC across local rebuilds | AGENT-01 | Requires interactive macOS WindowServer & Keychain Always-Trust setup on physical Mac mini | 1) Run `./scripts/setup-dev-cert.sh`, trust `MacGameBarDev` in Keychain Access. 2) Run `./scripts/dev-run.sh`, verify menu-bar-only icon (no Dock/Cmd+Tab). 3) Grant Input Monitoring, rebuild via `./scripts/dev-run.sh`, verify permission stays granted without re-prompting. |
| Opt-in Launch at Login across reboot/logout | AGENT-02 | Requires `/Applications` install and real macOS login-session restart | Copy signed `dist/MacGameBar.app` to `/Applications/MacGameBar.app`, launch, verify toggle defaults OFF, enable Launch at Login (approve in System Settings if `.requiresApproval`), log out & back in, confirm MacGameBar auto-starts silently. |
| Bluetooth 5.x (`0x0C`/`0x0223`) & USB-C Xbox Guide short/long press from background apps | INPUT-01 | Requires physical Xbox Wireless Controller hardware over BLE 5.x & USB-C on macOS 27.2.1 | Focus Finder/Safari, enable Diagnostic Sound in popover; short-press Guide (<500ms) → verify `guideShortPress` logged once; hold Guide (~700ms) → verify `guideLongPress` logged once at ~500ms; repeat via USB-C cable and verify transport badge shows `USB`. |
| 250ms `View + Menu` fallback chord under macOS/Steam Guide contention & preset switching | INPUT-02 | Requires physical controller while macOS Game Controllers shortcut / Steam is active | Quick-tap View+Menu (<250ms) → verify zero trigger; hold View+Menu (~300ms) with Finder/Steam frontmost → verify `fallbackChord (View + Menu)` fires; switch preset to `LB + RB + Menu` and `Disabled` in Settings and confirm behavior. |
| Mac sleep/wake and Bluetooth controller power-cycle reconnect without app restart | AGENT-03 | Requires physical Bluetooth sleep/power-off and macOS Sleep/Wake cycle | Power off Xbox pad (6s hold) → verify silent outline icon; power back on → verify filled icon + immediate Guide/chord trigger; Sleep & wake Mac mini → verify Guide + `View + Menu` still trigger without restarting MacGameBar. |

---

## Validation Sign-Off

- [ ] All tasks have `<automated>` verify or Wave 0 dependencies
- [ ] Sampling continuity: no 3 consecutive tasks without automated verify
- [ ] Wave 0 covers all MISSING references
- [ ] No watch-mode flags
- [ ] Feedback latency < 15s
- [ ] `nyquist_compliant: true` set in frontmatter

**Approval:** pending
