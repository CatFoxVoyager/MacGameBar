# Phase 1: Native Agent Foundation & Dual-Layer Controller Engine - Research

**Researched:** 2026-12-03
**Domain:** Native macOS Background Menu-Bar Agent (`LSUIElement`, `SMAppService.mainApp`), Swift 6.1 Dual-Layer Xbox Controller Input (`GCController` + Passive `IOHIDManager`), SwiftPM CLT + XcodeGen Build & Apple Silicon CI
**Confidence:** HIGH (Build toolchain, Swift Testing on CLT-only macOS, Apple SDK symbols, and LibreSSL dev-cert generation empirically verified on live Apple Silicon Mac mini via `ssh macmini`; macOS 27.2.1 on-device Xbox BLE 5.x / USB-C Guide interception behavior remains MEDIUM/LOW pending interactive controller press verification)

---

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions

#### Menu-Bar Popover & Phase 1 Diagnostics
- **D-01:** Use a rich SwiftUI `MenuBarExtra(.window)` popover (English UI only for v1, using standard SwiftUI localizable strings for future String Catalog localization) displaying live connected controller info (name, transport BT/USB, battery level), Input Monitoring TCC permission status with a direct System Settings button, opt-in *Launch at Login* toggle, live **Last Trigger** diagnostic log, Settings access, and Quit.
- **D-02:** Provide live Phase 1 hardware verification feedback before Phase 2's overlay exists: brief menu-bar icon state pulse on trigger, rolling in-popover trigger event log (recording source `GCController` vs. `IOHIDManager`, trigger type, timestamp, hold duration), and an optional **Diagnostic Sound / Test Banner** toggle so the maintainer can verify Guide and chord triggers from the couch on the M3 Mac mini.
- **D-03:** Use an adaptive SF Symbol menu-bar icon (outline gamepad when no controller is connected, filled gamepad when connected, brief accent/pulse state on trigger). Keep *Launch at Login* (`SMAppService.mainApp`) **OFF by default** as an explicit opt-in toggle, showing a status indicator and direct link to *System Settings → Login Items* whenever `SMAppService.status == .requiresApproval`.

#### Trigger Behavior & Fallback Chord Rules
- **D-04:** Require a brief **~250ms simultaneous hold** for the configurable fallback gamepad chord (default `View + Menu`) to prevent accidental triggers in games that tap View (map) and Menu (pause) quickly.
- **D-05:** Expose fallback chord configuration via a **curated safe preset list** (`View + Menu` default, `LB + RB + View`, `LB + RB + Menu`, `Menu + L3`, or `Disabled`) rather than a free-form button recorder, preventing users from trapping themselves on core gameplay buttons (`A`/`B`).
- **D-06:** Emit distinct `guideShortPress` (on button release `< 500ms`) and `guideLongPress` (once held `>= 500ms`) trigger events inside `MacGameBarCore` starting in Phase 1 so Phase 4's Context-Aware Guide Arbitration works cleanly without engine refactoring. Outside Xbox streams (including all of Phase 1), both map cleanly to the MacGameBar summon/dismiss trigger signal.

#### Multiple Controllers & Reconnect Feedback
- **D-07:** **Any connected Xbox controller** can trigger MacGameBar (both Guide button and fallback chord) and becomes the active navigating controller — no Player 1 lock — supporting couch co-op and seamless controller swaps when a battery dies.
- **D-08:** Handle macOS sleep/wake and Bluetooth controller power-on reconnection **silently** in Phase 1 (updating the adaptive menu-bar icon and live popover status immediately without requesting `UNUserNotificationCenter` notification permissions; subtle non-intrusive HUD toasts arrive with the overlay in Phase 2).

#### Local Mac Mini Dev Workflow & App Identity
- **D-09:** Ship **both** a local Mac mini developer workflow (`./scripts/setup-dev-cert.sh` + `./scripts/dev-run.sh` — supporting **direct SwiftPM Command Line Tools build + `.app` bundle assembly** so builds work on the maintainer's Mac mini with only Swift 6.1.2 CLT installed and no 15 GB `Xcode.app`, **plus** XcodeGen `project.yml` when Xcode is present, signing with a persistent local Keychain identity `MacGameBarDev` so macOS TCC does not silently invalidate Input Monitoring on rebuild) **and** a GitHub Actions macOS Apple Silicon CI workflow (running `swift test`, building via SwiftPM/XcodeGen, and uploading an unsigned/ad-hoc `.app.zip` artifact on push/PR).
- **D-10:** Use Bundle Identifier **`com.macgamebar.MacGameBar`** — **Reversibility:** costly — changing the bundle ID after installation resets macOS TCC Input Monitoring/Accessibility grants, `UserDefaults` preferences domain, and `SMAppService` login item registration.
- **D-11:** License the open-source repository under the **MIT License** (include `LICENSE` at repo root in Phase 1).

### the agent's Discretion
- Exact SwiftPM target layout inside `Packages/MacGameBarCore` and `project.yml` folder structure, provided pure-Swift core logic stays cleanly decoupled from AppKit/IOKit/GameController for headless CI `swift test`.
- Exact SF Symbol variant (`gamecontroller` / `gamecontroller.fill`) and popover spacing/styling following clean native macOS conventions.
- Internal 50ms deduplication window implementation details between `GCController` and passive `IOHIDManager` (`kIOHIDOptionsTypeNone`).

### Deferred Ideas (OUT OF SCOPE)
None — discussion stayed within phase scope.
</user_constraints>

---

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| **AGENT-01** | User can run MacGameBar silently as a background menu-bar agent (`LSUIElement`, no Dock icon) with menu-bar access to settings, controller status, and quit | `App/Info.plist` with `LSUIElement = true` + `NSApp.setActivationPolicy(.accessory)` in `MacGameBarAppDelegate.applicationDidFinishLaunching` + SwiftUI `MenuBarExtra(.window)` displaying live controller list, TCC status, Launch at Login, diagnostic log, Settings, and Quit. Verified `SwiftUI` + `AppKit` compile cleanly on Swift 6.1.2 CLT. |
| **AGENT-02** | User can enable or disable automatic launch at macOS login (`SMAppService.mainApp`) so the controller works immediately after Mac mini boot/wake | `LoginItemService` wrapping `SMAppService.mainApp` (`status`, `register()`, `unregister()`, `SMAppService.openSystemSettingsLoginItems()`). Verified in `MacOSX15.5.sdk/ServiceManagement/SMAppService.h`. Off by default (`D-03`), surfaces `.requiresApproval` badge + System Settings button, and warns if launched outside `/Applications`. |
| **AGENT-03** | User can wake the Mac or power on a sleeping Bluetooth Xbox controller and have MacGameBar automatically re-attach controller input without restarting the app | Subscribe to `GCControllerDidConnect` / `GCControllerDidDisconnect`, `NSWorkspace.didWakeNotification` (re-arms passive `IOHIDManager` cleanly via cancel + recreate and re-scans `GCController.controllers()`), and re-apply `handlerQueue` + `buttonHome?.preferredSystemGestureState = .disabled` on every connect event; clear stale held-button states in `TriggerEngine` on disconnect/wake. |
| **INPUT-01** | User can summon and dismiss MacGameBar from any screen or game by pressing the Xbox Guide button over Bluetooth 5.x (Consumer Page `0x0C`/`0x0223`) or USB-C | Dual-layer `GCControllerSource` (`GCController.shouldMonitorBackgroundEvents = true`, dedicated serial `handlerQueue`, `buttonHome`) + passive `IOHIDPassiveSource` (`kIOHIDOptionsTypeNone`, `IOHIDManagerSetDispatchQueue` + `IOHIDManagerActivate`, matching Consumer Page `0x0C` / `0x0223` `AC Home` + Gamepad `0x01`/`0x05` filtered to Xbox/gamepad devices) coalesced through `TriggerEngine`'s 50ms dedup window and `<500ms` release (`guideShortPress`) vs `>=500ms` hold (`guideLongPress`) classifier. |
| **INPUT-02** | User can summon and dismiss MacGameBar with a configurable fallback gamepad chord (default `View + Menu`) even when macOS or Steam intercepts the Guide button | Pure-Swift `TriggerEngine` chord detector supporting the 5 curated `FallbackChordPreset` values (`viewMenu`, `lbRbView`, `lbRbMenu`, `menuL3`, `disabled`) requiring a 250ms simultaneous hold (`D-04`, `D-05`), driven directly from `GCController` (`buttonOptions`/`buttonMenu`/`leftShoulder`/`rightShoulder`/`leftThumbstickButton`) so it works even without Input Monitoring TCC or when macOS/Steam hijacks Guide. |
</phase_requirements>

---

## Project Constraints (from GEMINI.md)

Extracted verbatim/actionable constraints from `GEMINI.md` [VERIFIED: GEMINI.md:11-17,86-97]:
- **Platform:** Apple Silicon (`arm64`) primary, macOS 27 target; maintain compatibility with macOS 15.0+ deployment floor (`[VERIFIED: GEMINI.md:13]`).
- **Input:** 100% controller-navigable core loop — no keyboard/mouse required after one-time desk-side setup (`[VERIFIED: GEMINI.md:14]`).
- **License / Ecosystem:** Open-source friendly dependencies only; MIT License at repo root (`[VERIFIED: GEMINI.md:15]`, `D-11`).
- **Development Environment:** Repository authored on Windows (`d:\code\gamebar-macosx`), hardware-tested on physical Apple Silicon Mac mini (`ssh macmini`), CI-friendly on GitHub Actions macOS runners (`[VERIFIED: GEMINI.md:16]`).
- **Language / Localization:** English-only UI in v1 using standard SwiftUI localizable strings (`Text("...")`, `LocalizedStringKey`) so translations (e.g., French) can be added cleanly post-v1 (`[VERIFIED: GEMINI.md:17]`).
- **Non-Sandboxed + Hardened Runtime:** `com.apple.security.app-sandbox = false` + Hardened Runtime (`--options runtime` / `ENABLE_HARDENED_RUNTIME = YES`). App Sandbox is explicitly forbidden (`[VERIFIED: GEMINI.md:92]`).
- **No `.xcodeproj` in Git:** Never commit `MacGameBar.xcodeproj/project.pbxproj`; commit `project.yml` + `Package.swift` and `.gitignore` generated `.xcodeproj` (`[VERIFIED: GEMINI.md:95]`).
- **No Deprecated macOS APIs:** Never use `SMLoginItemSetEnabled` or `NSApplication.ActivationOptions.activateIgnoringOtherApps` (`[VERIFIED: GEMINI.md:94]`).
- **Logging:** Use `os.Logger` (OSLog) — never `print()` or third-party loggers (`[VERIFIED: GEMINI.md:48]`).
- **Test Framework:** Use **Swift Testing** (`import Testing`, `@Test`, `#expect`) for pure-Swift unit tests (`[VERIFIED: GEMINI.md:47]`).

---

## Summary

Phase 1 delivers the walking-skeleton foundation of MacGameBar: a silent native macOS menu-bar agent (`LSUIElement = true`, bundle ID `com.macgamebar.MacGameBar`) built in **Swift 6.0/6.1**, backed by a pure-Swift deterministic trigger engine (`MacGameBarCore`), a thin OS integration layer (`MacGameBarMacOS`) combining `GCController` and passive `IOHIDManager`, a diagnostic-ready SwiftUI `MenuBarExtra(.window)` shell (`MacGameBarUI`), local persistent-cert CLT build scripts, and GitHub Actions Apple Silicon CI.

**Empirical live-hardware probes against `ssh macmini` uncovered four critical facts that directly shape the Phase 1 plan:**
1. **Live Mac mini toolchain (`[VERIFIED: ssh macmini probe]`):** The target Mac mini runs **macOS 27.2.1 (`26B131`)** on `arm64` with **Apple Swift 6.1.2** Command Line Tools (`MacOSX15.5.sdk`, build `24F74`) and **no `Xcode.app` installed**. Crucially, we empirically compiled and ran BOTH `swift test` (with **Swift Testing 124.4**, `import Testing`) AND `swift build` (linking `SwiftUI`, `AppKit`, `GameController`, `IOKit.hid`, `ServiceManagement`) directly on the CLT-only Mac mini with zero errors. Because the CLT SDK is **Swift 6.1.2 + `MacOSX15.5.sdk`**, Phase 1 **must strictly target `swift-tools-version: 6.0` and macOS 15.0+ APIs** — do NOT use Swift 6.2-only concurrency syntax (`@concurrent`, `.defaultIsolation(MainActor.self)`) or macOS 26-only SDK symbols (`NSGlassEffectView` / `.glassEffect()`) unguarded!
2. **macOS 27.2.1 `com.apple.GameController` defaults (`[VERIFIED: ssh macmini probe]`):** Reading `defaults read com.apple.GameController` on the live Mac mini confirms an **Xbox Wireless Controller** is already paired AND macOS currently has `bluetoothPrefsMenuLongPressAction = 1` and `homeButtonLongPressAction = "com.apple.apps.launcher"` active! This proves empirically that macOS 27.2.1 actively claims Guide/Home by default — validating our dual-layer `IOHIDManager` (`0x0C`/`0x0223`) + `View + Menu` 250ms fallback chord architecture from day one.
3. **macOS `/usr/bin/openssl` is `LibreSSL 3.3.6` (`[VERIFIED: ssh macmini probe]`):** OpenSSL 3.x flags (`-addext`, `pkcs12 -legacy`) fail on stock macOS. We empirically verified the exact `LibreSSL 3.3.6` config-file recipe (`-config cert.cnf` with `basicConstraints=critical,CA:FALSE`, `keyUsage=critical,digitalSignature`, `extendedKeyUsage=critical,codeSigning`) to generate a valid `MacGameBarDev` PKCS#12 code-signing identity on macOS 27.2.1.
4. **Exact `MacOSX15.5.sdk` C/Swift signatures (`[VERIFIED: MacOSX15.5.sdk header]`):** `IOHIDCheckAccess`/`IOHIDRequestAccess` live in `IOKit/hidsystem/IOHIDLib.h` (`import IOKit.hidsystem`), `IOHIDManagerCreate` returns a **non-optional** `IOHIDManager`, `IOHIDManagerOpen` takes `IOOptionBits(kIOHIDOptionsTypeNone)`, and `IOHIDManagerSetDispatchQueue` takes a **non-optional** `DispatchQueue` paired with `IOHIDManagerActivate` / `IOHIDManagerCancel` / `IOHIDManagerSetCancelHandler` (never mixing with RunLoop teardown).

**Primary recommendation:** Structure the workspace with a **dedicated multi-target SwiftPM package at `Packages/MacGameBar/`** (containing `MacGameBarCore`, `MacGameBarMacOS`, `MacGameBarUI`, `MacGameBarApp`, and `MacGameBarCoreTests`), shared bundle metadata in `App/` (`Info.plist`, `MacGameBar.entitlements`, plus a 10-line XcodeGen `@main` shim), root `project.yml` pointing `packages.MacGameBar.path: Packages/MacGameBar` (avoiding XcodeGen's `path: .` GUID collision), and `./scripts/dev-run.sh` assembling and signing `dist/MacGameBar.app` directly from `swift build` so the maintainer gets 1-command local builds on the CLT-only Mac mini while GitHub Actions validates both `swift test` and `xcodegen` + `xcodebuild`.

---

## Architectural Responsibility Map

| Capability | Primary Tier | Secondary Tier | Rationale |
|------------|-------------|----------------|-----------|
| Trigger detection, 50ms dual-source dedup, `<500ms`/`>=500ms` Guide press classification, 250ms fallback chord hold, active-controller routing, diagnostic log ring buffer | **`MacGameBarCore`** (Pure Swift domain library, Foundation-only) | — | 100% deterministic with injected clock (`ContinuousClock` / `TimeInterval` timestamp); zero AppKit/IOKit imports so every edge case runs in headless `swift test` in milliseconds. |
| `GCController` background monitoring, passive `IOHIDManager` (`0x0C`/`0x0223`), TCC `IOHIDCheckAccess` / System Settings deep-links, `SMAppService.mainApp` login item, `NSWorkspace.didWakeNotification` reconnect, diagnostic sound (`NSSound`) | **`MacGameBarMacOS`** (macOS OS adapter library) | `MacGameBarCore` (protocol contracts & value snapshots) | Isolates fragile C/ObjC IOKit, GameController, ServiceManagement, and AppKit APIs behind `Sendable` event streams and protocols; easy to mock or adapt for future macOS SDK changes. |
| Adaptive `MenuBarExtra(.window)` icon & popover, live controller cards, TCC/Login Item controls, rolling Last Trigger log, Settings window/pane, optional test banner | **`MacGameBarUI`** (`@MainActor` SwiftUI presentation library) | `MacGameBarMacOS` (via `@MainActor @Observable AgentCoordinator`) | Pure reactive SwiftUI views bound to `AgentCoordinator`; zero direct IOKit/GCController calls inside SwiftUI views. |
| App bootstrap (`@main`, `LSUIElement = true`, `applicationDidFinishLaunching` eager engine start) | **`MacGameBarApp` / `App/`** (thin executable shell) | `MacGameBarUI` (`MacGameBarRootScene`, `MacGameBarAppDelegate`) | Keeps both SwiftPM CLT (`Packages/MacGameBar/Sources/MacGameBarApp`) and XcodeGen (`App/`) shells to ~10 lines with zero logic duplication. |
| Bundle assembly, persistent local signing (`MacGameBarDev`), remote Mac mini sync, Apple Silicon CI | **`scripts/` + `project.yml` + `.github/workflows/ci.yml`** | — | Bridges Windows authoring (`d:\code\gamebar-macosx`), CLT-only Mac mini testing (`ssh macmini`), and full Xcode CI runners (`macos-26`). |

---

## Standard Stack

### Core
| Library / Framework | Version | Purpose | Why Standard |
|---------------------|---------|---------|--------------|
| **Swift** | `6.0` tools floor (`6.1.2` verified on Mac mini CLT, `6.1+`/`6.2+` on CI) `[VERIFIED: ssh macmini probe]` | Core language with strict data-race safety | Zero runtime overhead for always-on agent; strict `Sendable`/`@MainActor` isolation across C HID callbacks and SwiftUI. |
| **AppKit** (`NSApplication`, `NSWorkspace`, `NSSound`) | macOS 15.0+ (`MacOSX15.5.sdk`) `[VERIFIED: ssh macmini probe]` | `.accessory` lifecycle, `didWakeNotification`, System Settings URL opening, subtle diagnostic chime | Required for background `LSUIElement` agent lifecycle and sleep/wake observation. |
| **SwiftUI** (`MenuBarExtra`, `@Observable`, `Settings`) | macOS 15.0+ (`MacOSX15.5.sdk`) `[VERIFIED: ssh macmini probe]` | `.window` menu-bar popover, adaptive SF Symbol icon, settings view | Native macOS menu-bar UX with built-in localization support (`LocalizedStringKey`). |
| **GameController** (`GCController`, `GCExtendedGamepad`, `GCDeviceBattery`) | macOS 15.0+ (`MacOSX15.5.sdk`) `[VERIFIED: MacOSX15.5.sdk header]` | Cross-transport (BT/USB) normalized Xbox buttons, battery telemetry, `shouldMonitorBackgroundEvents = true`, `handlerQueue`, `buttonHome` | First-party Apple API requiring zero TCC permissions; enables `View + Menu` fallback chord even before Input Monitoring is granted. |
| **IOKit** (`IOKit.hid` + `IOKit.hidsystem`) | macOS 15.0+ (`MacOSX15.5.sdk`) `[VERIFIED: MacOSX15.5.sdk header]` | Passive `IOHIDManager` (`kIOHIDOptionsTypeNone`) capturing BLE 5.x Consumer Page `0x0C` / `0x0223` (`AC Home`), plus `IOHIDCheckAccess`/`IOHIDRequestAccess` | Catches raw Guide presses globally in background `LSUIElement` mode when macOS suppresses `GCController.buttonHome`. |
| **ServiceManagement** (`SMAppService.mainApp`) | macOS 13.0+ (`MacOSX15.5.sdk`) `[VERIFIED: MacOSX15.5.sdk header]` | Opt-in Launch at Login + `.requiresApproval` handling (`openSystemSettingsLoginItems()`) | Apple's modern replacement for deprecated `SMLoginItemSetEnabled`. |
| **OSLog** (`os.Logger`) | macOS 15.0+ (`MacOSX15.5.sdk`) `[CITED: developer.apple.com]` | Structured zero-overhead subsystem diagnostics (`com.macgamebar.MacGameBar`) | Native unified logging; zero third-party dependency. |
| **Swift Testing** (`import Testing`) | `124.4` bundled in Swift 6.1.2 CLT `[VERIFIED: ssh macmini probe]` | Pure-Swift unit tests (`@Test`, `#expect`, parameterized `@Test(arguments:)`) | Empirically verified working via plain `swift test` on CLT-only Mac mini (no `Xcode.app` required). |

### Supporting (Build, Signing & CI Tooling)
| Tool | Version | Purpose | When to Use |
|------|---------|---------|-------------|
| **SwiftPM** (`swift build` / `swift test`) | Bundled with Swift 6.1.2 CLT `[VERIFIED: ssh macmini probe]` | Headless unit testing + direct local `.app` binary build without Xcode | Every local Windows→Mac mini test loop and CI job. |
| **XcodeGen** (`project.yml`) | `2.49.x` (`brew install xcodegen`) `[CITED: github.com/yonaskolb/XcodeGen]` | Deterministic `MacGameBar.xcodeproj` generation from Windows-editable YAML | CI (`macos-26`) and any Mac developer with Xcode.app installed (and Phase 6 Sparkle embedding). |
| **LibreSSL (`openssl`) + `security` + `codesign`** | `LibreSSL 3.3.6` + macOS system tools `[VERIFIED: ssh macmini probe]` | Persistent local Keychain self-signed `MacGameBarDev` certificate + Hardened Runtime signing | One-time Mac mini setup (`setup-dev-cert.sh`) + every local `dev-run.sh` build so TCC Input Monitoring persists across rebuilds. |

### Alternatives Considered
| Instead of | Could Use | Tradeoff |
|------------|-----------|----------|
| `Packages/MacGameBar/` local package + root `project.yml` | Root `Package.swift` with `packages: path: .` in `project.yml` | Putting `Package.swift` in the same folder as generated `MacGameBar.xcodeproj` triggers known XcodeGen/Xcode local-package GUID collisions and "Missing package product" errors `[CITED: github.com/yonaskolb/XcodeGen issues]`. Dedicated `Packages/MacGameBar/` eliminates this completely while keeping `swift test --package-path Packages/MacGameBar` trivial. |
| Direct `SMAppService.mainApp` | `LaunchAtLogin-Modern` Swift package | Unnecessary external dependency — deployment floor is macOS 15.0 (well above macOS 13.0 where `SMAppService.mainApp` shipped). |
| Custom `NSStatusItem` + `NSPopover` | SwiftUI `MenuBarExtra(.window)` | `D-01` locks SwiftUI `MenuBarExtra(.window)`. Works natively on macOS 15+ without manual popover positioning boilerplate. |

**Installation:**
Phase 1 adds **zero third-party runtime dependencies** (`Package.swift` has `dependencies: []`). Sparkle (`2.10.1`) is deferred to Phase 6 (`ONBD-02`).

---

## Package Legitimacy Audit

> **Phase 1 External Packages:** **None.** Phase 1 relies exclusively on first-party Apple macOS SDK frameworks (`Foundation`, `AppKit`, `SwiftUI`, `GameController`, `IOKit`, `ServiceManagement`, `OSLog`, `Testing`) bundled in Swift 6.1.2 CLT / Xcode. No external SwiftPM, npm, PyPI, or crates packages are installed in Phase 1.

| Package | Registry | Age | Downloads | Source Repo | Verdict | Disposition |
|---------|----------|-----|-----------|-------------|---------|-------------|
| *(none — zero external packages in Phase 1)* | — | — | — | — | — | N/A |

**Packages removed due to [SLOP] verdict:** none  
**Packages flagged as suspicious [SUS]:** none

---

## Architecture Patterns

### System Architecture Diagram

```
Physical Xbox Controller(s) (BLE 5.x / Classic BT / USB-C)
   │
   ├──────────────────────────────────────────┐
   ▼                                          ▼
[GCControllerSource]                   [IOHIDPassiveSource]
• shouldMonitorBackgroundEvents = true • kIOHIDOptionsTypeNone (NEVER seize!)
• dedicated serial handlerQueue        • IOHIDManagerSetDispatchQueue + Activate
• buttonHome.preferredSystemGesture    • Matches Consumer 0x0C/0x0223 (AC Home)
  State = .disabled                      & Gamepad 0x01/0x05 (Xbox/gamepad filter)
• GCControllerDidConnect/Disconnect    • NSWorkspace.didWakeNotification re-arm
• batteryLevel, batteryState, buttons  • Checks IOHIDCheckAccess(.listenEvent)
   │                                          │
   │  Sendable ControllerSignal               │  Sendable ControllerSignal
   │  (AsyncStream.Continuation)              │  (AsyncStream.Continuation)
   └────────────────────┬─────────────────────┘
                        ▼
              [DualGamepadAdapter]  (MacGameBarMacOS)
              • Correlates transport (BT / BLE / USB) & connected snapshots
              • Routes normalized RawControllerInput into MacGameBarCore
                        │
                        ▼
               [TriggerEngine]  (MacGameBarCore — Pure Swift, Clock-Injected)
               • 50ms dual-source Guide deduplication window
               • Guide press/release tracker:
                   - release < 500ms  ──► TriggerKind.guideShortPress
                   - held >= 500ms    ──► TriggerKind.guideLongPress (fires once at 500ms)
               • Curated fallback chord hold detector (250ms simultaneous hold):
                   - View+Menu / LB+RB+View / LB+RB+Menu / Menu+L3 / Disabled
                   - fires TriggerKind.fallbackChord(preset) once per hold
               • Multi-controller active ID switching (no Player 1 lock)
               • Reset/clear held state on controller disconnect or system wake
                        │
                        ▼  TriggerEvent (Sendable value type)
             [AgentCoordinator]  (@MainActor @Observable — MacGameBarMacOS/UI bridge)
             • Started eagerly in MacGameBarAppDelegate.applicationDidFinishLaunching
             • Owns connectedControllers, activeControllerID, permissionsStatus,
               loginItemStatus, fallbackChordPreset, diagnosticSoundEnabled,
               diagnosticBannerEnabled, triggerLog (bounded ring buffer, e.g. 50)
             • Drives menu-bar icon pulse state (~400ms accent flash)
             • Plays optional NSSound + optional non-intrusive Phase 1 test banner
                        │
                        ▼
            [MacGameBarRootScene]  (MacGameBarUI — SwiftUI)
            • MenuBarExtra(.window) with adaptive SF Symbol:
                - gamecontroller (no controller)
                - gamecontroller.fill (connected)
                - gamecontroller.fill + accent/symbolEffect pulse (on trigger)
            • Popover: Controller cards, Input Monitoring status + deep-link,
              Launch at Login toggle (+ .requiresApproval link), Last Trigger log,
              Diagnostic Sound/Banner toggles, Settings access, Quit
```

### Recommended Project Structure

```
MacGameBar/
├── LICENSE                                  # MIT License (D-11)
├── .gitignore                               # Ignores .build/, MacGameBar.xcodeproj/, dist/, build/, *.app, .swiftpm/
├── project.yml                              # XcodeGen spec (macOS 15.0 floor, bundle ID com.macgamebar.MacGameBar, links Packages/MacGameBar)
├── App/                                     # Shared bundle metadata + XcodeGen app entry
│   ├── Info.plist                           # LSUIElement = true, CFBundleIdentifier = com.macgamebar.MacGameBar, version 0.1.0
│   ├── MacGameBar.entitlements              # com.apple.security.app-sandbox = false
│   └── MacGameBarApp.swift                  # ~10-line @main shim for XcodeGen target (imports MacGameBarUI)
├── Packages/
│   └── MacGameBar/
│       ├── Package.swift                    # swift-tools-version: 6.0; platforms: [.macOS(.v15)]
│       ├── Sources/
│       │   ├── MacGameBarCore/              # PURE SWIFT — Foundation ONLY (zero AppKit/IOKit/GameController/SwiftUI)
│       │   │   ├── Models/
│       │   │   │   ├── ControllerID.swift           # Stable Sendable/Hashable controller identifier
│       │   │   │   ├── ControllerSnapshot.swift     # Name, transport (BT/BLE/USB/unknown), battery level & charging state
│       │   │   │   ├── FallbackChordPreset.swift    # Curated enum: viewMenu, lbRbView, lbRbMenu, menuL3, disabled
│       │   │   │   ├── TriggerEvent.swift           # TriggerKind (.guideShortPress, .guideLongPress, .fallbackChord), InputSource (.gcController, .ioHID), timestamp, holdDurationMs
│       │   │   │   ├── RawInputSignal.swift         # Pure-Swift input events fed by OS adapters into core
│       │   │   │   └── AgentDiagnostics.swift       # Bounded TriggerLogBuffer (e.g. max 50 entries) + AgentSettings model
│       │   │   ├── Engine/
│       │   │   │   ├── MonotonicClock.swift         # Protocol for deterministic testing (SystemMonotonicClock + FakeClock in tests)
│       │   │   │   ├── GuideDeduplicator.swift      # 50ms dual-source (GCController vs IOHID) press/release coalescer
│       │   │   │   └── TriggerEngine.swift          # Pure-Swift state machine: Guide short/long + 250ms chord + multi-controller active tracking + disconnect/wake reset
│       │   │   └── Protocols/
│       │   │       ├── ControllerInputServing.swift # Protocol for DualGamepadAdapter (mockable)
│       │   │       ├── PermissionsChecking.swift    # InputMonitoringStatus (.granted, .denied, .unknown) + protocol
│       │   │       └── LoginItemManaging.swift      # LoginItemStatus (.notRegistered, .enabled, .requiresApproval, .notFound) + protocol
│       │   ├── MacGameBarMacOS/             # macOS OS ADAPTERS (AppKit, GameController, IOKit.hid, IOKit.hidsystem, ServiceManagement, OSLog)
│       │   │   ├── Input/
│       │   │   │   ├── GCControllerSource.swift     # GCController background monitor + serial handlerQueue + buttonHome + chord buttons + battery
│       │   │   │   ├── IOHIDPassiveSource.swift     # Passive IOHIDManager (kIOHIDOptionsTypeNone, DispatchQueue, Consumer 0x0C/0x0223, cancel-handler safe teardown)
│       │   │   │   └── DualGamepadAdapter.swift     # Owns both sources, NSWorkspace.didWakeNotification re-arm, transport correlation, AsyncStream output
│       │   │   ├── Lifecycle/
│       │   │   │   ├── LoginItemService.swift       # SMAppService.mainApp wrapper + /Applications install-path check
│       │   │   │   ├── PermissionsService.swift     # IOHIDCheckAccess/RequestAccess + System Settings deep-links (Input Monitoring, Game Controllers)
│       │   │   │   └── DiagnosticFeedbackService.swift # Optional subtle NSSound + lightweight non-activating Phase 1 test banner panel
│       │   │   └── Coordinator/
│       │   │       └── AgentCoordinator.swift       # @MainActor @Observable wiring DualGamepadAdapter -> TriggerEngine -> UI state + UserDefaults persistence
│       │   ├── MacGameBarUI/                # SWIFTUI PRESENTATION (English v1 with standard LocalizedStringKey)
│       │   │   ├── MacGameBarAppDelegate.swift      # NSApplicationDelegate: enforces .accessory policy + starts AgentCoordinator in applicationDidFinishLaunching
│       │   │   ├── MacGameBarRootScene.swift        # Public SwiftUI Scene: MenuBarExtra(.window) + Settings scene
│       │   │   ├── MenuBarPopoverView.swift         # Live controllers, TCC status, Login toggle, Last Trigger log, quick toggles, Settings, Quit
│       │   │   ├── SettingsView.swift               # Fallback chord preset picker, diagnostic feedback toggles, controller conflict shortcuts
│       │   │   └── Components/
│       │   │       ├── ControllerStatusRow.swift    # Name, BT/USB badge, battery icon/percentage, Active badge
│       │   │       └── TriggerLogListView.swift     # Rolling trigger event log (source, kind, timestamp, hold ms)
│       │   └── MacGameBarApp/               # ~10-line @main shim for SwiftPM CLT builds (`swift build --product MacGameBar`)
│       │       └── MacGameBarApp.swift
│       └── Tests/
│           └── MacGameBarCoreTests/         # Swift Testing (`import Testing`) pure-Swift unit tests
│               ├── TriggerEngineTests.swift         # Guide short (<500ms) vs long (>=500ms), boundary tests (499ms/500ms)
│               ├── DualSourceDeduplicationTests.swift # 50ms GCController + IOHID dedup (same & cross controller, exact boundary)
│               ├── FallbackChordTests.swift         # All 5 curated presets, 250ms hold threshold, accidental quick tap rejection, release reset
│               ├── MultiControllerTrackerTests.swift # Multi-controller trigger routing, active controller handoff, disconnect cleanup
│               ├── ReconnectResilienceTests.swift   # Sleep/wake state flush, stuck-button release prevention, re-attach without stale state
│               └── DiagnosticLogTests.swift         # Ring buffer cap, ordering, metadata retention, settings persistence defaults
├── scripts/
│   ├── setup-dev-cert.sh                    # One-time LibreSSL 3.3.6 self-signed `MacGameBarDev` code-signing identity generator + Keychain import + trust guide
│   ├── dev-run.sh                           # Builds with SwiftPM CLT (`swift build`), assembles `dist/MacGameBar.app`, signs with `MacGameBarDev` (or `-` fallback), launches
│   └── tcc-reset.sh                         # Dev helper: `tccutil reset ListenEvent com.macgamebar.MacGameBar`
└── .github/
    └── workflows/
        └── ci.yml                           # Apple Silicon CI (`macos-26`): `swift test`, SwiftPM `.app` build check, `xcodegen generate` + `xcodebuild`, upload `.app.zip`
```

### Pattern 1: Swift 6.1 Safe `IOHIDPassiveSource` with Retained Box & Cancel Handler

**What:** Modern macOS `IOHIDManager` uses GCD (`IOHIDManagerSetDispatchQueue` + `IOHIDManagerActivate` + `IOHIDManagerCancel`), NOT `CFRunLoop`. Under Swift 6.1 strict concurrency, C callbacks have no actor isolation and execute synchronously on `hidQueue` — calling `MainActor.assumeIsolated` on a background queue will **crash at runtime**.

**When to use:** Always for `IOHIDPassiveSource` (`MacGameBarMacOS/Input/IOHIDPassiveSource.swift`).

**Exact verified pattern (`[VERIFIED: MacOSX15.5.sdk header]` + `[CITED: developer.apple.com]`):**
```swift
import Foundation
import IOKit.hid
import IOKit.hidsystem
import OSLog
import MacGameBarCore

/// Immutable Sendable bridge box passed as C callback context.
/// Retained via `Unmanaged.passRetained` and released inside `IOHIDManagerSetCancelHandler`
/// so asynchronous cancellation can NEVER dereference a freed pointer.
private final class HIDCallbackBox: Sendable {
    let onSignal: @Sendable (RawInputSignal) -> Void
    let onDeviceInventoryChange: @Sendable () -> Void

    init(
        onSignal: @escaping @Sendable (RawInputSignal) -> Void,
        onDeviceInventoryChange: @escaping @Sendable () -> Void
    ) {
        self.onSignal = onSignal
        self.onDeviceInventoryChange = onDeviceInventoryChange
    }
}

public final class IOHIDPassiveSource: @unchecked Sendable {
    private let logger = Logger(subsystem: "com.macgamebar.MacGameBar", category: "IOHIDPassiveSource")
    private let queue = DispatchQueue(label: "com.macgamebar.hid.passive", qos: .userInteractive)
    private var manager: IOHIDManager?

    public init() {}

    public func start(
        onSignal: @escaping @Sendable (RawInputSignal) -> Void,
        onDeviceInventoryChange: @escaping @Sendable () -> Void
    ) {
        queue.async { [self] in
            stopOnQueue()

            // Verify Input Monitoring TCC status without forcing an unexpected modal on background start
            let access = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent)
            guard access == kIOHIDAccessTypeGranted else {
                logger.notice("Input Monitoring not granted (status=\(access.rawValue)); passive IOHIDManager idle")
                return
            }

            let hidManager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))

            // Match BOTH Generic Desktop Gamepads/Multi-Axis AND Consumer Control devices
            // (Xbox BLE 5.x exposes Guide on Consumer Page 0x0C / Usage 0x0223 AC Home!)
            let matching: [[String: Any]] = [
                [
                    kIOHIDDeviceUsagePageKey as String: kHIDPage_GenericDesktop,
                    kIOHIDDeviceUsageKey as String: kHIDUsage_GD_GamePad
                ],
                [
                    kIOHIDDeviceUsagePageKey as String: kHIDPage_GenericDesktop,
                    kIOHIDDeviceUsageKey as String: kHIDUsage_GD_MultiAxisController
                ],
                [
                    kIOHIDDeviceUsagePageKey as String: kHIDPage_Consumer,
                    kIOHIDVendorIDKey as String: 0x045E // Microsoft Xbox Vendor ID
                ],
                [
                    kIOHIDDeviceUsagePageKey as String: kHIDPage_Consumer,
                    kIOHIDDeviceUsageKey as String: kHIDUsage_Csmr_ACHome
                ]
            ]
            IOHIDManagerSetDeviceMatchingMultiple(hidManager, matching as CFArray)

            let box = HIDCallbackBox(onSignal: onSignal, onDeviceInventoryChange: onDeviceInventoryChange)
            let context = Unmanaged.passRetained(box).toOpaque()

            // Register ALL callbacks BEFORE IOHIDManagerActivate
            IOHIDManagerRegisterInputValueCallback(hidManager, hidInputValueCallback, context)
            IOHIDManagerRegisterDeviceMatchingCallback(hidManager, hidDeviceChangeCallback, context)
            IOHIDManagerRegisterDeviceRemovalCallback(hidManager, hidDeviceChangeCallback, context)

            IOHIDManagerSetDispatchQueue(hidManager, queue)
            IOHIDManagerSetCancelHandler(hidManager) {
                // Drain complete — safe to close and release retained context box
                IOHIDManagerClose(hidManager, IOOptionBits(kIOHIDOptionsTypeNone))
                Unmanaged<HIDCallbackBox>.fromOpaque(context).release()
            }

            let openStatus = IOHIDManagerOpen(hidManager, IOOptionBits(kIOHIDOptionsTypeNone))
            guard openStatus == kIOReturnSuccess else {
                logger.error("IOHIDManagerOpen failed: 0x\(String(openStatus, radix: 16), privacy: .public)")
                Unmanaged<HIDCallbackBox>.fromOpaque(context).release()
                return
            }

            IOHIDManagerActivate(hidManager)
            self.manager = hidManager
            logger.info("Passive IOHIDManager activated")
        }
    }

    public func stop() {
        queue.async { [self] in
            stopOnQueue()
        }
    }

    private func stopOnQueue() {
        if let active = manager {
            manager = nil
            IOHIDManagerCancel(active)
        }
    }
}

private func hidInputValueCallback(
    context: UnsafeMutableRawPointer?,
    result: IOReturn,
    sender: UnsafeMutableRawPointer?,
    value: IOHIDValue
) {
    guard result == kIOReturnSuccess, let context else { return }
    let element = IOHIDValueGetElement(value)
    let usagePage = Int(IOHIDElementGetUsagePage(element))
    let usage = Int(IOHIDElementGetUsage(element))

    // Focus strictly on Consumer Page 0x0C / Usage 0x0223 (AC Home) for Xbox Guide
    guard usagePage == kHIDPage_Consumer, usage == kHIDUsage_Csmr_ACHome else { return }

    let device = IOHIDElementGetDevice(element)
    let vendorID = (IOHIDDeviceGetProperty(device, kIOHIDVendorIDKey as CFString) as? NSNumber)?.intValue ?? 0
    let productName = (IOHIDDeviceGetProperty(device, kIOHIDProductKey as CFString) as? String) ?? ""
    let primaryUsagePage = (IOHIDDeviceGetProperty(device, kIOHIDPrimaryUsagePageKey as CFString) as? NSNumber)?.intValue ?? 0
    let primaryUsage = (IOHIDDeviceGetProperty(device, kIOHIDPrimaryUsageKey as CFString) as? NSNumber)?.intValue ?? 0

    // Prevent false triggers from Apple/media keyboards sending AC Home (0x0223):
    // Accept Microsoft Xbox VID (0x045E), gamepad primary usages, or controller product names.
    let isXboxOrGamepad =
        vendorID == 0x045E ||
        (primaryUsagePage == kHIDPage_GenericDesktop &&
         (primaryUsage == kHIDUsage_GD_GamePad || primaryUsage == kHIDUsage_GD_MultiAxisController)) ||
        productName.localizedCaseInsensitiveContains("Xbox") ||
        productName.localizedCaseInsensitiveContains("Controller")
    guard isXboxOrGamepad else { return }

    let pressed = IOHIDValueGetIntegerValue(value) != 0
    let locationID = (IOHIDDeviceGetProperty(device, kIOHIDLocationIDKey as CFString) as? NSNumber)?.uint32Value ?? 0
    let transportStr = (IOHIDDeviceGetProperty(device, kIOHIDTransportKey as CFString) as? String) ?? ""
    let box = Unmanaged<HIDCallbackBox>.fromOpaque(context).takeUnretainedValue()
    box.onSignal(
        .guideButtonChanged(
            controllerID: ControllerID(hidVendorID: vendorID, locationID: locationID, fallbackName: productName),
            isPressed: pressed,
            source: .ioHID,
            transportHint: ControllerTransport(hidTransportString: transportStr)
        )
    )
}
```

### Pattern 2: Deterministic Pure-Swift `TriggerEngine` (Clock-Injected, Zero Timers Inside Core)

**What:** All trigger timing logic — 50ms `GCController`/`IOHIDManager` Guide deduplication, `<500ms` release (`guideShortPress`) vs `>=500ms` hold (`guideLongPress`), 250ms simultaneous fallback chord hold (`D-04`, `D-05`), and multi-controller active tracking (`D-07`) — lives inside `MacGameBarCore` with **zero `DispatchQueue` timers or `Task.sleep` inside the reducer**.

**How hold durations fire cleanly AND remain 100% deterministic in unit tests:**
- `TriggerEngine` is a pure Swift `struct` (or stateful value type owned by `@MainActor AgentCoordinator`) with two pure methods:
  1. `mutating func handle(_ signal: RawInputSignal, at now: TimeInterval) -> [TriggerEngineOutput]`
  2. `mutating func tick(at now: TimeInterval) -> [TriggerEngineOutput]`
- Whenever a Guide press starts or a chord combination becomes fully depressed, `TriggerEngine` returns a `.scheduleTimer(deadline: now + threshold)` side-effect alongside any immediate `.trigger(TriggerEvent)` outputs!
- In production (`AgentCoordinator`), receiving `.scheduleTimer(deadline:)` schedules a lightweight cancellable `Task` sleeping until `deadline` and then invokes `engine.tick(at: clock.now)`. **When no button is held (99.99% of runtime), ZERO timers run — 0% idle CPU!**
- In unit tests (`MacGameBarCoreTests`), tests simply advance a deterministic timestamp (`t = 0.0`, `t = 0.249`, `t = 0.250`, `t = 0.499`, `t = 0.500`) and call `engine.handle(...)` / `engine.tick(at:)` — testing millisecond boundaries with **0ms real wall-clock sleep** and **zero flakiness**!

**Critical edge cases `TriggerEngine` MUST enforce:**
1. **50ms dual-source dedup (`GCController` + `IOHIDManager`):**
   - If `IOHIDManager` delivers `guideDown` at `t = 1.000` and `GCController` delivers `guideDown` at `t = 1.015` (within `0.050s`), coalesce them into ONE logical press (recording primary source from the first arrival, tracking both sources so a subsequent release from either source within 50ms of the other doesn't double-release).
   - If `IOHIDManager` delivers `guideDown` + `guideUp` and `GCController` never sees Guide (because macOS/Steam swallowed `buttonHome`), `guideShortPress` / `guideLongPress` still fires cleanly from `IOHIDManager` alone!
   - Conversely, if Input Monitoring is denied (`IOHIDManager` idle), `GCController` `buttonHome` still drives Guide press/release when not intercepted by OS.
2. **Guide short vs. long press (`D-06`):**
   - On logical Guide press down at `t0`: record `pressStart = t0`, `longPressFired = false`, request timer at `t0 + 0.500`.
   - At `tick(at: t)` where `t - pressStart >= 0.500` and `!longPressFired` and Guide is still held: set `longPressFired = true`, emit `TriggerEvent(kind: .guideLongPress, holdDurationMs: Int((t - pressStart) * 1000), ...)`.
   - On logical Guide release at `t1`: if `!longPressFired` and `t1 - pressStart < 0.500`, emit `TriggerEvent(kind: .guideShortPress, holdDurationMs: Int((t1 - pressStart) * 1000), ...)`. If `longPressFired` was already true, release emits **nothing** (never double-triggers!).
   - Guard against Xbox hardware 6-second power-off hold: `longPressFired` fires ONCE at 500ms and does not repeat while held.
3. **Curated fallback chord presets (`D-04`, `D-05`):**
   - `FallbackChordPreset`:
     - `.viewMenu` (default): `[.view, .menu]`
     - `.lbRbView`: `[.leftShoulder, .rightShoulder, .view]`
     - `.lbRbMenu`: `[.leftShoulder, .rightShoulder, .menu]`
     - `.menuL3`: `[.menu, .leftThumbstickButton]`
     - `.disabled`: `[]` (never fires)
   - Track pressed button set **per controller ID** (so Controller 1 holding `View` + Controller 2 holding `Menu` does NOT accidentally form a chord!).
   - When all required buttons for the active preset are simultaneously pressed on controller `C` at `t0`, arm `chordHoldStart = t0` and request timer at `t0 + 0.250`.
   - If any button in the chord releases before `t0 + 0.250`, cancel the pending chord (prevents accidental triggers on fast View/Menu taps!).
   - At `tick(at: t)` where `t - chordHoldStart >= 0.250` and `!chordFiredForCurrentHold`: set `chordFiredForCurrentHold = true` and emit `TriggerEvent(kind: .fallbackChord(preset), ...)`. Require at least one chord button to be released before it can re-arm.
4. **Multi-controller routing & disconnect/wake safety (`D-07`, `AGENT-03`):**
   - Any connected controller triggering Guide or fallback chord updates `activeControllerID = controllerID`.
   - On `.controllerDisconnected(id)` or `.systemDidWake`: clear all held button states and pending Guide/chord timers for that controller (or all controllers on wake) so a controller sleeping mid-press never produces a phantom `guideLongPress` or stuck chord!

### Pattern 3: Eager Background Engine Startup in `LSUIElement` `MenuBarExtra` App

**What:** SwiftUI's `MenuBarExtra(.window)` initializes its content view **lazily on first click**. If controller monitoring starts in `.task` or `.onAppear` on the popover view, MacGameBar will NEVER detect a Guide button press at boot/login!

**When to use:** Always for macOS menu-bar agents (`AGENT-01`, `AGENT-02`).

**Implementation:**
- Wire `@NSApplicationDelegateAdaptor(MacGameBarAppDelegate.self)` in `MacGameBarApp`.
- In `MacGameBarAppDelegate.applicationDidFinishLaunching(_:)`:
  1. Call `NSApp.setActivationPolicy(.accessory)` (reinforces `LSUIElement = true` in `Info.plist`).
  2. Call `coordinator.start()` immediately so `GCController.shouldMonitorBackgroundEvents = true`, `GCControllerSource`, `IOHIDPassiveSource`, and `NSWorkspace.didWakeNotification` are live within milliseconds of launch — zero menu clicks required.
- In `MacGameBarAppDelegate.applicationWillTerminate(_:)`:
  1. Call `coordinator.stop()` to cleanly cancel `IOHIDManager` and remove observers.

### Pattern 4: SwiftPM CLT `.app` Assembly + Persistent Self-Signed Dev Signing (`MacGameBarDev`)

**What:** The maintainer's Mac mini has Swift 6.1.2 CLT without `Xcode.app`. `scripts/dev-run.sh` builds via `swift build --package-path Packages/MacGameBar --product MacGameBar`, wraps the arm64 Mach-O binary into `dist/MacGameBar.app`, copies `App/Info.plist`, writes `Contents/PkgInfo` (`APPL????`), and signs with `App/MacGameBar.entitlements` + `--options runtime` using the local Keychain identity `MacGameBarDev` (falling back to ad-hoc `-` with a clear TCC CDHash warning if `setup-dev-cert.sh` hasn't been run yet).

**Why `setup-dev-cert.sh` uses a config file (not `-addext` / `-legacy`):**
Verified empirically on the live Mac mini: macOS ships **`LibreSSL 3.3.6`**, which rejects OpenSSL 3.x's `-legacy` and handles extensions reliably via an inline `openssl.cnf` with `[v3_codesign]` (`basicConstraints = critical,CA:FALSE`, `keyUsage = critical,digitalSignature`, `extendedKeyUsage = critical,codeSigning`). After `security import dev.p12 -k "$HOME/Library/Keychains/login.keychain-db" -P "$PASS" -T /usr/bin/codesign`, the script instructs the user to complete the 1-time 10-second Keychain Access trust step (*Keychain Access → login → My Certificates → MacGameBarDev → Trust → Code Signing: Always Trust*), after which `security find-identity -v -p codesigning` recognizes `MacGameBarDev` permanently across all future rebuilds so TCC Input Monitoring never resets!

### Anti-Patterns to Avoid
- **Never use `kIOHIDOptionsTypeSeizeDevice`:** Seizing conflicts with Apple's `gamecontrollerd` and wedges Bluetooth controllers on crash/disconnect. Always use `kIOHIDOptionsTypeNone`.
- **Never put `.unsafeFlags` in `Package.swift`:** Breaks downstream XcodeGen/Xcode package resolution. Assemble `Info.plist` into `MacGameBar.app/Contents/Info.plist` via `scripts/dev-run.sh` and XcodeGen's `info.path`.
- **Never use `packages: path: .` in `project.yml`:** Triggers XcodeGen GUID collisions with `MacGameBar.xcodeproj` in the same folder. Use `Packages/MacGameBar/`.
- **Never cache `SMAppService.mainApp.status` in `UserDefaults`:** Users can toggle Login Items externally in macOS System Settings; always read `SMAppService.mainApp.status` directly as the source of truth (`[CITED: developer.apple.com]`).
- **Never poll controllers on a background timer:** Zero timers when idle; use event-driven `GCController` element `valueChangedHandler` + `IOHIDManagerRegisterInputValueCallback` + on-demand hold timers only while a trigger button is physically depressed.
- **Never use Swift 6.2-only syntax or unguarded macOS 26 SDK APIs in Phase 1:** The Mac mini's CLT runs Swift 6.1.2 + `MacOSX15.5.sdk`. Keep `swift-tools-version: 6.0` and macOS 15.0+ APIs throughout Phase 1.

---

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| Launch at Login persistence | Custom `~/Library/LaunchAgents/*.plist` writer or legacy helper app target | `SMAppService.mainApp` (`ServiceManagement`) | Native macOS 13+ integration with System Settings → Login Items, automatic `.requiresApproval` status, and `SMAppService.openSystemSettingsLoginItems()`. |
| Cross-transport Xbox button/stick normalization & battery | Raw HID report byte-offset parser for every Xbox firmware revision (4.x vs 5.x vs USB vs Elite 2) | `GCController` (`GCExtendedGamepad`, `GCDeviceBattery`) | Apple's `gamecontrollerd` already normalizes Xbox One S / Series X\|S / Elite 2 over BT & USB without requiring Input Monitoring TCC; reserve `IOHIDManager` strictly for raw Guide `0x0C`/`0x0223` capture and transport metadata correlation. |
| Input Monitoring permission check | Parsing `TCC.db` SQLite directly (blocked by SIP!) | `IOHIDCheckAccess(kIOHIDRequestTypeListenEvent)` / `IOHIDRequestAccess` (`IOKit.hidsystem`) | Supported Apple API returning `.granted` / `.denied` / `.unknown`. |
| Logging framework | Custom file logger or `print()` | `os.Logger` (`OSLog`) | Zero-overhead structured logging with privacy controls and native `log stream --predicate 'subsystem == "com.macgamebar.MacGameBar"'` support over SSH! |
| Xcode project file maintenance | Hand-editing `.pbxproj` on Windows | XcodeGen `project.yml` + `Packages/MacGameBar/Package.swift` | Clean text diffs from Windows; zero merge conflicts. |

**Key insight:** In macOS background controller utilities, raw HID report parsing across Xbox firmware revisions is a notorious maintenance sink; delegating normalized buttons & battery to `GCController` while using passive `IOHIDManager` *narrowly* for Consumer Page `0x0C`/`0x0223` Guide capture + transport hints gives maximum reliability with minimal C interop surface.

---

## Common Pitfalls

### Pitfall 1: Lazy `MenuBarExtra` View Lifecycle Starving Background Controller Capture
**What goes wrong:** Controller engine is initialized inside `MenuBarPopoverView.task {}` or `.onAppear {}`. When MacGameBar auto-starts at macOS login, pressing the Xbox Guide button does nothing until the user grabs a mouse and clicks the menu-bar icon.
**Why it happens:** SwiftUI does not construct `MenuBarExtra` content views until the user opens the menu/popover for the first time.
**How to avoid:** Start `AgentCoordinator` inside `MacGameBarAppDelegate.applicationDidFinishLaunching(_:)`, wired via `@NSApplicationDelegateAdaptor`.
**Warning signs:** Guide button only starts working *after* opening the menu-bar popover once.

### Pitfall 2: Swift 6.1.2 / `MacOSX15.5.sdk` Compilation Breakage on Live Mac Mini CLT
**What goes wrong:** Code compiles on a `macos-26` GitHub Actions runner (Xcode 26 / Swift 6.2+) but fails to compile on the maintainer's Mac mini (`Apple Swift 6.1.2`, `MacOSX15.5.sdk`).
**Why it happens:** Using Swift 6.2-only features (`@concurrent`, `.defaultIsolation(MainActor.self)`, `InlineArray`, `Span`) or referencing macOS 26 SDK types (`NSGlassEffectView`, `.glassEffect()`) without `#if compiler(>=6.2)` / SDK checks.
**How to avoid:** Pin `swift-tools-version: 6.0` in `Packages/MacGameBar/Package.swift`, use explicit `@MainActor` + `Sendable`, and run remote `swift test` + `swift build` on `ssh macmini` as a mandatory verification gate for every Phase 1 plan!
**Warning signs:** `error: unknown attribute 'concurrent'` or `cannot find 'NSGlassEffectView' in scope` on `ssh macmini`.

### Pitfall 3: `IOHIDManager` Dispatch Queue Crash & Use-After-Free on Stop/Wake
**What goes wrong:** App crashes with `EXC_BAD_INSTRUCTION` (`dispatch_assert_queue` failure) on first HID event, or crashes with `EXC_BAD_ACCESS` on sleep/wake re-arm.
**Why it happens:** (1) Calling `MainActor.assumeIsolated` inside an `IOHIDManager` callback running on a background serial queue; (2) calling `IOHIDManagerClose` immediately after async `IOHIDManagerCancel` while an in-flight callback still reads `Unmanaged.passUnretained(self)`; or (3) importing only `IOKit.hid` and missing `IOHIDCheckAccess` (which lives in `IOKit.hidsystem`).
**How to avoid:** Import both `IOKit.hid` and `IOKit.hidsystem`; pass a `Sendable` `HIDCallbackBox` via `Unmanaged.passRetained`, yield immutable `RawInputSignal` values directly from `hidQueue` (never calling `MainActor.assumeIsolated` off-main), and call `IOHIDManagerClose` + `Unmanaged.release()` **inside** `IOHIDManagerSetCancelHandler`.
**Warning signs:** Crash stack containing `_dispatch_assert_queue_fail` or `IOHIDManagerCancel` / `hidInputValueCallback`.

### Pitfall 4: `LibreSSL 3.3.6` Rejecting OpenSSL 3.x Flags in `setup-dev-cert.sh`
**What goes wrong:** `./scripts/setup-dev-cert.sh` fails on macOS with `openssl: Error: '-legacy' is an invalid command` or `-addext` failure.
**Why it happens:** Stock macOS `/usr/bin/openssl` is **LibreSSL 3.3.6** (`[VERIFIED: ssh macmini probe]`), not OpenSSL 3.x.
**How to avoid:** Use a temporary `openssl.cnf` with `[v3_codesign]` (`basicConstraints = critical,CA:FALSE`, `keyUsage = critical,digitalSignature`, `extendedKeyUsage = critical,codeSigning`) and standard `openssl pkcs12 -export` without `-legacy` (empirically verified on `macmini`).
**Warning signs:** `unknown option -legacy` when running `setup-dev-cert.sh`.

### Pitfall 5: `GCController` Identity & Transport Correlation Across BLE 5.x vs USB-C
**What goes wrong:** `GCController` and `IOHIDManager` report different object addresses/identifiers for the same physical controller, causing a single Guide press to bypass deduplication or display duplicate controller entries.
**Why it happens:** `GCController` does not directly expose `IOHIDDevice` `locationID` in public API, and macOS wraps USB/BLE controllers through `gamecontrollerd`.
**How to avoid:**
- Use `GCController` (`ObjectIdentifier` / stable UUID assigned on connect) as the **authoritative connected-controller inventory** (displaying name, battery, active status), augmented with HID transport hints (`BluetoothLowEnergy` / `Bluetooth` / `USB`) matched by product name / vendor ID or inferred cleanly (`battery != nil` → Bluetooth wireless, `battery == nil` → USB-C wired fallback when HID isn't granted).
- In `GuideDeduplicator`, apply the **50ms dedup window globally across sources (`GCController` ↔ `IOHIDManager`)** for Guide press/release events (a human cannot intentionally double-press Guide on two different controllers within 50ms!), while attributing `activeControllerID` to the `GCController` that fired (or the sole/most-recent connected `GCController` when triggered solely via `IOHIDManager`).
**Warning signs:** Single physical Xbox Guide press logs two consecutive triggers 5–20ms apart (`ioHID` + `gcController`).

### Pitfall 6: `SMAppService.mainApp.register()` Failing Outside `/Applications`
**What goes wrong:** Developer tests Launch at Login directly from `~/Developer/MacGameBar/dist/MacGameBar.app`; `SMAppService.mainApp.register()` either throws an error or registers a stale dev path that breaks after cleanup.
**Why it happens:** macOS `SMAppService.mainApp` works most reliably for bundles installed under `/Applications/MacGameBar.app` (or `~/Applications/MacGameBar.app`) and can return `.requiresApproval` until approved in *System Settings → General → Login Items & Extensions*.
**How to avoid:** Always display live `SMAppService.mainApp.status`, surface an inline amber badge + **"Open Login Items Settings"** button (`SMAppService.openSystemSettingsLoginItems()`) whenever `.requiresApproval`, and show a non-blocking informational hint in the popover if `Bundle.main.bundlePath` is not under `/Applications` or `~/Applications`.
**Warning signs:** Toggle immediately snaps back OFF or logs `Operation not permitted` when running from `dist/`.

### Pitfall 7: Missing `GCController.shouldMonitorBackgroundEvents = true` or Serial `handlerQueue`
**What goes wrong:** `View + Menu` chord works while MacGameBar's popover is open, then stops working completely as soon as Finder, Safari, or Steam is focused.
**Why it happens:** `GCController.shouldMonitorBackgroundEvents` defaults to `false` since macOS 11.3 (`[VERIFIED: MacOSX15.5.sdk header]`).
**How to avoid:** Set `GCController.shouldMonitorBackgroundEvents = true` BEFORE attaching to `GCController.controllers()` or registering `GCControllerDidConnect`, and assign a dedicated serial `DispatchQueue` to `controller.handlerQueue` on every connected controller (including reconnects after sleep/wake!).
**Warning signs:** Popover shows controller connected, `View + Menu` triggers only while popover is open.

---

## Code Examples

### 1. `Packages/MacGameBar/Package.swift` (Verified Swift 6.0/6.1 CLT-Compatible)

```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MacGameBar",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(name: "MacGameBarCore", targets: ["MacGameBarCore"]),
        .library(name: "MacGameBarMacOS", targets: ["MacGameBarMacOS"]),
        .library(name: "MacGameBarUI", targets: ["MacGameBarUI"]),
        .executable(name: "MacGameBar", targets: ["MacGameBarApp"])
    ],
    targets: [
        .target(
            name: "MacGameBarCore",
            path: "Sources/MacGameBarCore"
        ),
        .target(
            name: "MacGameBarMacOS",
            dependencies: ["MacGameBarCore"],
            path: "Sources/MacGameBarMacOS",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("GameController"),
                .linkedFramework("IOKit"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .target(
            name: "MacGameBarUI",
            dependencies: ["MacGameBarCore", "MacGameBarMacOS"],
            path: "Sources/MacGameBarUI",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI")
            ]
        ),
        .executableTarget(
            name: "MacGameBarApp",
            dependencies: ["MacGameBarCore", "MacGameBarMacOS", "MacGameBarUI"],
            path: "Sources/MacGameBarApp"
        ),
        .testTarget(
            name: "MacGameBarCoreTests",
            dependencies: ["MacGameBarCore"],
            path: "Tests/MacGameBarCoreTests"
        )
    ]
)
```

### 2. Root `project.yml` (XcodeGen — Zero Source Duplication, Clean Local Package Path)

```yaml
name: MacGameBar
options:
  bundleIdPrefix: com.macgamebar
  deploymentTarget:
    macOS: "15.0"
  xcodeVersion: "16.4"

packages:
  MacGameBar:
    path: Packages/MacGameBar

targets:
  MacGameBar:
    type: application
    platform: macOS
    sources:
      - path: App
        excludes:
          - "Info.plist"
          - "MacGameBar.entitlements"
    info:
      path: App/Info.plist
    entitlements:
      path: App/MacGameBar.entitlements
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.macgamebar.MacGameBar
        PRODUCT_NAME: MacGameBar
        MARKETING_VERSION: "0.1.0"
        CURRENT_PROJECT_VERSION: "1"
        SWIFT_VERSION: "6.0"
        ARCHS: arm64
        ENABLE_HARDENED_RUNTIME: YES
        CODE_SIGN_STYLE: Manual
        CODE_SIGN_IDENTITY: "-"
    dependencies:
      - package: MacGameBar
        product: MacGameBarCore
      - package: MacGameBar
        product: MacGameBarMacOS
      - package: MacGameBar
        product: MacGameBarUI
```

### 3. `App/Info.plist` & `App/MacGameBar.entitlements`

```xml
<!-- App/Info.plist -->
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>MacGameBar</string>
    <key>CFBundleExecutable</key>
    <string>MacGameBar</string>
    <key>CFBundleIdentifier</key>
    <string>com.macgamebar.MacGameBar</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>MacGameBar</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>15.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright © 2026 MacGameBar Contributors. MIT License.</string>
</dict>
</plist>
```

```xml
<!-- App/MacGameBar.entitlements -->
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.app-sandbox</key>
    <false/>
</dict>
</plist>
```

### 4. `GCControllerSource` Configuration Pattern (`[VERIFIED: MacOSX15.5.sdk header]`)

```swift
import Foundation
import GameController
import OSLog
import MacGameBarCore

public final class GCControllerSource: @unchecked Sendable {
    private let logger = Logger(subsystem: "com.macgamebar.MacGameBar", category: "GCControllerSource")
    private let handlerQueue = DispatchQueue(label: "com.macgamebar.gccontroller", qos: .userInteractive)
    private var tokens: [NSObjectProtocol] = []

    public func start(
        onSignal: @escaping @Sendable (RawInputSignal) -> Void,
        onInventoryChange: @escaping @Sendable ([ControllerSnapshot]) -> Void
    ) {
        // CRITICAL: Must be set true so background LSUIElement agent receives Xbox controller input
        GCController.shouldMonitorBackgroundEvents = true

        let center = NotificationCenter.default
        let connectToken = center.addObserver(
            forName: .GCControllerDidConnect,
            object: nil,
            queue: nil
        ) { [weak self] notification in
            guard let self, let controller = notification.object as? GCController else { return }
            self.attach(controller, onSignal: onSignal)
            onInventoryChange(self.currentSnapshots())
        }
        let disconnectToken = center.addObserver(
            forName: .GCControllerDidDisconnect,
            object: nil,
            queue: nil
        ) { [weak self] notification in
            guard let self, let controller = notification.object as? GCController else { return }
            let id = Self.controllerID(for: controller)
            onSignal(.controllerDisconnected(controllerID: id))
            onInventoryChange(self.currentSnapshots())
        }
        tokens = [connectToken, disconnectToken]

        for controller in GCController.controllers() {
            attach(controller, onSignal: onSignal)
        }
        onInventoryChange(currentSnapshots())
    }

    private func attach(_ controller: GCController, onSignal: @escaping @Sendable (RawInputSignal) -> Void) {
        controller.handlerQueue = handlerQueue
        let id = Self.controllerID(for: controller)

        guard let gamepad = controller.extendedGamepad else { return }

        // Request macOS to deliver buttonHome directly instead of system gesture when permitted
        gamepad.buttonHome?.preferredSystemGestureState = .disabled
        gamepad.buttonHome?.pressedChangedHandler = { _, _, pressed in
            onSignal(.guideButtonChanged(controllerID: id, isPressed: pressed, source: .gcController, transportHint: nil))
        }

        // Bind all buttons referenced by curated FallbackChordPreset options (D-05)
        gamepad.buttonOptions?.pressedChangedHandler = { _, _, pressed in
            onSignal(.chordButtonChanged(controllerID: id, button: .view, isPressed: pressed))
        }
        gamepad.buttonMenu.pressedChangedHandler = { _, _, pressed in
            onSignal(.chordButtonChanged(controllerID: id, button: .menu, isPressed: pressed))
        }
        gamepad.leftShoulder.pressedChangedHandler = { _, _, pressed in
            onSignal(.chordButtonChanged(controllerID: id, button: .leftShoulder, isPressed: pressed))
        }
        gamepad.rightShoulder.pressedChangedHandler = { _, _, pressed in
            onSignal(.chordButtonChanged(controllerID: id, button: .rightShoulder, isPressed: pressed))
        }
        gamepad.leftThumbstickButton?.pressedChangedHandler = { _, _, pressed in
            onSignal(.chordButtonChanged(controllerID: id, button: .leftThumbstickButton, isPressed: pressed))
        }
    }
}
```

### 5. `scripts/setup-dev-cert.sh` (Empirically Verified with `LibreSSL 3.3.6` on Mac mini)

```bash
#!/usr/bin/env bash
set -euo pipefail

CERT_NAME="${MACGAMEBAR_SIGN_IDENTITY:-MacGameBarDev}"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"

if security find-identity -v -p codesigning | grep -q "\"${CERT_NAME}\""; then
    echo "✓ Trusted code-signing identity '${CERT_NAME}' already exists."
    exit 0
fi

TMP_DIR=$(mktemp -d /tmp/macgamebar-cert.XXXXXX)
trap 'rm -rf "$TMP_DIR"' EXIT
P12_PASS=$(openssl rand -hex 16)

cat > "$TMP_DIR/cert.cnf" << EOF
[ req ]
default_bits       = 2048
distinguished_name = req_dn
x509_extensions    = v3_codesign
prompt             = no

[ req_dn ]
CN = ${CERT_NAME}

[ v3_codesign ]
basicConstraints = critical,CA:FALSE
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
EOF

openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
    -config "$TMP_DIR/cert.cnf" \
    -keyout "$TMP_DIR/dev.key" -out "$TMP_DIR/dev.crt"

openssl pkcs12 -export \
    -in "$TMP_DIR/dev.crt" -inkey "$TMP_DIR/dev.key" \
    -out "$TMP_DIR/dev.p12" -passout "pass:${P12_PASS}"

security import "$TMP_DIR/dev.p12" \
    -k "$KEYCHAIN" \
    -P "$P12_PASS" \
    -T /usr/bin/codesign

echo ""
echo "Imported '${CERT_NAME}' into ${KEYCHAIN}."
echo "ONE-TIME ACTION REQUIRED (prevents TCC Input Monitoring resets on rebuild):"
echo "  1. Open Keychain Access -> login -> My Certificates -> double-click '${CERT_NAME}'"
echo "  2. Expand 'Trust' -> set 'Code Signing' to 'Always Trust'"
echo "  3. Close the window and confirm with your Mac password/Touch ID"
echo "  4. Verify with: security find-identity -v -p codesigning"
```

---

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|--------------|------------------|--------------|--------|
| `SMLoginItemSetEnabled` + helper bundle target | `SMAppService.mainApp` + `openSystemSettingsLoginItems()` | macOS 13 Ventura | Single-API opt-in Launch at Login with `.requiresApproval` visibility (`[VERIFIED: MacOSX15.5.sdk header]`). |
| `IOHIDManagerScheduleWithRunLoop` + `CFRunLoop` | `IOHIDManagerSetDispatchQueue` + `IOHIDManagerActivate` + `IOHIDManagerCancel` + `IOHIDManagerSetCancelHandler` | macOS 10.15 Catalina | Clean GCD isolation, no main-runloop stalls, safe async cancel teardown (`[VERIFIED: MacOSX15.5.sdk header]`). |
| `XCTest` (`XCTestCase`, `XCTAssertEqual`) | **Swift Testing** (`import Testing`, `@Test`, `#expect`, `@Test(arguments:)`) | Swift 6 / Xcode 16 | Faster parallel tests, rich failure diffs, verified bundled inside Swift 6.1.2 CLT without Xcode (`[VERIFIED: ssh macmini probe]`). |
| `ObservableObject` + `@Published` | `@Observable` macro (Observation framework) | macOS 14 / Swift 5.9 | Fine-grained SwiftUI invalidation for live controller battery & trigger logs without redundant view redraws. |
| `NSStatusBar.system.statusItem` + manual `NSPopover` | SwiftUI `MenuBarExtra(.window)` | macOS 13+ / 15+ | Native SwiftUI popover presentation paired with `@NSApplicationDelegateAdaptor` for eager background engine startup. |

**Deprecated/outdated:**
- `SMLoginItemSetEnabled`: Deprecated in macOS 13+; forbidden per `GEMINI.md`.
- `NSApplication.ActivationOptions.activateIgnoringOtherApps`: Deprecated in macOS 14+; forbidden per `GEMINI.md`.
- `GCController.shouldMonitorBackgroundEvents` default `true`: Changed to `false` in macOS 11.3; MUST be explicitly set to `true`.

---

## Assumptions Log

| # | Claim | Section | Risk if Wrong |
|---|-------|---------|---------------|
| A1 | On macOS 27.2.1 (`26B131`), setting `buttonHome?.preferredSystemGestureState = .disabled` combined with passive `IOHIDManager` (`0x0C`/`0x0223`) receives Guide presses while `homeButtonLongPressAction = "com.apple.apps.launcher"` is active, OR requires the user to disable System Settings → Game Controllers shortcuts first. `[ASSUMED]` | Summary, Architecture Pattern 1, Hardware Checklist | If macOS 27.2.1 swallows `0x0C`/`0x0223` before user-space HID while OS shortcuts are enabled, the `View + Menu` 250ms fallback chord (`INPUT-02`) guarantees immediate functionality and the popover links directly to *System Settings → Game Controllers* to liberate Guide. Verified during Phase 1 on-device hardware check. |
| A2 | Wired USB-C Xbox Series X\|S / One S controllers on macOS 27.2.1 deliver Guide either via `GCController.buttonHome` or `IOHIDManager` Consumer `0x0C`/`0x0223` (or vendor report). `[ASSUMED]` | INPUT-01, Hardware Checklist | If USB-C Guide uses a different HID usage page/usage on Apple's native USB Xbox driver, our debug `OSLog` telemetry in `IOHIDPassiveSource` (logging unknown usage pages on Vendor `0x045E` at `.debug` level) will immediately reveal the exact usage pair on first USB-C press on the Mac mini. |
| A3 | GitHub Actions `macos-26` runner ships with Homebrew `xcodegen` installable via `brew install xcodegen` and supports `swift test` + `xcodebuild` for `arm64`. `[ASSUMED]` | Validation Architecture, CI Workflow | If `macos-26` runner image has transient XcodeGen compatibility quirks, our CI workflow runs `swift test --package-path Packages/MacGameBar` and SwiftPM `.app` assembly independently from the `xcodegen` + `xcodebuild` step so core test verification is never blocked. |
| A4 | When macOS wakes from sleep (`NSWorkspace.didWakeNotification`), cancelling and recreating `IOHIDManager` plus re-scanning `GCController.controllers()` cleanly restores BLE 5.x Xbox controller input without restarting the app. `[ASSUMED]` | AGENT-03, Architecture Pattern 1 | Verified explicitly in Phase 1 Hardware Checklist item 4 (Mac sleep/wake + controller power-cycle test on M2 Mac mini). |

---

## Open Questions (RESOLVED)

1. **Exact USB-C Xbox Controller Guide HID Usage on macOS 27.2.1**
   - What we know: BLE 5.x Xbox controllers send Guide on `kHIDPage_Consumer` (`0x0C`) / `kHIDUsage_Csmr_ACHome` (`0x0223`), and macOS 15+ includes a native USB Xbox driver via `GCController`.
   - What's unclear: Whether Apple's native USB Xbox driver on macOS 27.2.1 forwards Guide via `GCController.buttonHome`, `0x0C`/`0x0223`, or another HID usage when backgrounded.
   - Recommendation: Include optional verbose `.debug`-level `OSLog` logging of raw button usages from Vendor `0x045E` devices in `IOHIDPassiveSource` so the first USB-C press on the Mac mini immediately confirms the exact usage in `log stream` or the diagnostic popover.
   - **RESOLVED:** Adopted directly in Plan `01-04` (`IOHIDPassiveSource.swift` emits `.debug`-level `OSLog` telemetry of raw `usagePage`/`usage` hex for non-zero button presses exclusively on Microsoft Vendor ID `0x045E` devices, never logging non-gamepad devices) and explicitly verified on physical USB-C hardware in Plan `01-05` Task 2 (checkpoint item 2 with `log stream --level debug --predicate 'subsystem == "com.macgamebar.MacGameBar"'`).

2. **macOS 27.2.1 `homeButtonLongPressAction = "com.apple.apps.launcher"` Interception Timing**
   - What we know: Live `defaults read com.apple.GameController` on `macmini` confirmed `bluetoothPrefsMenuLongPressAction = 1` and `homeButtonLongPressAction = "com.apple.apps.launcher"` are currently set.
   - What's unclear: Whether a short Guide press (<500ms) bypasses `homeButtonLongPressAction` cleanly while a >=500ms hold launches macOS's app launcher, or whether macOS intercepts both until disabled in *System Settings → Game Controllers*.
   - Recommendation: Surface a direct **"Game Controller Shortcuts…"** button in Settings/Popover opening `x-apple.systempreferences:com.apple.Game-Controller-Settings.extension` (`[CITED: macOS System Settings URL scheme]`), and verify both short and long Guide presses on the M2 Mac mini during Phase 1 verification.
   - **RESOLVED:** Adopted across Plans `01-03`, `01-04`, and `01-05`: `TriggerEngine` guarantees the 250ms `View + Menu` fallback chord (`INPUT-02`, `D-04`, `D-05`) works even under full Guide contention; `PermissionsService.openGameControllerSettings()` deep-links to `x-apple.systempreferences:com.apple.Game-Controller-Settings.extension` from `SettingsView` (`01-05` Task 1); and Plan `01-05` Task 2 (checkpoint item 2) verifies both `<500ms` short and `>=500ms` long Guide presses over BLE 5.x on the live macOS 27.2.1 Mac mini.

---

## Environment Availability

### Windows Authoring Host (`d:\code\gamebar-macosx`)
| Dependency | Required By | Available | Version / Path | Fallback |
|------------|------------|-----------|----------------|----------|
| `ssh` (OpenSSH) | Remote Mac mini build/test verification | ✓ `[VERIFIED]` | `C:\WINDOWS\System32\OpenSSH\ssh.exe` | — |
| `scp` | File transfer to Mac mini | ✓ `[VERIFIED]` | `C:\WINDOWS\System32\OpenSSH\scp.exe` | `tar` piped over `ssh` (faster) |
| `tar` (bsdtar) | Fast tar-over-SSH sync to Mac mini | ✓ `[VERIFIED]` | `C:\WINDOWS\system32\tar.exe` | `scp -r` |
| `git` | Version control & commits | ✓ `[VERIFIED]` | `C:\Program Files\Git\cmd\git.exe` | — |
| `rsync` (Windows) | Syncing repo to Mac mini | ✗ `[VERIFIED]` | Not installed on Windows PATH | Use `tar -cf - --exclude=.git --exclude=.planning --exclude=.build . \| ssh macmini "mkdir -p ~/Developer/MacGameBar && tar -xf - -C ~/Developer/MacGameBar"` |

### Live Apple Silicon Test Target (`ssh -o BatchMode=yes macmini`)
| Dependency | Required By | Available | Version / Path | Fallback |
|------------|------------|-----------|----------------|----------|
| macOS Hardware | Real compilation, signing, hardware testing | ✓ `[VERIFIED]` | **macOS 27.2.1 (`26B131`)**, **Apple M2 (`arm64`)** | — |
| Apple Swift CLT (`swift`) | `swift test` & `swift build` | ✓ `[VERIFIED]` | **Apple Swift 6.1.2** (`swiftlang-6.1.2.1.2`) | — |
| macOS SDK | Linking AppKit/SwiftUI/GameController/IOKit/ServiceManagement | ✓ `[VERIFIED]` | **`MacOSX15.5.sdk`** (`24F74`) | — |
| Swift Testing (`Testing.framework`) | `swift test` with `import Testing` | ✓ `[VERIFIED]` | **Testing Library `124.4`** (CLT bundled) | — |
| `codesign`, `security`, `openssl` | Persistent local `MacGameBarDev` signing | ✓ `[VERIFIED]` | macOS system tools + **`LibreSSL 3.3.6`** | Ad-hoc `-` fallback (TCC resets per rebuild) |
| `tar`, `rsync` | Receiving synced workspace | ✓ `[VERIFIED]` | `/usr/bin/tar`, `/usr/bin/rsync` | — |
| `Xcode.app` | `xcodebuild` | ✗ `[VERIFIED]` | Not installed on Mac mini | **SwiftPM CLT build (`swift build` + `dev-run.sh`) locally; `xcodegen` + `xcodebuild` on GitHub Actions `macos-26` CI** |
| `xcodegen` | Generating `MacGameBar.xcodeproj` locally | ✗ `[VERIFIED]` | Not installed on Mac mini | Not needed locally (only used on CI / Macs with Xcode) |
| Code Signing Identity (`MacGameBarDev`) | Persistent TCC Input Monitoring across local rebuilds | ✗ `[VERIFIED]` (`0 valid identities found`) | Created once via `./scripts/setup-dev-cert.sh` | Ad-hoc `-` fallback with console warning |

**Missing dependencies with no fallback:** None — every Phase 1 build, test, and run capability has a verified path on the live CLT-only Mac mini and GitHub Actions CI.

**Missing dependencies with fallback:**
- `Xcode.app` & `xcodegen` absent on Mac mini → covered by SwiftPM CLT build + `scripts/dev-run.sh` locally, and verified by GitHub Actions `macos-26` CI.
- `rsync` absent on Windows → covered by native Windows `tar.exe` piped over passwordless `ssh macmini`.

---

## Validation Architecture

### Test Framework
| Property | Value |
|----------|-------|
| Framework | **Swift Testing** (`import Testing`, `@Test`, `#expect`, `Testing Library 124.4` bundled in Swift 6.1.2 CLT) `[VERIFIED: ssh macmini probe]` |
| Config file | `Packages/MacGameBar/Package.swift` (`MacGameBarCoreTests` target) — created in Wave 0 / Plan 1 |
| Quick run command (on Mac mini / macOS) | `swift test --package-path Packages/MacGameBar` |
| Full suite command (on Mac mini / macOS) | `swift test --package-path Packages/MacGameBar && swift build --package-path Packages/MacGameBar --product MacGameBar` |
| Remote verification from Windows (PowerShell) | Sync via `tar`-over-SSH to `~/Developer/MacGameBar` + run `swift test` and `swift build` directly on `ssh macmini` (exact commands below) |

### Phase Requirements → Test Map

| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|--------|----------|-----------|-------------------|-------------|
| **AGENT-01** | Default settings (`launchAtLogin` off, English defaults), `MenuBarIconState` transitions (`disconnected` → `connected` → `pulsing`), diagnostic ring buffer cap & formatting, bundle metadata (`Info.plist` `LSUIElement = true`, bundle ID `com.macgamebar.MacGameBar`, `app-sandbox = false`) | unit + bundle smoke | `swift test --package-path Packages/MacGameBar --filter "DiagnosticLogTests\|AgentStateTests"` + `plutil -lint App/Info.plist App/MacGameBar.entitlements` | ❌ Wave 0 |
| **AGENT-02** | `LoginItemService` state mapping (`.notRegistered`, `.enabled`, `.requiresApproval`, `.notFound`), opt-in default OFF, `/Applications` path detection helper, toggle register/unregister command dispatch via mock `LoginItemManaging` | unit + manual reboot UAT | `swift test --package-path Packages/MacGameBar --filter LoginItemCoordinatorTests` | ❌ Wave 0 |
| **AGENT-03** | Controller disconnect clears held Guide/chord state without emitting phantom triggers; `systemDidWake` flushes stale pending holds and allows clean re-trigger on reconnect without app restart | unit + hardware UAT | `swift test --package-path Packages/MacGameBar --filter ReconnectResilienceTests` | ❌ Wave 0 |
| **INPUT-01** | Guide button short press (`< 500ms` on release → `.guideShortPress`), long press (`>= 500ms` hold → `.guideLongPress` fired once, release suppressed), boundary cases (`499ms` vs `500ms`), 50ms dual-source (`GCController` + `IOHIDManager`) deduplication, `IOHIDManager`-only firing when `GCController` suppressed, multi-controller active handoff (`D-07`) | unit + hardware UAT | `swift test --package-path Packages/MacGameBar --filter "TriggerEngineTests\|DualSourceDeduplicationTests\|MultiControllerTrackerTests"` | ❌ Wave 0 |
| **INPUT-02** | All 5 curated `FallbackChordPreset` options (`viewMenu`, `lbRbView`, `lbRbMenu`, `menuL3`, `disabled`), exact 250ms hold threshold (`249ms` rejected, `250ms` fires once), quick tap rejection, single-fire until release, cross-controller non-contamination (Controller A `View` + Controller B `Menu` does NOT trigger) | unit + hardware UAT | `swift test --package-path Packages/MacGameBar --filter FallbackChordTests` | ❌ Wave 0 |

### Exact Remote Verification Commands (Windows PowerShell → Live `ssh macmini`)

Runnable directly from `d:\code\gamebar-macosx` on Windows against the live Apple M2 / macOS 27.2.1 / Swift 6.1.2 CLT Mac mini:

```powershell
# 1. Sync repo from Windows to ~/Developer/MacGameBar on Mac mini (excludes .git, .planning, build artifacts)
tar --exclude=.git --exclude=.planning --exclude=.build --exclude=dist -cf - . | `
  ssh -o BatchMode=yes macmini "mkdir -p ~/Developer/MacGameBar && tar -xf - -C ~/Developer/MacGameBar"

# 2. Run pure-Swift Swift Testing suite + full app binary build + plist validation on Apple Silicon
ssh -o BatchMode=yes macmini 'set -e; cd ~/Developer/MacGameBar; plutil -lint App/Info.plist App/MacGameBar.entitlements; swift test --package-path Packages/MacGameBar; swift build --package-path Packages/MacGameBar --product MacGameBar'

# 3. Assemble & sign MacGameBar.app bundle (no GUI launch) and verify signature + Info.plist + entitlements
ssh -o BatchMode=yes macmini 'set -e; cd ~/Developer/MacGameBar; ./scripts/dev-run.sh --build-only; codesign --verify --verbose=2 dist/MacGameBar.app; codesign -d --entitlements - dist/MacGameBar.app 2>&1 | grep -A2 "app-sandbox"; defaults read "$PWD/dist/MacGameBar.app/Contents/Info.plist" LSUIElement; defaults read "$PWD/dist/MacGameBar.app/Contents/Info.plist" CFBundleIdentifier'
```

*(Note: Adding a `--build-only` flag to `./scripts/dev-run.sh` lets automated remote verification assemble, sign, and verify `dist/MacGameBar.app` headlessly over SSH without launching a GUI session prematurely!)*

### Exact GitHub Actions CI Build & Test Commands (`.github/workflows/ci.yml`)

```yaml
name: CI (macOS Apple Silicon)

on:
  push:
    branches: [main]
  pull_request:

jobs:
  build-and-test:
    name: Swift Test & App Bundle (arm64)
    runs-on: macos-26

    steps:
      - uses: actions/checkout@v4

      - name: Validate Plists & Entitlements
        run: plutil -lint App/Info.plist App/MacGameBar.entitlements

      - name: Run Pure-Swift Core Unit Tests (Swift Testing)
        run: swift test --package-path Packages/MacGameBar

      - name: Verify SwiftPM CLT App Build & Assembly
        run: |
          ./scripts/dev-run.sh --build-only --adhoc
          codesign --verify --verbose=2 dist/MacGameBar.app

      - name: Install XcodeGen & Build Xcode App Target (arm64)
        run: |
          brew install xcodegen
          xcodegen generate
          xcodebuild \
            -project MacGameBar.xcodeproj \
            -scheme MacGameBar \
            -configuration Debug \
            -arch arm64 \
            -derivedDataPath build/DerivedData \
            CODE_SIGN_IDENTITY="-" \
            CODE_SIGNING_REQUIRED=NO \
            build

      - name: Package & Upload Unsigned App Artifact
        run: |
          ditto -c -k --sequesterRsrc --keepParent \
            build/DerivedData/Build/Products/Debug/MacGameBar.app \
            build/MacGameBar-arm64.app.zip

      - uses: actions/upload-artifact@v4
        with:
          name: MacGameBar-arm64-app
          path: build/MacGameBar-arm64.app.zip
          retention-days: 14
```

### On-Device Hardware Verification Checklist (Apple M2 Mac mini, macOS 27.2.1)

Executed interactively by the maintainer at the end of Phase 1 (using the menu-bar popover's rolling **Last Trigger** log + optional **Diagnostic Sound / Test Banner** toggle from `D-02`):

1. **Persistent Local Dev Certificate & Menu-Bar Agent (`AGENT-01`, `D-09`):**
   - [ ] Run `./scripts/setup-dev-cert.sh` on Mac mini, set `MacGameBarDev` to **Always Trust (Code Signing)** in Keychain Access, confirm `security find-identity -v -p codesigning` lists `MacGameBarDev`.
   - [ ] Run `./scripts/dev-run.sh`; confirm MacGameBar appears **only** in the menu bar (no Dock icon, no `Cmd+Tab` entry) with outline gamepad icon when no controller is connected.
   - [ ] Rebuild and relaunch `./scripts/dev-run.sh` after granting Input Monitoring; confirm **Input Monitoring stays Granted** without re-prompting (verifies zero TCC CDHash invalidation).
2. **Bluetooth 5.x (`0x0C`/`0x0223`) & USB-C Guide Button Capture (`INPUT-01`, `D-06`, `D-07`):**
   - [ ] Pair/connect Xbox Wireless Controller via **Bluetooth 5.x**; confirm menu-bar icon switches to filled gamepad and popover displays controller name, `BT` / `BLE` transport, and battery %.
   - [ ] Focus another app (Finder or Safari), enable **Diagnostic Sound**, and short-press Guide (`< 500ms`); confirm menu-bar icon pulses, diagnostic cue fires, and **Last Trigger** logs `guideShortPress` with source (`ioHID` or `gcController`) and hold duration `< 500ms` (zero double-fires within 50ms).
   - [ ] Hold Guide for `~700ms` (`>= 500ms`); confirm **Last Trigger** logs `guideLongPress` once at ~500ms (no duplicate `guideShortPress` on release).
   - [ ] Connect the Xbox controller via **USB-C cable**; confirm popover updates transport to `USB` and Guide button triggers cleanly from a background app (record raw HID usage if USB differs from `0x0C`/`0x0223`).
   - [ ] (If 2nd controller available) Press Guide on Controller 2; confirm it triggers and becomes the active controller (`D-07`).
3. **Configurable 250ms Fallback Chord Under macOS / Steam Contention (`INPUT-02`, `D-04`, `D-05`):**
   - [ ] Leave macOS Game Controller shortcuts or Steam running so Guide is contested; quickly tap `View` then `Menu` (`< 250ms`) — confirm **zero** false triggers.
   - [ ] Hold `View + Menu` simultaneously for `~300ms` while Finder or Steam is frontmost — confirm diagnostic cue fires and **Last Trigger** logs `fallbackChord (View + Menu)` with hold `>= 250ms`.
   - [ ] Switch preset in Settings to `LB + RB + Menu` (and `Disabled`); verify new preset triggers and `Disabled` suppresses chord triggers.
4. **Sleep/Wake & Bluetooth Auto-Sleep Reconnect (`AGENT-03`, `D-08`):**
   - [ ] Power off the Bluetooth Xbox controller (hold Guide 6s) → confirm icon reverts to outline gamepad silently (no notification prompt). Power controller back on → confirm icon flips back to filled gamepad automatically and Guide + `View + Menu` trigger immediately without restarting MacGameBar.
   - [ ] Put Mac mini to sleep (Apple menu → Sleep), wake Mac mini, reconnect controller → confirm Guide and `View + Menu` both work without restarting MacGameBar.
5. **Opt-In Launch at Login Reboot Test (`AGENT-02`, `D-03`):**
   - [ ] Copy signed `dist/MacGameBar.app` to `/Applications/MacGameBar.app`, launch from `/Applications`, confirm **Launch at Login** is OFF by default.
   - [ ] Toggle **Launch at Login** ON (approve in *System Settings → Login Items* if `.requiresApproval` banner appears), reboot or log out & back in → confirm MacGameBar auto-starts silently in the menu bar and immediately responds to Guide / `View + Menu` with zero mouse clicks.

### Sampling Rate
- **Per task commit:** Sync to `macmini` + `swift test --package-path Packages/MacGameBar` (< 5s incremental)
- **Per wave merge:** Full `swift test` + `swift build --product MacGameBar` + `./scripts/dev-run.sh --build-only` + `codesign --verify` on `macmini`
- **Phase gate:** Full automated suite green on `macmini` (and CI if pushed) + interactive on-device hardware checklist verified before `/gsd-verify-work`

### Wave 0 Gaps
- [ ] `Packages/MacGameBar/Package.swift` — SwiftPM multi-target manifest (`swift-tools-version: 6.0`, `platforms: [.macOS(.v15)]`)
- [ ] `Packages/MacGameBar/Tests/MacGameBarCoreTests/` — all 6 pure-Swift Swift Testing suites (`TriggerEngineTests`, `DualSourceDeduplicationTests`, `FallbackChordTests`, `MultiControllerTrackerTests`, `ReconnectResilienceTests`, `DiagnosticLogTests`)
- [ ] `App/Info.plist`, `App/MacGameBar.entitlements`, `project.yml`, `LICENSE`, `.gitignore`
- [ ] `scripts/setup-dev-cert.sh`, `scripts/dev-run.sh` (with `--build-only` and `--adhoc` flags), `scripts/tcc-reset.sh`
- [ ] `.github/workflows/ci.yml`

---

## Security Domain

### Applicable ASVS Categories

| ASVS Category | Applies | Standard Control |
|---------------|---------|-----------------|
| V2 Authentication | no | Local macOS desktop utility; no user accounts or remote login in Phase 1. |
| V3 Session Management | no | No network/web sessions in Phase 1 (Xbox OAuth arrives in Phase 4). |
| V4 Access Control | yes | Least-privilege macOS TCC posture: request **only** Input Monitoring (`kIOHIDRequestTypeListenEvent`) explicitly via user action; never request Screen Recording, Full Disk Access, or Contacts/Camera/Mic; degrade gracefully to `GCController`-only fallback chord if Input Monitoring is denied. |
| V5 Input Validation | yes | Strict validation of `IOHIDValue` usage pages/usages (`0x0C`/`0x0223` filtered to Xbox VID `0x045E` or gamepad devices so non-gamepad keyboard HID events are ignored); bounded diagnostic ring buffer (max 50 entries) prevents unbounded memory growth; curated `FallbackChordPreset` enum prevents invalid/malformed persisted `UserDefaults` values (unknown strings fall back safely to `.viewMenu`). |
| V6 Cryptography | yes | Local dev signing certificate generated via macOS system `LibreSSL` with `2048-bit RSA`, `SHA-256`, `codeSigning` EKU, and random per-import PKCS#12 passphrase (`openssl rand -hex 16`) cleaned up immediately via `trap 'rm -rf "$TMP_DIR"' EXIT` so no unencrypted `.key`/`.p12` remains on disk. |

### Known Threat Patterns for Native macOS HID Agents

| Pattern | STRIDE | Standard Mitigation |
|---------|--------|---------------------|
| **Keystroke harvesting / overly broad Input Monitoring tap** | Information Disclosure | Never match keyboard usage page (`kHIDPage_GenericDesktop`/`kHIDUsage_GD_Keyboard`) in `IOHIDManager`; match strictly Gamepad/Multi-Axis and Consumer `0x0C`/`0x0223` filtered to Xbox/gamepad devices; never log non-gamepad HID data. |
| **Exclusive HID device lock (`kIOHIDOptionsTypeSeizeDevice`) DoS** | Denial of Service | Strictly forbid `kIOHIDOptionsTypeSeizeDevice`; always pass `kIOHIDOptionsTypeNone` so MacGameBar can never soft-lock a controller if it crashes. |
| **Private key / `.p12` leakage on disk during local dev cert setup** | Information Disclosure | Generate `.key`/`.p12` strictly inside a `mktemp -d` directory with `trap 'rm -rf' EXIT` and random `openssl rand -hex 16` export password; never commit certificates or `.p12` files (`.gitignore` excludes `*.p12`, `*.key`, `*.crt`). |
| **Weak code signing / binary tampering bypassing Hardened Runtime** | Tampering | Always sign local `.app` bundles with `--options runtime` and explicit `App/MacGameBar.entitlements` (`com.apple.security.app-sandbox = false` only — no `allow-unsigned-executable-memory`, no `disable-library-validation`). |
| **Shell injection in build/signing scripts** | Tampering | Quote all shell path variables (`"$TMP_DIR"`, `"$CERT_NAME"`, `"$APP_BUNDLE"`) and run with `set -euo pipefail`. |

---

## Sources

### Primary (HIGH confidence)
- **Live Apple Silicon Mac mini empirical probe (`ssh -o BatchMode=yes macmini`)** — Verified macOS `27.2.1` (`26B131`), `arm64`, Apple Swift `6.1.2`, `MacOSX15.5.sdk` (`24F74`), `Testing.framework` (`124.4`), `LibreSSL 3.3.6`, `swift test` + `swift build` on CLT-only machine, `defaults read com.apple.GameController` (`homeButtonLongPressAction = "com.apple.apps.launcher"`, `bluetoothPrefsMenuLongPressAction = 1`, paired Xbox Wireless Controller).
- **`MacOSX15.5.sdk` Apple System Headers** — Verified exact signatures and header paths in `GCController.h`, `GCDevice.h`, `GCControllerElement.h`, `GCDeviceBattery.h`, `IOHIDManager.h`, `IOHIDUsageTables.h`, `IOKit/hidsystem/IOHIDLib.h`, and `ServiceManagement/SMAppService.h`.
- **Apple Developer Documentation (`developer.apple.com`)** — `GCController.shouldMonitorBackgroundEvents`, `GCControllerElement.preferredSystemGestureState`, `GCDevice.handlerQueue`, `GCDeviceBattery`, `IOHIDManagerSetDispatchQueue`/`Activate`/`Cancel`/`SetCancelHandler`, `IOHIDCheckAccess`/`IOHIDRequestAccess`, `SMAppService.mainApp`/`openSystemSettingsLoginItems()`.

### Secondary (MEDIUM confidence)
- **XcodeGen Local Package Documentation & GitHub Issues (`github.com/yonaskolb/XcodeGen`)** — Confirmed subdirectory local package (`Packages/MacGameBar`) avoids `path: .` GUID collisions with root `.xcodeproj`.
- **macOS System Settings Deep-Link References** — `x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_ListenEvent` (with legacy `com.apple.preference.security?Privacy_ListenEvent` fallback) and `x-apple.systempreferences:com.apple.Game-Controller-Settings.extension`.
- **GitHub Actions `macos-26` Runner & SwiftPM `.app` Bundle Packaging Guides** — Apple Silicon CI workflow and standard `Contents/MacOS` + `Contents/Info.plist` + `codesign` bundle assembly.

### Tertiary (LOW confidence — hardware verification required)
- **macOS 27.2.1 live Xbox Guide button interception & USB-C HID report delivery** — Flagged in `## Assumptions Log` (`A1`, `A2`, `A4`) and covered by the Phase 1 On-Device Hardware Verification Checklist.

---

## Metadata

**Confidence breakdown:**
- Standard stack & CLT toolchain: **HIGH** — Empirically verified `swift test` (Swift Testing 124.4), `swift build` (AppKit/SwiftUI/GameController/IOKit/ServiceManagement), `MacOSX15.5.sdk` headers, and `LibreSSL 3.3.6` cert generation directly on the live Mac mini.
- Architecture & Swift 6.1 concurrency: **HIGH** — Clean 3-layer `Packages/MacGameBar` + `App/` + `project.yml` layout with clock-injected pure-Swift `TriggerEngine` and race-free `IOHIDManager` cancel-handler lifecycle.
- On-device macOS 27.2.1 Guide/USB/wake hardware behavior: **MEDIUM-LOW** — Mitigated structurally by dual-layer `IOHIDManager` + 250ms `View + Menu` fallback chord and explicitly gated by the Phase 1 interactive hardware checklist.

**Research date:** 2026-12-03  
**Valid until:** 2027-01-02 (30 days for stable Apple SDKs; hardware checklist validated directly on target Mac mini during Phase 1 execution)
