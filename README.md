<div align="center">

<img src="Packages/MacGameBar/Sources/MacGameBarUI/Resources/MacGameBarLogo.png" alt="MacGameBar Logo" width="128" />

# MacGameBar

<p><strong>Missing the Windows Game Bar on your Mac? A native Swift 6 Xbox controller launcher &amp; Game Bar overlay for macOS Apple Silicon.</strong></p>

**MacGameBar** is an open-source, native Swift 6 **Windows Game Bar alternative for macOS** built for a **100% controller-driven, zero-keyboard / zero-mouse** living-room TV &amp; Mac mini gaming experience.

Pick up your Xbox controller, press the **Xbox Guide** button (or **`LB + RB + View + Menu`** in-game), and summon a translucent Game Bar floating right over your display — launch, switch, and quit **Xbox Cloud Gaming (xCloud)**, **Xbox Remote Play**, **Steam Big Picture**, or installed **Steam games** with live stream screenshot previews, native CoreAudio switching, and Do Not Disturb in Games.

[![Latest Release](https://img.shields.io/github/v/release/CatFoxVoyager/MacGameBar?style=flat-square&color=22A85B&label=Release)](https://github.com/CatFoxVoyager/MacGameBar/releases/latest)
[![CI/CD](https://img.shields.io/github/actions/workflow/status/CatFoxVoyager/MacGameBar/ci-cd.yml?style=flat-square&label=CI%2FCD)](https://github.com/CatFoxVoyager/MacGameBar/actions/workflows/ci-cd.yml)
[![Platform](https://img.shields.io/badge/macOS-15%2B%20Apple%20Silicon-141416?style=flat-square&logo=apple&logoColor=white)](https://github.com/CatFoxVoyager/MacGameBar)
[![Swift](https://img.shields.io/badge/Swift-6.0%2B-F05138?style=flat-square&logo=swift&logoColor=white)](Packages/MacGameBar/Package.swift)
[![License](https://img.shields.io/badge/License-MIT-blue?style=flat-square)](LICENSE)

</div>

---

## Screenshots & Visual Tour

### Ultra-Compact Floating Bar *(Windows Game Bar Style)*
Press the **Xbox Guide** button outside a game (or **`LB + RB + View + Menu`** during a game) to summon a slim floating strip anchored at the top of your display — keeping **over 85% of your game visible** while giving you instant one-press access to active sessions, Xbox Cloud, Remote Play, Steam, your latest game, audio status, settings (`⚙`), battery level, and clock. The menu bar popover automatically closes the moment you enter the bar, dashboard, hub, or settings.

![MacGameBar Ultra-Compact Floating Bar](docs/screenshots/00-ultra-compact-bar.png)

### Compact Dashboard *(Press `Y` to expand)*
Press **`Y`** from the floating strip to expand into the **Obsidian Console** dashboard with live Active Sessions (`Switch` / `Quit`), Quick Launch shortcuts, and a unified **Continue Playing** shelf merging Steam and Xbox Play.

![MacGameBar Compact Dashboard](docs/screenshots/01-compact-overlay.png)

### 10-Foot Full-Screen Library Hub *(Press `Y` again)*
Press **`Y`** again to expand smoothly into the TV-readable cover-art grid (5 columns in Desktop Mode, 4 larger columns in **TV Mode**) with **`LB` / `RB`** category tabs (*Continue Playing*, *Steam Library*, *Xbox Play*, *Active Sessions*, *Settings*) — zero macOS Space switching.

![MacGameBar Full-Screen Library Hub](docs/screenshots/02-fullscreen-hub.png)

### TV Mode (10-Foot Living-Room UI) & In-Overlay Controller Settings
Toggle **TV Mode** right from the controller to scale all three overlay tiers for 2–3m couch readability — plus switch macOS audio output devices, control system volume (`-5%` / `Mute` / `+5%`), change Xbox backends, and manage MacGameBar from the Hub's **Settings** tab without ever touching a mouse.

![MacGameBar TV Mode Floating Strip](docs/screenshots/05-tv-mode-strip.png)

![MacGameBar TV Mode In-Overlay Settings & Audio](docs/screenshots/06-tv-mode-settings.png)

### Guided First-Run Onboarding & Silent Menu Bar Agent
A live-polled 4-step Setup Wizard walks through `/Applications` placement, macOS Input Monitoring & Accessibility permissions, Game Controllers / Steam Guide-button conflicts, and Launch at Login — then stays quietly tucked into your menu bar (`LSUIElement`).

<p align="center">
  <img src="docs/screenshots/03-onboarding-wizard.png" alt="MacGameBar Setup Wizard" width="62%" />
  <img src="docs/screenshots/04-menubar-popover.png" alt="MacGameBar Menu Bar Popover" width="34%" />
</p>

---

## Why MacGameBar?

Windows gamers have **Xbox Game Bar** (`Win + G` / Xbox Guide button) to manage sessions, check controller battery, and jump between games from the couch. On macOS — especially when hooking a Mac mini up to a living-room TV — pressing the Xbox Guide button does nothing useful (or launches the macOS Games app / Launchpad), leaving you stranded with a mouse and keyboard.

**MacGameBar fixes that natively:**

- **3-Tier Controller-First Overlay (`Y` / `B`) + 10-Foot TV Mode** — Starts as a sleek Windows-style **Ultra-Compact Floating Bar**, expands via **`Y`** into the **Compact Dashboard**, and expands again into the **10-Foot Full-Screen Library Hub** (with a dedicated **TV Mode** scaling typography, 4-column cover art, and focus rings for living-room viewing at 2–3 meters). Floats cleanly over native macOS Full-Screen Spaces and borderless Metal games via an auxiliary `NSPanel` with a `120ms` open/close input drain guard.
- **In-Overlay Controller Settings & macOS Audio Controls** — Switch macOS audio output devices (HDMI TV, AirPods, Bluetooth headsets, speakers), adjust volume (`-5%` / `Mute` / `+5%`) via native CoreAudio, toggle TV Mode, switch Xbox backends, rescan Steam, or safely quit MacGameBar — all from the Hub's **`Settings`** tab without touching a mouse.
- **Dual-Layer Xbox Guide & Moonlight-Style In-Game Combo** — Combines Apple's `GameController` (`GCController`) with passive `IOKit` HID (`IOHIDManager`) over Bluetooth 5.x (Consumer Page `0x0C` / `0x0223`) and USB-C, deduplicated across sources. Outside of games, the **Xbox Guide** button opens MacGameBar directly; inside any active game (Xbox Cloud, Remote Play, or Steam), Guide passes through to the game / Xbox Dashboard while holding **`LB + RB + View + Menu`** (Moonlight-style combo, customizable in Settings) summons MacGameBar.
- **Automatic Multi-Drive Steam Discovery** — Pure-Swift VDF/ACF parser reads `libraryfolders.vdf`, `appmanifest_*.acf` (`StateFlags & 4`), and `localconfig.vdf` across internal and external drives, filters out non-game tools/runtimes, loads local `librarycache/` cover art (with CDN caching and matte architectural fallback), and launches Steam Big Picture or any title in one press.
- **Xbox Cloud Gaming (xCloud) & Remote Play with Live Previews** — Launches true edge-to-edge full-screen `xbox.com/play` and `xbox.com/remoteplay` inside the built-in **WebKit** container by default (hiding both the macOS Menu Bar and Dock, with persistent Microsoft sign-in & cookie vault across restarts), displays **live in-game screenshot previews** inside your Dashboard, Hub, and Active Sessions cards with zero Screen Recording permissions, and offers optional **Chromium/Edge** (`--app --start-fullscreen --user-data-dir`) and **Greenlight** backends in Settings.
- **Do Not Disturb in Games & Safe Quit Protection** — Tracks running Xbox streams and Steam games (native arm64, Rosetta 2, and Wine/CrossOver), optionally triggers Apple Shortcuts / macOS Gaming Focus while in a game to mute notification banners, switches focus in one press, gracefully terminates with a focus-trapped Force Quit escalation modal (defaulting to Cancel) while never killing `steam_osx`, and automatically returns focus to MacGameBar when a game exits.
- **Lightweight Native Background Agent** — Zero Electron, zero Chromium bundling, zero App Sandbox hacks. Pure Swift 6 + SwiftUI + AppKit (`LSUIElement`), ~2 MB app bundle, optional Launch at Login (`SMAppService.mainApp`), and automatic Bluetooth sleep/wake recovery.

---

## System Requirements

- **Hardware:** Apple Silicon Mac (`arm64` — M1 / M2 / M3 / M4, primary target Mac mini)
- **Operating System:** macOS 15.0 Sequoia or newer (tested live on macOS 27)
- **Controller:** Xbox Wireless Controller (One S / Series X|S / Elite 2) over Bluetooth 5.x or USB-C
- **Optional Runtimes:**
  - **Microsoft Edge**, **Google Chrome**, **Brave**, or **Chromium** *(optional — built-in `WKWebView` is used by default for zero-dependency full-screen Xbox Cloud Gaming & Remote Play; Chromium/Edge is selectable in Settings for WebRTC H.264 Mainline support)*
  - **Steam for macOS** for local game discovery and Big Picture launching

---

## Installation

### Option 1: GitHub Releases DMG

1. Download `MacGameBar-<version>-arm64.dmg` from [GitHub Releases](https://github.com/CatFoxVoyager/MacGameBar/releases).
2. *(Optional)* Verify its SHA-256 checksum against `SHA256SUMS.txt`:
   ```bash
   shasum -a 256 -c SHA256SUMS.txt
   ```
3. Open the DMG and drag **MacGameBar.app** into **/Applications**.
4. Launch **MacGameBar** from `/Applications` to run the Guided First-Run Setup Wizard.

### Option 2: Homebrew Cask

Install using the included Cask formula (`packaging/homebrew/macgamebar.rb`):

```bash
brew install --cask packaging/homebrew/macgamebar.rb
```

### Gatekeeper Note for Unsigned / Ad-Hoc Community Builds

Official Developer ID–signed and notarized releases open directly without warnings. If you install a local build or an unsigned/ad-hoc prerelease DMG, clear macOS Gatekeeper quarantine once:

```bash
xattr -cr /Applications/MacGameBar.app
```

---

## First-Run Setup & Guide Button Conflicts

On first launch, MacGameBar opens a **4-step Guided Setup Wizard** (re-openable at any time via **Menu Bar → Setup Wizard…** or **Settings → Re-run Setup Wizard…**):

1. **Install Location:** Confirms `MacGameBar.app` is installed in `/Applications` or `~/Applications`.
2. **macOS Permissions (Live-Polled every 1.5s while open):**
   - **Input Monitoring (Required):** Grants passive `IOHIDManager` access to read Xbox Guide button (`0x0C` / `0x0223`) events globally while backgrounded. *Privacy note: MacGameBar never matches keyboard devices or records keystrokes.*
   - **Accessibility (Recommended):** Enables optional `AXUIElement` fallback for focusing or closing stubborn full-screen game windows.
3. **Guide Button Conflicts:**
   - **macOS Game Controllers:** Open **System Settings → Game Controllers → Controller Shortcuts** and disable the Home/Guide button shortcut so macOS does not hijack Guide presses for the Games app or Launchpad.
   - **Steam Controller Chord:** In **Steam → Settings → Controller**, disable **Guide Button Focuses Steam** / Guide Button Chord if it conflicts. You can always summon MacGameBar with **`LB + RB + View + Menu`** regardless.
4. **Launch at Login & Ready:** Toggle **Launch at Login** (`SMAppService.mainApp`), verify controller detection, and click **Finish Setup**.

> **Headless / Dev Launches:** Set `MACGAMEBAR_SKIP_ONBOARDING=1` to skip automatic first-run wizard presentation.

---

## Xbox Controller Button Map

| Input | Context | Action |
|-------|---------|--------|
| **Xbox Guide** | Desktop / No active game | Summon MacGameBar overlay immediately |
| **Xbox Guide** | Active game (Xbox Cloud, Remote Play, or Steam) | Pass through to the game / in-stream **Xbox Dashboard** |
| **Xbox Guide** | Overlay visible | Dismiss MacGameBar overlay |
| **`LB + RB + View + Menu`** *(Moonlight Combo)* | Any screen (including inside games & Xbox streams) | Summon or dismiss MacGameBar overlay *(customizable in Settings)* |
| **D-Pad** / **Left Stick** | Overlay / Hub / Dialogs | Spatial focus navigation (cardinal lock + key repeat) |
| **`A`** | Overlay / Hub / Dialogs | Launch game/stream, switch to active session, toggle setting, or confirm |
| **`B`** | Hub / Dashboard / Ultra-Compact / Modal | Close modal, step back (`Hub → Dashboard → Ultra-Compact`), or dismiss |
| **`X`** | Active Session / Contextual item | Quit active session (graceful → Force Quit modal) or secondary action |
| **`Y`** | Any visible overlay | Cycle presentation (`Ultra-Compact Bar → Compact Dashboard → Full-Screen Hub`) |
| **`LB` / `RB`** | Compact Dashboard / Full-Screen Hub | Switch sections or library tabs (*Continue Playing*, *Steam*, *Xbox*, *Active*, *Settings*) |

---

## Architecture

MacGameBar uses a strict **3-layer Swift 6 architecture** inside `Packages/MacGameBar`:

| Layer | Module | Responsibilities |
|-------|--------|------------------|
| **Domain Core** | `MacGameBarCore` | 100% Foundation-only, zero-dependency, `Sendable` value types, state machines, policies, VDF/ACF Steam parsers, focus navigation engine, Guide arbitration, session lifecycle engine, system audio & gaming focus models, and onboarding policies. Tested headlessly with Swift Testing (**23 suites, 111 tests**). |
| **macOS Adapters** | `MacGameBarMacOS` | AppKit (`NSPanel`, `NSWorkspace`, `NSRunningApplication`), `GameController`, passive `IOKit` HID, `WebKit` (true full-screen + persistent cookie vault), `CoreAudio` (`SystemAudioService`), `Network` (LAN diagnostics), `ApplicationServices` (`AXUIElement`), `ServiceManagement` (`SMAppService.mainApp`), `CoreHaptics`, and conditional `#if canImport(Sparkle)` `UpdateService`. |
| **Couch UI** | `MacGameBarUI` | Obsidian Console design system (`DesignTokens`, `DesignMetrics`, `MacGameBarLogoView`, `CouchFocusRingModifier`) and SwiftUI `@Observable` views (`UltraCompactBarView`, `CompactOverlayView`, `FullScreenHubView`, `OverlaySettingsView`, `OnboardingWizardView`, `MenuBarPopoverView`, `SettingsView`) driven deterministically by `FocusNavigationEngine` (zero `@FocusState`). |

### Dual-Build Model (XcodeGen + Zero-Dependency SwiftPM CLT)

- **`Packages/MacGameBar/Package.swift`** intentionally keeps **`dependencies: []`** so `swift test` and `./scripts/dev-run.sh` work fast and offline with Apple Command Line Tools alone (no full `Xcode.app` required).
- **`project.yml`** (XcodeGen) generates `MacGameBar.xcodeproj` (gitignored) and links **Sparkle `2.10.1`** (automatically embedded as an XCFramework by Xcode) into Release `.app` bundles, activating `SPUStandardUpdaterController` via `#if canImport(Sparkle)`.

---

## Local Apple Silicon Development Workflow

Prerequisites on macOS (Apple Silicon): Apple Command Line Tools (`swift` 6.0+), plus optional `brew install xcodegen`.

### 1. Create a Persistent Local Dev Certificate *(One-Time)*

Ad-hoc signing (`-`) changes the Mach-O CDHash on every rebuild, causing macOS TCC to reset Input Monitoring permissions. Create a persistent local certificate once:

```bash
./scripts/setup-dev-cert.sh
```

### 2. Run Unit Tests

```bash
swift test --package-path Packages/MacGameBar
```

### 3. Build, Sign & Launch Locally

```bash
./scripts/dev-run.sh
```

Useful flags:
- `./scripts/dev-run.sh --build-only --adhoc` — headless CI-style bundle assembly and `codesign --verify`
- `./scripts/dev-run.sh --release` — build an optimized arm64 Release bundle
- `./scripts/tcc-reset.sh` — reset macOS Input Monitoring TCC entry when testing first-run onboarding

### 4. Generate Xcode Project *(Optional)*

```bash
brew install xcodegen
xcodegen generate
open MacGameBar.xcodeproj
```

---

## Release Packaging & Notarization

Maintainers can build a Release `arm64` `.app`, drag-to-Applications `.dmg`, `SHA256SUMS.txt`, and Sparkle `appcast.xml` via `scripts/release-dmg.sh`:

```bash
# Local DMG signed with your persistent local certificate (preserves macOS TCC permissions across rebuilds)
./scripts/release-dmg.sh --version 0.3.1 --local-sign

# Local ad-hoc DMG smoke test (no certificate or Apple Developer account required)
./scripts/release-dmg.sh --version 0.3.1 --adhoc --skip-notarize

# Production signed + notarized release
export MACGAMEBAR_DEVELOPER_ID="Developer ID Application: Your Name (TEAMID)"
export MACGAMEBAR_NOTARY_PROFILE="MacGameBarNotary"
./scripts/release-dmg.sh --version 0.3.1 --github-repo CatFoxVoyager/MacGameBar
```

> **Security Note:** Never commit local signing keychains, `.p12` certificates, or private keys to Git. `--local-sign` reads strictly from your local machine (`~/.config/macgamebar/local-dev-signing/` or your macOS Keychain).

A single unified GitHub Actions workflow ([.github/workflows/ci-cd.yml](.github/workflows/ci-cd.yml), 1 `macos-26` runner) handles everything:

- **On `push` / PR:** runs `./scripts/verify-repo.sh` (plist/entitlements lint, shell/ruby/YAML lint, version-sync check, static architecture & secret guardrails), all Swift Testing unit tests, SwiftPM CLT bundle verification, and XcodeGen `.app` build.
- **On manual dispatch (1-click version bump + release):**
  ```bash
  gh workflow run ci-cd.yml -f bump=patch -f publish_as_latest=true
  ```
  Automatically verifies the repo, bumps `App/Info.plist`, `project.yml`, `packaging/homebrew/macgamebar.rb`, and `README.md`, builds & verifies the Release DMG + `SHA256SUMS.txt` + `appcast.xml`, commits & tags `vX.Y.Z`, and publishes the GitHub Release.
- **On manual `vX.Y.Z` tag push:** verifies, builds, packages, and publishes the GitHub Release directly.

---

## Contributing & Security

- **Contributing:** Pull requests, bug reports, and TV/controller UX ideas are welcome — see [CONTRIBUTING.md](CONTRIBUTING.md) and our [Code of Conduct](CODE_OF_CONDUCT.md).
- **Privacy & Security:** MacGameBar uses strictly passive HID observation (zero keyboard matching, zero device seizing) and local-only cookie storage — read [SECURITY.md](SECURITY.md) for full details and private vulnerability reporting.

---

## License

MacGameBar is released under the [MIT License](LICENSE).
