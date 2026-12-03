# Phase 6: Guided Onboarding Wizard & Open-Source Release Packaging - Context

**Gathered:** 2026-12-03
**Status:** Ready for planning (autonomous `/gsd-autonomous` mode)

<domain>
## Phase Boundary

Deliver the final two v1 requirements — `ONBD-01` (Guided First-Run Onboarding Wizard) and `ONBD-02` (Open-Source Build, Signing, Notarization, Sparkle, Homebrew Cask & Contributor Documentation) — on top of the verified Phase 1–5 native Swift 6 agent, overlay, Steam discovery, Xbox Play streaming, and unified couch hub.

Target hardware & toolchain floor (empirically verified on `macmini`):
- Apple Silicon (`arm64`), macOS 15.0+ deployment target (tested live on `macOS 27.2.1` with `Apple Swift 6.1.2`, `MacOSX15.5.sdk`, `LibreSSL 3.3.6`, SwiftPM CLT, no `Xcode.app` required for SwiftPM CLT builds).
- `swift-tools-version: 6.0` in `Packages/MacGameBar/Package.swift` — zero third-party SwiftPM dependencies inside `Packages/MacGameBar/Package.swift` so offline/CLT builds and `swift test` stay fast and self-contained.
- Non-sandboxed Hardened Runtime (`com.apple.security.app-sandbox = false` only), `LSUIElement = true`, English-only UI using standard SwiftUI `LocalizedStringKey` literals for clean post-v1 localization.
</domain>

<decisions>
## Implementation Decisions

- **D-01:** Pure-Swift Onboarding State Machine & Install-Location Policy (`MacGameBarCore`)
- **OnboardingModels & OnboardingStateMachine:** Create Foundation-only models and deterministic policy logic in `Packages/MacGameBar/Sources/MacGameBarCore/Onboarding/OnboardingModels.swift` and `OnboardingStateMachine.swift`:
  - `OnboardingStep`: `.installLocation`, `.permissions`, `.conflicts`, `.launchAtLogin`.
  - `InstallLocationStatus`: `.installedInApplications`, `.installedInUserApplications`, `.runningOutsideApplications(currentPath: String)`.
  - `InstallLocationPolicy.evaluate(bundlePath:)`: detects `/Applications/...` and `~/Applications/...` (normalizing trailing slashes/symlinks); flags DMG (`/Volumes/...`), `~/Downloads/...`, or dev build directories (`dist/`, `.build/`) with actionable move-to-Applications guidance. Never silently copies or modifies bundles on disk.
  - `AccessibilityStatus`: `.granted`, `.notGranted`.
  - `OnboardingSnapshot` + `OnboardingReadinessPolicy`: computes overall readiness (`isInputMonitoringReady`, `isFullyConfigured`, `hasPendingWarnings`), allows completing onboarding even when optional Accessibility or Launch at Login is skipped, while clearly distinguishing required Input Monitoring from recommended Accessibility.
  - Extend `AgentSettings` (`Packages/MacGameBar/Sources/MacGameBarCore/Models/AgentDiagnostics.swift` or `DomainModels.swift` — wherever `AgentSettings` lives) with persisted `hasCompletedOnboarding: Bool` (default `false`), `macOSConflictAcknowledged: Bool` (default `false`), and `steamConflictAcknowledged: Bool` (default `false`), plus `UpdateChecking` protocol (`UpdateCheckCapability`: `.sparkle`, `.gitHubReleasesFallback`) so Core stays 100% Foundation-only.

- **D-02:** Accessibility Permission Service, Live-Polled Onboarding Window & Conditional Sparkle Adapter (`MacGameBarMacOS`)
- **PermissionsService extension:** Extend `PermissionsChecking` (in `MacGameBarCore`) and `PermissionsService` (`Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/PermissionsService.swift`) with:
  - `accessibilityStatus() -> AccessibilityStatus` using `ApplicationServices` (`AXIsProcessTrusted()`).
  - `requestAccessibilityAccess() -> Bool` using `AXIsProcessTrustedWithOptions` with `kAXTrustedCheckOptionPrompt` (`true`), avoiding any force-unwraps or Swift 6 concurrency warnings (`"AXTrustedCheckOptionPrompt" as CFString` if needed for strict Swift 6 concurrency safety since `kAXTrustedCheckOptionPrompt` is a non-Sendable C global).
  - `openAccessibilitySettings()` opening `x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Accessibility` with `x-apple.preference.security?Privacy_Accessibility` fallback.
  - `openApplicationsFolder()` opening `URL(fileURLWithPath: "/Applications", isDirectory: true)`.
- **OnboardingWindowController:** Dedicated `NSWindow` controller (`Packages/MacGameBar/Sources/MacGameBarMacOS/Windowing/OnboardingWindowController.swift`) hosting `OnboardingWizardView` in a clean titled `680×560` centered window, activated cleanly via modern `NSApp.activate()` (NEVER deprecated `activateIgnoringOtherApps`). Closing the window returns cleanly to silent menu-bar `.accessory` operation.
- **Visible-Only Live Polling (1.5s):** `AgentCoordinator` runs a cancellable `Task` polling `inputMonitoringStatus()`, `accessibilityStatus()`, and `loginItemStatus()` every `1.5s` **strictly while the onboarding window is open**, cancelling immediately when closed so background idle CPU stays near zero.
- **First-Run Auto-Launch Guard:** On `coordinator.start()`, if `!settings.hasCompletedOnboarding` and environment variable `MACGAMEBAR_SKIP_ONBOARDING` is not `"1"`, invoke the onboarding presentation callback automatically. Also expose `openOnboardingWizard()`, `completeOnboarding()`, `acknowledgeMacOSConflict(_:)`, `acknowledgeSteamConflict(_:)`, `requestAccessibilityAccess()`, `openAccessibilitySettings()`, `openApplicationsFolder()`, and `checkForUpdates()` on `AgentCoordinator`.
- **Conditional Sparkle `UpdateService`:** Create `Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/UpdateService.swift` conforming to `UpdateChecking`:
  - Under `#if canImport(Sparkle)`, wraps `SPUStandardUpdaterController` cleanly for Xcode/XcodeGen Release builds.
  - Otherwise (SwiftPM CLT / ad-hoc builds without Sparkle linked), exposes `.gitHubReleasesFallback` and opens the repository's GitHub Releases page safely via `NSWorkspace.shared.open(_:)`.

- **D-03:** Guided Onboarding Wizard UI & Menu Bar / Settings Re-Run Entry Points (`MacGameBarUI`)
- **`OnboardingWizardView`:** Create `Packages/MacGameBar/Sources/MacGameBarUI/Onboarding/OnboardingWizardView.swift` (English-only `LocalizedStringKey` strings, zero `@FocusState`, zero macOS 26-only SDK APIs, clean 4-step sidebar/stepper layout):
  1. **Install Location:** Shows current `.app` path, green checkmark when in `/Applications` or `~/Applications`, or amber warning banner with "Open /Applications" button and clear drag-to-Applications instructions.
  2. **macOS Permissions (Live-Polled):** Live status rows updating every 1.5s for **Input Monitoring** (Required — "Request Access" + "Open System Settings" buttons) and **Accessibility** (Recommended — "Request Access" + "Open System Settings" buttons), plus a short privacy note explaining MacGameBar never records keyboard input.
  3. **Guide Button Conflicts:** Clear two-part interactive checklist:
     - **macOS Game Controllers:** Open System Settings → Game Controllers → Controller Shortcuts and disable the Home/Guide button shortcut (which otherwise opens the macOS Games app / Launchpad on macOS 15–27), with an "Open Game Controllers Settings" button and acknowledgment toggle.
     - **Steam Controller Chord:** In Steam → Settings → Controller, disable "Guide Button Focuses Steam" / Guide Button Chord if it conflicts, with acknowledgment toggle and reminder that MacGameBar also supports the `View + Menu` fallback chord.
  4. **Launch at Login & Ready:** `SMAppService.mainApp` Launch at Login toggle with `.requiresApproval` System Settings helper, live Xbox controller detection indicator, and "Finish Setup" CTA (marks `hasCompletedOnboarding = true` and closes the wizard to menu bar).
- **Wiring & Re-run Access:**
  - Wire `coordinator.configureOnboardingContent` inside `MacGameBarAppDelegate.applicationDidFinishLaunching` (`Packages/MacGameBar/Sources/MacGameBarUI/MacGameBarAppShell.swift`).
  - Add **"Setup Wizard..."** button in `MenuBarPopoverView.swift` and **"Re-run Setup Wizard"** + **"Check for Updates..."** buttons in `SettingsView.swift`.

- **D-04:** Open-Source Release Packaging, Sparkle, Notarized DMG, GitHub Actions & Homebrew Cask (`ONBD-02`)
- **`App/Info.plist` & `project.yml`:**
  - Add Sparkle keys (`SUFeedURL`, `SUEnableAutomaticChecks`, `SUPublicEDKey` documented placeholder) to `App/Info.plist` and verify with `plutil -lint`.
  - Update `project.yml` to declare the `Sparkle` SwiftPM package (`https://github.com/sparkle-project/Sparkle`, `from: 2.10.1`) with `embed: true` on the `MacGameBar` application target (while keeping `Packages/MacGameBar/Package.swift` zero-dependency so CLT builds on Xcode-less machines stay 100% unaffected).
- **`scripts/release-dmg.sh`:** Create a clean, POSIX/bash-linted (`bash -n`), Unix-LF release packaging script supporting:
  - `--version <semver>` (default from `App/Info.plist`), `--adhoc` (unsigned/ad-hoc OSS DMG build for local testing), `--skip-notarize`, and full production Developer ID signing (`--options runtime --timestamp`) + `xcrun notarytool submit --wait` + `xcrun stapler staple`.
  - Builds Release `arm64` binary, assembles `dist/MacGameBar.app`, verifies `codesign --verify --deep --strict --verbose=2`, builds drag-to-Applications `dist/MacGameBar-<version>-arm64.dmg` (using `create-dmg` if installed, or native `hdiutil create` with a staged `/Applications` symlink fallback so it works out of the box on stock macOS including `macmini`), writes `dist/SHA256SUMS.txt`, and generates `dist/appcast.xml` (using Sparkle `sign_update` when available and `SPARKLE_ED_KEY` is provided, or emitting a valid unsigned template with an explicit warning).
  - Empirically run `./scripts/release-dmg.sh --version 0.1.0 --adhoc --skip-notarize` LIVE on `macmini` and verify `dist/MacGameBar-0.1.0-arm64.dmg`, `dist/SHA256SUMS.txt`, and `dist/appcast.xml`!
- **`.github/workflows/release.yml` & `.github/workflows/ci.yml`:**
  - Add `.github/workflows/release.yml` triggered on `v*.*.*` tags and `workflow_dispatch` (`macos-26` runner): runs `plutil -lint`, `swift test`, XcodeGen + Release build / `scripts/release-dmg.sh`, conditionally signs/notarizes when `DEVELOPER_ID_CERT_P12` & Apple notary secrets are present (or cuts an unsigned/ad-hoc prerelease DMG cleanly otherwise), and publishes `MacGameBar-<version>-arm64.dmg`, `SHA256SUMS.txt`, and `appcast.xml` to GitHub Releases.
  - Update `.github/workflows/ci.yml` to trigger on `[main, master]` and include `scripts/release-dmg.sh` in `bash -n` plus `ruby -c packaging/homebrew/macgamebar.rb`.
- **`packaging/homebrew/macgamebar.rb`:** Valid Homebrew Cask formula (`arch arm: "arm64"`, `depends_on macos: ">= :sequoia"`, GitHub Releases DMG URL, `app "MacGameBar.app"`, `zap` stanza), syntax-verified via `ruby -c` on `macmini`.
- **Root `README.md`:** Comprehensive, clean English open-source README documenting features, requirements, Homebrew/DMG installation (including Gatekeeper ad-hoc note), first-run setup & conflict resolution, full Xbox controller button map, 3-layer Swift 6 architecture, local Mac mini dev workflow (`setup-dev-cert.sh`, `dev-run.sh`, `tcc-reset.sh`, XcodeGen), release packaging (`release-dmg.sh`), and MIT license.

### Claude's Discretion
- Exact SwiftUI visual styling, spacing, and SF Symbols inside `OnboardingWizardView` (keep crisp, readable, native macOS design language without macOS 26-only APIs).
- Exact Sparkle `appcast.xml` XML template formatting (standard RSS 2.0 + `xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle"`).
</decisions>

<canonical_refs>
## Canonical References

- `.planning/REQUIREMENTS.md` — `ONBD-01`, `ONBD-02` definitions
- `.planning/ROADMAP.md` — Phase 6 goal & success criteria
- `Packages/MacGameBar/Sources/MacGameBarCore/Protocols/AgentServiceProtocols.swift` — `PermissionsChecking` protocol
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/PermissionsService.swift` — existing Input Monitoring & Game Controllers settings service
- `Packages/MacGameBar/Sources/MacGameBarMacOS/Coordinator/AgentCoordinator.swift` — coordinator lifecycle & state
- `Packages/MacGameBar/Sources/MacGameBarUI/MacGameBarAppShell.swift` — `MacGameBarAppDelegate` & `MacGameBarRootScene`
- `Packages/MacGameBar/Sources/MacGameBarUI/MenuBarPopoverView.swift` & `SettingsView.swift` — menu bar & settings entry points
- `App/Info.plist`, `App/MacGameBar.entitlements`, `project.yml`, `scripts/dev-run.sh`, `.github/workflows/ci.yml` — existing build & signing artifacts
</canonical_refs>

<code_context>
## Existing Code Insights

- `PermissionsService` already implements `IOHIDCheckAccess`, `IOHIDRequestAccess`, `openInputMonitoringSettings()`, and `openGameControllerSettings()` in `Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/PermissionsService.swift`.
- `LoginItemService` already wraps `SMAppService.mainApp` and `SMAppService.openSystemSettingsLoginItems()` in `Packages/MacGameBar/Sources/MacGameBarMacOS/Lifecycle/LoginItemService.swift`.
- `App/Info.plist` currently passes `plutil -lint` with `LSUIElement = true`, `LSMinimumSystemVersion = 15.0`, `CFBundleIdentifier = com.macgamebar.MacGameBar`, and `NSLocalNetworkUsageDescription`.
- `scripts/dev-run.sh` already builds SwiftPM CLT arm64 binaries into `dist/MacGameBar.app` and verifies `codesign` on `macmini`.
</code_context>

<specifics>
## Specific Ideas & Non-Negotiable Constraints

- Zero `kIOHIDOptionsTypeSeizeDevice`, zero keyboard HID matching, zero `activateIgnoringOtherApps`, zero `@FocusState`, zero `NSGlassEffectView`/`.glassEffect()`, zero `print()`, zero App Sandbox (`com.apple.security.app-sandbox = false` only).
- Zero hardcoded credentials, passwords, or private signing keys anywhere in scripts, workflows, plists, or docs.
- Unix LF (`\n`) without UTF-8 BOM on every Swift, shell, Ruby, YAML, plist, and config file written from Windows.
- Live verification on `macmini` must pass: `plutil -lint`, `bash -n`, `ruby -c`, YAML validation, `swift test` (all Phase 1–6 suites, 0 warnings), `swift build --product MacGameBar` (0 warnings), `./scripts/dev-run.sh --build-only --adhoc`, `codesign --verify --verbose=2 dist/MacGameBar.app`, AND `./scripts/release-dmg.sh --version 0.1.0 --adhoc --skip-notarize`.
</specifics>

<deferred>
## Deferred Ideas

- Post-v1 French / multi-language `.xcstrings` localization (`POL-07`) — keep all v1 UI strings English `LocalizedStringKey` literals so translation is drop-in later.
- Automated submission PR to official `homebrew/homebrew-cask` tap (requires public GitHub repository with released tagged `.dmg` checksums).
</deferred>
