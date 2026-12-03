# MacGameBar

**MacGameBar** is an open-source, native Swift 6 macOS clone of the Windows Game Bar built for a 100% controller-driven, zero-keyboard / zero-mouse couch gaming experience on Apple Silicon Macs (especially Mac mini TV setups).

Pick up an Xbox controller, press the **Xbox Guide** button at any time, and seamlessly launch, switch, and quit **Xbox Cloud Gaming**, **Xbox Remote Play**, **Steam Big Picture**, or installed **Steam games** — without ever reaching for a keyboard or mouse.

---

## Key Features

- **Silent Menu-Bar Background Agent (`LSUIElement`)** — Runs unobtrusively with no Dock icon, optional Launch at Login (`SMAppService.mainApp`), live controller battery/connection diagnostics, and automatic sleep/wake Bluetooth controller re-attachment.
- **Dual-Layer Xbox Guide & Fallback Chord Capture** — Combines `GameController` (`GCController`) with passive `IOKit` HID (`IOHIDManager`) over Bluetooth 5.x (Consumer Page `0x0C` / `0x0223`) and USB-C, deduplicated across sources with a configurable fallback chord (default `View + Menu`).
- **Translucent Game Bar Overlay & 10-Foot Full-Screen Library Hub** — Activating auxiliary `NSPanel` floats cleanly above the desktop, native macOS Full-Screen Spaces, and borderless games without Space-yanking or leaking ghost inputs (`~120ms` open/close input drain guard). Press **`Y`** to expand into the TV-readable cover-art hub and **`B`** to collapse or dismiss.
- **Automatic Multi-Drive Steam Discovery & One-Press Launch** — Parses `libraryfolders.vdf`, `appmanifest_*.acf` (`StateFlags & 4`), and `localconfig.vdf` across internal and external drives, filters non-game runtimes/tools, loads local `appcache/librarycache/` box art (with CDN cache and typographic fallback), and launches Steam Big Picture or any game in one press.
- **Xbox Cloud Gaming & Remote Play (`SessionRunner`)** — Launches chromeless full-screen `xbox.com/play` and `xbox.com/remoteplay` with persistent Microsoft sign-in, defaulting to an isolated Chromium/Edge `--app --start-fullscreen --user-data-dir` runtime, with a built-in hardened `WKWebView` fallback, optional Greenlight sidecar detection, macOS Local Network Privacy diagnostics, and **Context-Aware Guide Arbitration** (short Guide opens the in-stream Xbox Dashboard; long-press Guide or `View + Menu` summons MacGameBar).
- **Unified Active Sessions & Safe Quit Protection** — Tracks running Xbox streams and Steam games (native arm64, Rosetta 2, and Wine/CrossOver), switches focus in one press, gracefully terminates with a controller-confirmed Force Quit escalation modal (defaulting to Cancel) while protecting `steam_osx` and Steam Cloud sync, and automatically returns focus to MacGameBar when a game exits.
- **Guided First-Run Onboarding Wizard** — Live-polled 4-step setup wizard guiding `/Applications` placement, Input Monitoring and Accessibility permissions, macOS & Steam Guide-button conflict cleanup, and Launch at Login.

---

## System Requirements

- **Hardware:** Apple Silicon Mac (`arm64` — M1 / M2 / M3 / M4, primary target Mac mini)
- **Operating System:** macOS 15.0 Sequoia or newer (tested live on macOS 27)
- **Controller:** Xbox Wireless Controller (One S / Series X|S / Elite 2) over Bluetooth 5.x or USB-C
- **Optional Runtimes:**
  - **Microsoft Edge**, **Google Chrome**, **Brave**, or **Chromium** (recommended default backend for Xbox Cloud Gaming & Remote Play WebRTC H.264 Mainline support; falls back automatically to built-in `WKWebView`)
  - **Steam for macOS** for local game discovery and Big Picture launching

---

## Installation

### Option 1: Homebrew Cask

Install from the included Cask formula (`packaging/homebrew/macgamebar.rb`):

```bash
brew install --cask packaging/homebrew/macgamebar.rb
```

*(Once published to a tap, install via `brew install --cask <tap>/macgamebar`.)*

### Option 2: GitHub Releases DMG

1. Download `MacGameBar-<version>-arm64.dmg` from [GitHub Releases](https://github.com/macgamebar/macgamebar/releases).
2. Verify its SHA-256 checksum against `SHA256SUMS.txt` if desired:
   ```bash
   shasum -a 256 -c SHA256SUMS.txt
   ```
3. Open the DMG and drag **MacGameBar.app** into **/Applications**.
4. Launch **MacGameBar** from `/Applications` to run the Guided First-Run Onboarding Wizard.

### Gatekeeper Note for Unsigned / Ad-Hoc Community Builds

Official Developer ID–signed and notarized releases open directly without warnings. If you install a local build or an unsigned/ad-hoc prerelease DMG, macOS Gatekeeper will quarantine the downloaded bundle until you clear the quarantine attribute:

```bash
xattr -cr /Applications/MacGameBar.app
```

---

## First-Run Setup & Guide Button Conflict Resolution

On first launch, MacGameBar opens a **4-step Guided Onboarding Wizard** (re-openable at any time from the menu-bar popover via **Setup Wizard…** or **Settings → Re-run Setup Wizard…**):

1. **Install Location:** Confirms `MacGameBar.app` is running from `/Applications` or `~/Applications` (flagging mounted DMGs, `~/Downloads`, or build folders with a one-click **Open /Applications** button).
2. **macOS Permissions (Live-Polled every 1.5s while open):**
   - **Input Monitoring (Required):** Grants passive `IOHIDManager` access to read Xbox Guide button (`0x0C` / `0x0223`) and fallback chord events globally while backgrounded. *Privacy note: MacGameBar never matches keyboard devices or records keystrokes.*
   - **Accessibility (Recommended):** Enables optional `AXUIElement` fallback for focusing or closing stubborn full-screen game windows.
3. **Guide Button Conflicts:**
   - **macOS Game Controllers:** Open **System Settings → Game Controllers → Controller Shortcuts** and disable the Home/Guide button shortcut so macOS does not hijack Guide presses for the Games app or Launchpad.
   - **Steam Controller Chord:** In **Steam → Settings → Controller**, disable **Guide Button Focuses Steam** / Guide Button Chord if it conflicts. You can always summon MacGameBar with the **`View + Menu`** fallback chord regardless.
4. **Launch at Login & Ready:** Toggle **Launch at Login** (`SMAppService.mainApp`), confirm live Xbox controller detection, and click **Finish Setup** to settle silently into the menu bar.

> **Automated / Dev Launches:** Set `MACGAMEBAR_SKIP_ONBOARDING=1` in the environment to bypass automatic first-run wizard presentation during headless or developer sessions.

---

## Xbox Controller Button Map

| Input | Context | Action |
|-------|---------|--------|
| **Xbox Guide** (Short Press) | Desktop / Steam game | Summon or dismiss MacGameBar overlay |
| **Xbox Guide** (Short Press) | Active Xbox Cloud / Remote Play stream | Pass through to in-stream **Xbox Dashboard** |
| **Xbox Guide** (Long Press, `≥ 500ms`) | Active Xbox stream or any screen | Summon or dismiss MacGameBar overlay |
| **`View + Menu`** (Fallback Chord) | Any screen (including inside Xbox streams) | Summon or dismiss MacGameBar overlay |
| **D-Pad** / **Left Stick** | Overlay / Hub / Dialogs | Spatial focus navigation (cardinal lock + key repeat) |
| **`A`** | Overlay / Hub / Dialogs | Launch game/stream, switch to active session, or confirm |
| **`B`** | Full-Screen Hub / Modal / Overlay | Close modal, collapse Hub to compact overlay, or dismiss |
| **`X`** | Active Session / Contextual item | Quit active session (graceful terminate → Force Quit modal) |
| **`Y`** | Compact Overlay / Full-Screen Hub | Toggle between compact Game Bar and 10-foot Full-Screen Hub |
| **`LB` / `RB`** | Full-Screen Library Hub | Switch library category tabs (All / Steam / Xbox / Active) |

---

## Architecture

MacGameBar follows a strict **3-layer Swift 6 architecture** inside `Packages/MacGameBar`:

| Layer | Module | Responsibilities |
|-------|--------|------------------|
| **Domain Core** | `MacGameBarCore` | 100% Foundation-only, zero-dependency, `Sendable` value types, state machines, policies, VDF/ACF Steam parsers, focus navigation engine, Guide arbitration, session lifecycle engine, and onboarding policies. Tested headlessly with Swift Testing (`21` suites, `103` tests). |
| **macOS Adapters** | `MacGameBarMacOS` | AppKit (`NSPanel`, `NSWorkspace`, `NSRunningApplication`), `GameController`, passive `IOKit` HID, `WebKit`, `Network` (LAN diagnostics), `ApplicationServices` (`AXUIElement`), `ServiceManagement` (`SMAppService.mainApp`), `CoreHaptics`, and conditional `#if canImport(Sparkle)` `UpdateService`. |
| **Couch UI** | `MacGameBarUI` | SwiftUI `@Observable` views (`CompactOverlayView`, `FullScreenHubView`, `OnboardingWizardView`, `MenuBarPopoverView`, `SettingsView`) driven deterministically by `FocusNavigationEngine` (zero `@FocusState`). |

### Dual-Build Model (XcodeGen + Zero-Dependency SwiftPM CLT)

- **`Packages/MacGameBar/Package.swift`** intentionally keeps **`dependencies: []`** so `swift test` and `./scripts/dev-run.sh` work fast and offline with Apple Command Line Tools alone (no full `Xcode.app` required on test Macs).
- **`project.yml`** (XcodeGen) generates `MacGameBar.xcodeproj` (gitignored) and links + embeds **Sparkle `2.10.1`** (`embed: true`) into Release `.app` bundles, automatically activating `SPUStandardUpdaterController` via `#if canImport(Sparkle)`.

---

## Local Apple Silicon Development Workflow

Prerequisites on macOS (Apple Silicon): Apple Command Line Tools (`swift` 6.0+), plus optional `brew install xcodegen` for generating `MacGameBar.xcodeproj`.

### 1. Create a Persistent Local Dev Certificate (One-Time)

Ad-hoc rebuilding changes the binary's `CDHash`, which causes macOS TCC to revoke **Input Monitoring** and **Accessibility** permissions on every build. Run once to create a persistent local `MacGameBarDev` certificate in your login Keychain:

```bash
./scripts/setup-dev-cert.sh
```

Follow the printed Keychain Access instructions to mark `MacGameBarDev` as **Always Trust** for Code Signing.

### 2. Run Pure-Swift Core Unit Tests

```bash
swift test --package-path Packages/MacGameBar
```

### 3. Build, Sign & Run Locally via SwiftPM CLT

```bash
# Build, assemble dist/MacGameBar.app, sign with MacGameBarDev, and launch
./scripts/dev-run.sh

# Build & verify without launching (or force ad-hoc signing for CI/headless checks)
./scripts/dev-run.sh --build-only --adhoc
./scripts/dev-run.sh --build-only --release
```

### 4. Reset Input Monitoring TCC State (Optional)

```bash
./scripts/tcc-reset.sh
```

### 5. Generate Xcode Project (Optional, with Sparkle Embedded)

```bash
xcodegen generate
open MacGameBar.xcodeproj
```

---

## Release Packaging, Signing, Notarization & Sparkle

### Local Unsigned / Ad-Hoc DMG Smoke Test

Build a Release `arm64` `.app`, drag-to-Applications `.dmg` (`create-dmg` with automatic stock `hdiutil` fallback), `SHA256SUMS.txt`, and `appcast.xml` locally without Apple Developer credentials:

```bash
./scripts/release-dmg.sh --version 0.1.0 --adhoc --skip-notarize
```

Outputs are written to `dist/` (gitignored):
- `dist/MacGameBar-0.1.0-arm64.dmg`
- `dist/SHA256SUMS.txt`
- `dist/appcast.xml`

### Production Developer ID Signing & Notarization

```bash
./scripts/release-dmg.sh \
  --version 0.1.0 \
  --sign-identity "Developer ID Application: Your Name (TEAMID)" \
  --notary-profile "macgamebar-notary" \
  --sparkle-ed-key-file /path/to/sparkle_ed25519_private_key
```

`scripts/release-dmg.sh` also accepts `MACGAMEBAR_DEVELOPER_ID`, `APPLE_ID`, `APPLE_TEAM_ID`, `APPLE_APP_PASSWORD`, and `SPARKLE_ED_KEY` via environment variables (never store credentials or private keys in git).

### Configuring Sparkle EdDSA Auto-Updates

1. Generate a Sparkle EdDSA keypair using Sparkle's `generate_keys` tool (bundled in the Sparkle release archive).
2. Replace `REPLACE_WITH_SPARKLE_PUBLIC_ED25519_KEY` under `SUPublicEDKey` in `App/Info.plist` with your **public** Ed25519 key (safe to commit).
3. Store the **private** Ed25519 key exclusively in your local Keychain or as the `SPARKLE_ED_KEY` GitHub Actions secret — never commit private keys.

### GitHub Actions Release Workflow Secrets

`.github/workflows/release.yml` runs on `v*.*.*` tags and `workflow_dispatch` on `macos-26`. If signing secrets are absent, it cleanly falls back to an ad-hoc prerelease DMG. For signed & notarized production releases, configure these repository secrets:

| Secret | Purpose |
|--------|---------|
| `DEVELOPER_ID_CERT_P12` | Base64-encoded Developer ID Application `.p12` certificate |
| `DEVELOPER_ID_CERT_PASSWORD` | Passphrase for the `.p12` certificate |
| `DEVELOPER_ID_IDENTITY` | Common Name of the signing identity (e.g., `Developer ID Application: ...`) |
| `APPLE_ID` | Apple ID email for `xcrun notarytool` |
| `APPLE_TEAM_ID` | 10-character Apple Developer Team ID |
| `APPLE_APP_PASSWORD` | App-specific password for `xcrun notarytool` |
| `SPARKLE_ED_KEY` | Sparkle EdDSA private key for signing `appcast.xml` enclosures |

---

## License

MacGameBar is open-source software released under the [MIT License](LICENSE).
