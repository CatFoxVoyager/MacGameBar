# Phase 1: Native Agent Foundation & Dual-Layer Controller Engine - Context

**Gathered:** 2026-12-03
**Status:** Ready for planning

<domain>
## Phase Boundary

Deliver the foundational native macOS background menu-bar agent (`LSUIElement = true`, opt-in `SMAppService.mainApp` login launch), the Windows-authorable XcodeGen + SwiftPM + Apple Silicon GitHub Actions CI & local dev-signing workspace, and the dual-layer Xbox controller engine (`GCController` + passive `IOHIDManager` matching Consumer Page `0x0C`/`0x0223`) with configurable fallback chord detection and sleep/wake Bluetooth reconnect resilience (`AGENT-01`, `AGENT-02`, `AGENT-03`, `INPUT-01`, `INPUT-02`).

Out of scope for Phase 1: floating Game Bar overlay (`NSPanel`) and 10-foot navigation UI (Phase 2), Steam discovery/launching (Phase 3), Xbox Cloud/Remote Play runners (Phase 4), unified hub & session lifecycle (Phase 5), and full First-Run Onboarding Wizard / Sparkle / notarized DMG release pipeline (Phase 6).

</domain>

<decisions>
## Implementation Decisions

### Menu-Bar Popover & Phase 1 Diagnostics
- **D-01:** Use a rich SwiftUI `MenuBarExtra(.window)` popover (English UI only for v1, using standard SwiftUI localizable strings for future String Catalog localization) displaying live connected controller info (name, transport BT/USB, battery level), Input Monitoring TCC permission status with a direct System Settings button, opt-in *Launch at Login* toggle, live **Last Trigger** diagnostic log, Settings access, and Quit.
- **D-02:** Provide live Phase 1 hardware verification feedback before Phase 2's overlay exists: brief menu-bar icon state pulse on trigger, rolling in-popover trigger event log (recording source `GCController` vs. `IOHIDManager`, trigger type, timestamp, hold duration), and an optional **Diagnostic Sound / Test Banner** toggle so the maintainer can verify Guide and chord triggers from the couch on the M3 Mac mini.
- **D-03:** Use an adaptive SF Symbol menu-bar icon (outline gamepad when no controller is connected, filled gamepad when connected, brief accent/pulse state on trigger). Keep *Launch at Login* (`SMAppService.mainApp`) **OFF by default** as an explicit opt-in toggle, showing a status indicator and direct link to *System Settings → Login Items* whenever `SMAppService.status == .requiresApproval`.

### Trigger Behavior & Fallback Chord Rules
- **D-04:** Require a brief **~250ms simultaneous hold** for the configurable fallback gamepad chord (default `View + Menu`) to prevent accidental triggers in games that tap View (map) and Menu (pause) quickly.
- **D-05:** Expose fallback chord configuration via a **curated safe preset list** (`View + Menu` default, `LB + RB + View`, `LB + RB + Menu`, `Menu + L3`, or `Disabled`) rather than a free-form button recorder, preventing users from trapping themselves on core gameplay buttons (`A`/`B`).
- **D-06:** Emit distinct `guideShortPress` (on button release `< 500ms`) and `guideLongPress` (once held `>= 500ms`) trigger events inside `MacGameBarCore` starting in Phase 1 so Phase 4's Context-Aware Guide Arbitration works cleanly without engine refactoring. Outside Xbox streams (including all of Phase 1), both map cleanly to the MacGameBar summon/dismiss trigger signal.

### Multiple Controllers & Reconnect Feedback
- **D-07:** **Any connected Xbox controller** can trigger MacGameBar (both Guide button and fallback chord) and becomes the active navigating controller — no Player 1 lock — supporting couch co-op and seamless controller swaps when a battery dies.
- **D-08:** Handle macOS sleep/wake and Bluetooth controller power-on reconnection **silently** in Phase 1 (updating the adaptive menu-bar icon and live popover status immediately without requesting `UNUserNotificationCenter` notification permissions; subtle non-intrusive HUD toasts arrive with the overlay in Phase 2).

### Local Mac Mini Dev Workflow & App Identity
- **D-09:** Ship **both** a local Mac mini developer workflow (`./scripts/setup-dev-cert.sh` + `./scripts/dev-run.sh` — supporting **direct SwiftPM Command Line Tools build + `.app` bundle assembly** so builds work on the maintainer's Mac mini with only Swift 6.1.2 CLT installed and no 15 GB `Xcode.app`, **plus** XcodeGen `project.yml` when Xcode is present, signing with a persistent local Keychain identity `MacGameBarDev` so macOS TCC does not silently invalidate Input Monitoring on rebuild) **and** a GitHub Actions macOS Apple Silicon CI workflow (running `swift test`, building via SwiftPM/XcodeGen, and uploading an unsigned/ad-hoc `.app.zip` artifact on push/PR).
- **D-10:** Use Bundle Identifier **`com.macgamebar.MacGameBar`** — **Reversibility:** costly — changing the bundle ID after installation resets macOS TCC Input Monitoring/Accessibility grants, `UserDefaults` preferences domain, and `SMAppService` login item registration.
- **D-11:** License the open-source repository under the **MIT License** (include `LICENSE` at repo root in Phase 1).

### the agent's Discretion
- Exact SwiftPM target layout inside `Packages/MacGameBarCore` and `project.yml` folder structure, provided pure-Swift core logic stays cleanly decoupled from AppKit/IOKit/GameController for headless CI `swift test`.
- Exact SF Symbol variant (`gamecontroller` / `gamecontroller.fill`) and popover spacing/styling following clean native macOS conventions.
- Internal 50ms deduplication window implementation details between `GCController` and passive `IOHIDManager` (`kIOHIDOptionsTypeNone`).

</decisions>

<canonical_refs>
## Canonical References

**Downstream agents MUST read these before planning or implementing.**

### Project Scope & Requirements
- `.planning/PROJECT.md` — Core value, constraints (Apple Silicon arm64, macOS 15–27+, English-only v1, Windows-authored repo), and high-level key decisions.
- `.planning/REQUIREMENTS.md` — Phase 1 requirement definitions (`AGENT-01`, `AGENT-02`, `AGENT-03`, `INPUT-01`, `INPUT-02`) and traceability.
- `.planning/ROADMAP.md` — Phase 1 goal, `Mode: mvp`, and 5 observable success criteria.

### Architecture, Stack & macOS Pitfalls Research
- `.planning/research/SUMMARY.md` — Reconciled v1 architectural decisions, Phase 1 rationale, and macOS 27 hardware verification checklist.
- `.planning/research/STACK.md` — Prescriptive Swift 6 + SwiftPM + XcodeGen `2.49.x` + GitHub Actions (`macos-26`/`xcode-27`) + `SMAppService.mainApp` + non-sandboxed Hardened Runtime entitlements.
- `.planning/research/ARCHITECTURE.md` — 3-layer `MacGameBarCore` / `MacGameBarMacOS` / `MacGameBarUI` boundaries, `DualGamepadAdapter` (`GCController` + passive `IOHIDManager` 50ms dedup), `TriggerDetector`, and CI testability boundaries.
- `.planning/research/PITFALLS.md` — Pitfall 1 (Xbox Guide hijack by macOS/Steam), Pitfall 2 (BLE 5.x `0x0C`/`0x0223` vs. USB HID divergence & `shouldMonitorBackgroundEvents = true` + serial `handlerQueue`), Pitfall 8 (ad-hoc signing TCC CDHash invalidation, App Sandbox incompatibility).

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- None — greenfield repository (mechanically verified via workspace directory listing: only `.planning/` and `GEMINI.md` exist at repo root; zero Swift, XcodeGen, or CI files exist yet).

### Established Patterns
- Non-sandboxed macOS `.accessory` (`LSUIElement = true`) application with Hardened Runtime, never committing generated `.xcodeproj` files (only `project.yml` + `Packages/MacGameBarCore/Package.swift`).
- Strict Swift 6 concurrency (`@MainActor` UI/agent boundary, dedicated serial `DispatchQueue` for `GCController.handlerQueue` and `IOHIDManager` run-loop/queue isolation, `Sendable` events across module boundaries).

### Integration Points
- Phase 1 defines the core trigger & controller contracts (`ControllerEvent`, `TriggerEvent` with `guideShortPress` / `guideLongPress` / `fallbackChord`, `ConnectedControllerSnapshot`, `PermissionsService`) that Phase 2 (`OverlayPanelController` + `FocusNavigationEngine`), Phase 4 (Context-Aware Guide Arbitration), and Phase 6 (Guided Onboarding Wizard) will consume directly.

</code_context>

<specifics>
## Specific Ideas

- Maintainer develops on Windows (`d:\code\gamebar-macosx`) and hardware-tests on a physical Apple Silicon Mac mini (verified via SSH `macmini`: **Apple M2**, `arm64`, **macOS 27.2.1** build `26B131`, **Apple Swift 6.1.2** Command Line Tools `/Library/Developer/CommandLineTools`, Homebrew `7.0.15`, **no `Xcode.app` installed**, `/Applications/Steam.app` present, no Chromium browser installed yet). Because passwordless SSH (`ssh macmini`) is configured and Swift 6.1.2 CLT is available directly on the Mac mini, Phase 1 executors can run real `swift build` and `swift test` directly on the Mac mini over SSH!
- Phase 1's live popover diagnostic log + optional sound/banner toggle is specifically intended to make verifying BLE 5.x / USB-C Guide button and `View + Menu` chord triggers effortless from the couch before Phase 2 adds the translucent Game Bar overlay.
- English-only UI for v1, with standard SwiftUI localizable strings so French and other translations (`POL-07`) can be added cleanly post-v1.

</specifics>

<deferred>
## Deferred Ideas

None — discussion stayed within phase scope.

</deferred>

---

*Phase: 01-native-agent-foundation-dual-layer-controller-engine*
*Context gathered: 2026-12-03*
