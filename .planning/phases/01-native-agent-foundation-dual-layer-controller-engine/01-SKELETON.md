# Walking Skeleton — MacGameBar

**Phase:** 1  
**Generated:** 2026-12-03

## Capability Proven End-to-End

A macOS user on Apple Silicon (macOS 15–27+) can build, locally sign with a persistent Keychain identity (`MacGameBarDev`), and run MacGameBar silently in the menu bar (`LSUIElement = true`, no Dock icon) so pressing the Xbox Guide button (over Bluetooth 5.x Consumer Page `0x0C`/`0x0223` or USB-C) or the configurable 250ms fallback chord (`View + Menu`) from any foreground app reliably registers, deduplicates, and displays live trigger diagnostics across controller sleep/wake cycles and macOS login reboots.

## Architectural Decisions

| Decision | Choice | Rationale |
|---|---|---|
| Language & Toolchain Floor | Swift 6.0 tools floor (`swift-tools-version: 6.0`, `platforms: [.macOS(.v15)]`), verified on live Apple M2 Mac mini running Swift 6.1.2 CLT (`MacOSX15.5.sdk`) and GitHub Actions `macos-26` | Strict Swift 6 concurrency (`@MainActor`, `Sendable`) prevents data races between background HID/GCController callbacks and UI state; avoids Swift 6.2-only syntax or unguarded macOS 26 SDK symbols in Phase 1 so CLT-only Mac mini builds compile cleanly without `Xcode.app`. |
| 3-Layer Modular Architecture | Local SwiftPM package `Packages/MacGameBar/` (`MacGameBarCore` pure Swift Foundation-only + `MacGameBarMacOS` OS adapters + `MacGameBarUI` SwiftUI presentation + `MacGameBarApp` CLT executable + `MacGameBarCoreTests`) | Enables sub-5-second headless `swift test` (Swift Testing) for deterministic trigger/chord/dedup/reconnect logic while isolating fragile IOKit/GameController/ServiceManagement C/ObjC interop behind `Sendable` protocols. |
| Project Generation & Build Workflow | Dual path: `./scripts/dev-run.sh` (direct SwiftPM CLT build + `dist/MacGameBar.app` bundle assembly) AND root `project.yml` (XcodeGen referencing `Packages/MacGameBar`, avoiding `path: .` GUID collisions; `.xcodeproj` gitignored) | Authoring happens on Windows (`d:\code\gamebar-macosx`), hardware testing runs on a CLT-only Apple M2 Mac mini (`ssh macmini` without 15 GB `Xcode.app`), and CI runs full `swift test` + CLT assembly + `xcodegen`/`xcodebuild` on `macos-26`. |
| App Identity, Security & Signing | Bundle ID `com.macgamebar.MacGameBar` (costly to reverse), `LSUIElement = true`, non-sandboxed (`com.apple.security.app-sandbox = false`) + Hardened Runtime (`--options runtime`), persistent local `MacGameBarDev` Keychain identity via LibreSSL 3.3.6 (`setup-dev-cert.sh`) | Non-sandboxed Hardened Runtime is required for cross-app `IOHIDManager` Input Monitoring, Steam VDF/ACF reads (Phase 3), and `AXUIElement` fallback (Phase 5); persistent local dev certificate prevents macOS TCC from invalidating Input Monitoring CDHash on every rebuild. |
| Controller Input Engine | Dual-layer `GCControllerSource` (`shouldMonitorBackgroundEvents = true`, serial `handlerQueue`) + passive `IOHIDPassiveSource` (`kIOHIDOptionsTypeNone`, GCD `IOHIDManagerSetDispatchQueue`/`Activate`/`Cancel`/`SetCancelHandler`, Consumer `0x0C`/`0x0223` filtered to Xbox VID `0x045E`/gamepads) -> pure-Swift clock-injected `TriggerEngine` (50ms dedup, `<500ms`/`>=500ms` Guide split, 250ms curated fallback chord, multi-controller active routing) | Empirically verified macOS 27.2.1 claims `homeButtonLongPressAction` by default; dual-layer passive HID + `GCController` 250ms fallback chord guarantees reliable summon/dismiss without ever seizing HID devices or tapping keyboards. |
| Startup, Reconnect & UI Shell | Eager `AgentCoordinator.start()` inside `MacGameBarAppDelegate.applicationDidFinishLaunching(_:)` (enforcing `.accessory` policy); `SMAppService.mainApp` opt-in OFF by default; `NSWorkspace.didWakeNotification` silent HID re-arm & GCController rescan; SwiftUI `MenuBarExtra(.window)` in English with `LocalizedStringKey` strings | Prevents SwiftUI `MenuBarExtra` lazy-view starvation at macOS login; ensures zero idle timers and silent reconnect without `UNUserNotificationCenter` prompts. |
| Repository License | MIT License (`LICENSE` at repo root) | Open-source friendly foundation with zero third-party runtime dependencies in Phase 1. |

## Stack Touched in Phase 1

- [x] Walking Skeleton & Core Contracts — Plan `01-01` (`Packages/MacGameBar/Package.swift`, `DomainModels.swift`, `AgentDiagnostics.swift`, `AgentServiceProtocols.swift`, `AgentCoordinator.swift` skeleton, `MacGameBarAppShell.swift`, `MacGameBarApp.swift`, `AgentStateTests`, `DiagnosticLogTests`, `LoginItemCoordinatorTests`)
- [x] Bundle Metadata, Persistent Signing & CI — Plan `01-02` (`LICENSE`, `.gitignore`, `project.yml`, `App/Info.plist`, `App/MacGameBar.entitlements`, `App/MacGameBarApp.swift`, `scripts/setup-dev-cert.sh`, `scripts/dev-run.sh`, `scripts/tcc-reset.sh`, `.github/workflows/ci.yml`)
- [x] Pure-Swift Trigger Engine — Plan `01-03` (`MonotonicClock.swift`, `GuideDeduplicator.swift`, `TriggerEngine.swift`, plus 5 deterministic Swift Testing suites)
- [x] macOS Live OS Adapters — Plan `01-04` (`GCControllerSource`, `IOHIDPassiveSource`, `DualGamepadAdapter`, `LoginItemService`, `PermissionsService`, `DiagnosticFeedbackService`, and full `AgentCoordinator` wiring)
- [x] Diagnostic Menu-Bar UI & Hardware Verification — Plan `01-05` (`MacGameBarAppShell.swift`, `MenuBarPopoverView.swift`, `SettingsView.swift`, `ControllerStatusRow.swift`, `TriggerLogListView.swift`, signed bundle check, and on-device Mac mini hardware verification)

## Out of Scope (Deferred to Later Slices)

- Floating translucent `NSPanel` Game Bar overlay, 10-foot spatial focus navigation, and 120ms input drain isolation (Phase 2)
- Steam `libraryfolders.vdf` / `appmanifest_*.acf` discovery, box art caching, and one-press game / Big Picture launching (Phase 3)
- Xbox Cloud Gaming (`xbox.com/play`) & Xbox Remote Play (`xbox.com/remoteplay`) `SessionRunner` backends and in-stream Guide arbitration (Phase 4)
- Compact dashboard, Full-Screen Library Hub cover-art grid, Active Sessions strip, safe quit escalation, and auto-return on exit (Phase 5)
- First-Run Onboarding Wizard, Sparkle `2.10.1` EdDSA auto-updates, notarized Developer ID `.dmg`, and Homebrew Cask (Phase 6)
- Non-English UI translations / String Catalog (`POL-07`, post-v1)

## Subsequent Slice Plan

Each later phase adds one vertical slice on top of this skeleton without altering its architectural decisions:

- **Phase 2:** Translucent auxiliary `NSPanel` Game Bar overlay, 100% gamepad focus navigation, button glyph prompts, and zero-ghost-input isolation consuming Phase 1's `TriggerEvent` stream
- **Phase 3:** Automatic multi-drive Steam library discovery, artwork caching, and one-press Steam / Big Picture launching
- **Phase 4:** Pluggable Xbox Cloud Gaming & Remote Play `SessionRunner` with Context-Aware Guide Arbitration consuming Phase 1's `guideShortPress` vs. `guideLongPress` events
- **Phase 5:** Unified Couch Hub, Full-Screen Library Hub, and controller-driven session switching/quit lifecycle
- **Phase 6:** Guided First-Run Onboarding Wizard, Sparkle auto-updates, notarized DMG, and Homebrew Cask distribution
