# Stack Research

**Domain:** Native macOS controller-driven Game Bar overlay, Xbox Cloud/Remote Play host, and Steam launcher (Apple Silicon, macOS 15–27+)
**Researched:** 2026-12-03
**Confidence:** MEDIUM-HIGH (combined primary vendor docs, official Apple API docs, verified GitHub releases; macOS 27 on-device HID/overlay behavior marked LOW until verified on M3 Mac mini)

> **Confidence & Source-Class Convention:** Every technology, capability, and version claim below pairs its confidence tier with an explicit source-class note (per the project research standard). Where the automated provider classifier scores `websearch` as `LOW`/`MEDIUM`, primary-source vendor/official-docs fetches are explicitly noted alongside hardware-verification gaps.

---

## Executive Recommendation

Build **MacGameBar** as a **100% native macOS application in Swift 6 + SwiftUI + AppKit (`NSPanel`)**, targeting **Apple Silicon (`arm64`)** and **macOS 15.0+ (Sequoia, 26 Tahoe, 27 Golden Gate)**, structured as a **pure SwiftPM core library (`MacGameBarCore`) wrapped by an XcodeGen-generated `.app` bundle** for clean Windows-authored development and GitHub Actions macOS CI builds.

The five load-bearing stack decisions are:
1. **UI & Overlay Shell:** Native **Swift 6 + SwiftUI + AppKit `NSPanel`** (with `#available(macOS 26, *)` `NSGlassEffectView` / `.glassEffect()` and macOS 15 `NSVisualEffectView` fallback) — beats Electron and Tauri v2 decisively on full-screen Spaces overlay reliability, ~15–25 MB idle memory as an always-running `LSUIElement` login agent, and zero-FFI access to Apple frameworks. **Confidence:** `HIGH (official Apple docs + verified multi-source macOS benchmarks)`
2. **Controller & Guide Button Engine:** **Dual-layer `GameController` (`GCController`) + `IOKit.hid` (`IOHIDManager`)** — `GCController` handles normalized controller UI navigation & haptics, while `IOHIDManager` monitors raw USB/BLE Consumer Page (`0x0C` / `0x0223` AC Home) + Gamepad Page (`0x01` / `0x05`) for background Guide-button capture and chorded fallbacks (`View + Menu`) when macOS Games/Launchpad or Steam Input intercepts Guide. **Confidence:** `MEDIUM (official Apple developer docs + HID/community verification; exact macOS 27 Guide preemption behavior LOW — requires M3 hardware check)`
3. **Xbox Cloud Gaming & Remote Play:** **Dedicated Full-Screen AppKit `WKWebView` Streaming Container** targeting Microsoft's official unified web endpoints (`https://www.xbox.com/play` and `https://www.xbox.com/remoteplay`) with desktop Safari User-Agent override, `isElementFullscreenEnabled = true`, forced `firstResponder` for `navigator.getGamepads()`, persistent auth cookies, and optional MIT-licensed **Better xCloud (`WKUserScript`)** injection — behind a pluggable `StreamingBackend` protocol so Chromium app-mode or native Metal/WebRTC (`iGreenLight`-style) can be added later without locking v1 to brittle reverse-engineered Xbox protocols. **Confidence:** `MEDIUM (official Xbox support docs + WebKit/Better xCloud primary docs; WKWebView gamepad-only zero-click UX needs on-device validation)`
4. **Steam Integration & Session Control:** **Pure-Swift VDF/ACF parser** (~150 LOC, zero dependencies) reading `libraryfolders.vdf`, `appmanifest_*.acf`, `localconfig.vdf`, and `appcache/librarycache/` + **`steam://` URLs** + **`NSWorkspace` / `NSRunningApplication`** (+ optional **`AXUIElement`** for stubborn fullscreen window focus/close). **Confidence:** `HIGH (official Apple AppKit docs + verified Steam macOS directory layout)`
5. **Build, Updates & Distribution:** **SwiftPM (`MacGameBarCore`) + XcodeGen `2.49.x` + Swift Testing + GitHub Actions (`macos-26` / `xcode-27`) + Sparkle `2.10.1` + `SMAppService.mainApp` + `create-dmg` + Developer ID / `notarytool` + Homebrew Cask** (non-sandboxed, Hardened Runtime). **Confidence:** `HIGH (verified GitHub releases + GitHub Actions runner-images docs + Apple notarization docs)`

---

## Recommended Stack

### Core Technologies

| Technology | Version | Purpose | Why Recommended | Confidence & Source Class |
|------------|---------|---------|-----------------|---------------------------|
| **Swift** | **6.0 – 6.4** (`swift-tools-version: 6.0` floor, Xcode 26/27 compatible) | Core language across domain logic, UI, and OS bridges | Strict concurrency (`@MainActor`, `Sendable`) prevents data races between background HID/IOKit callbacks and AppKit/SwiftUI UI updates; zero runtime overhead for an always-on agent. | `HIGH (official Apple release docs + GitHub Actions toolchain manifests)` |
| **AppKit (`NSPanel`, `NSWorkspace`, `NSRunningApplication`)** | macOS 15.0+ SDK (compiled with Xcode 26/27 SDK) | Floating overlay window above fullscreen games, menu-bar lifecycle, app focus/switching/termination | Standard SwiftUI `Window` scenes cannot float above native macOS Full-Screen Spaces without pulling the game out of fullscreen. Only `NSPanel` with `.nonactivatingPanel`, `.canJoinAllSpaces`, `.fullScreenAuxiliary`, and elevated `level` (`.floating` / `.screenSaver`) solves this cleanly. | `HIGH (official Apple AppKit docs + multiple verified macOS overlay implementations)` |
| **SwiftUI (`@Observable`, `MenuBarExtra`)** | macOS 15.0+ (adaptive Liquid Glass on macOS 26+) | Declarative HUD overlay, expandable full-screen library hub, menu-bar status popover, onboarding wizard | Rapidly builds crisp couch-readable 10-foot UI with smooth spring transitions and `NSGlassEffectView` / `.glassEffect()` on macOS 26–27 (falling back to `.ultraThinMaterial` / `NSVisualEffectView` on macOS 15). Embed inside `NSPanel` via `NSHostingView` with `sizingOptions = []`. | `HIGH (official Apple SwiftUI docs + verified macOS 26 Tahoe compatibility guides)` |
| **GameController (`GCController`)** | Apple SDK (macOS 15.0+) | Normalized Xbox controller input (D-pad, sticks, A/B/X/Y, bumpers, triggers), haptics, `buttonHome` observation | Apple's first-party controller abstraction works across Bluetooth & USB Xbox One S / Series X\|S / Elite 2 without requiring TCC Input Monitoring permissions. Supports `GCController.shouldMonitorBackgroundEvents = true` and `buttonHome?.preferredSystemGestureState = .disabled`. | `HIGH (official Apple developer.apple.com API documentation)` |
| **IOKit HID (`IOHIDManager`)** | Apple SDK (macOS 15.0+) | Background Xbox Guide button (`0x0C` / `0x0223` AC Home) + global fallback chord capture (`View + Menu`) | Pure `LSUIElement` menu-bar agents miss `GCController` events when backgrounded or when macOS Games/Launchpad claims `buttonHome`. `IOHIDManager` matching both Gamepad (`0x01`/`0x05`) and Consumer (`0x0C`) usage pages catches raw presses globally once Input Monitoring (`kTCCServiceListenEvent`) is granted. | `MEDIUM (Apple IOKit docs + SDL3/community macOS HID findings; macOS 27 interception behavior LOW until hardware tested)` |
| **WebKit (`WKWebView`, `WKUserScript`)** | Apple SDK (macOS 15.0+) | Native full-screen streaming container for Xbox Cloud Gaming (`xbox.com/play`) and Xbox Remote Play (`xbox.com/remoteplay`) | Microsoft officially supports both xCloud and Remote Play in Safari/WebKit on macOS 14.1.2+. Embedding `WKWebView` directly inside a MacGameBar full-screen window keeps bundle size tiny (<15 MB), persists Microsoft login cookies, supports WebRTC hardware H.264 decoding, and lets MacGameBar's overlay & controller lifecycle cleanly control/exit the stream. | `MEDIUM (official Xbox Support Safari docs + WebKit Gamepad API docs; Mainline codec limitation documented below)` |
| **ServiceManagement (`SMAppService.mainApp`)** | Apple SDK (macOS 13.0+) | Auto-launch at macOS login | Apple's modern single-call replacement for legacy login-item helper targets and deprecated `SMLoginItemSetEnabled`. Handles `.requiresApproval` state with `SMAppService.openSystemSettingsLoginItems()`. | `HIGH (official Apple ServiceManagement docs)` |
| **ApplicationServices (`AXUIElement`)** | Apple SDK (macOS 15.0+) | Optional fallback for stubborn fullscreen window raising/closing (e.g., Steam Big Picture) | When `NSRunningApplication.activate()` / `terminate()` isn't enough for full-screen game windows, Accessibility APIs allow querying window hierarchy and closing/focusing cleanly. Must degrade gracefully if user has not granted Accessibility permission. | `HIGH (official Apple Accessibility docs)` |

### Supporting Libraries

Keep third-party dependencies minimal (open-source, MIT/BSD, SwiftPM-native) to avoid supply-chain fragility and CI breakage from Windows authoring.

| Library | Version | Purpose | When to Use | Confidence & Source Class |
|---------|---------|---------|-------------|---------------------------|
| **Sparkle** (`sparkle-project/Sparkle`) | `2.10.1` (stable; `2.11.0-beta.1` preview) | Self-updating macOS appcasts with EdDSA signature verification | Always in Release builds distributed via DMG / GitHub Releases. Disable in Debug/ad-hoc builds. Requires `Embed & Sign` in XcodeGen target. | `HIGH (verified github.com/sparkle-project/Sparkle releases)` |
| **Better xCloud** (`redphx/better-xcloud`, `better-xcloud.user.js`) | Latest pinned MIT release (loaded/bundled as optional `WKUserScript`) | Enhances `xbox.com/play` and `xbox.com/remoteplay` inside `WKWebView` (1080p toggle, bitrate/region control, streamlined Remote Play picker, reduced web chrome) | Opt-in toggle (enabled by default or user-selectable) inside `WebKitXboxBackend`. Keep clean vanilla `xbox.com` fallback in case Microsoft DOM changes break the userscript. | `MEDIUM (primary Better xCloud docs + GitHub repo; injection timing in WKWebView requires hardware testing)` |
| **Swift Testing** (`Testing`, Apple toolchain) | Bundled with Xcode 16.4+ / 26+ / 27+ | Unit tests for VDF/ACF parser, gamepad navigation reducer, focus grid, session state machine | Default test framework for `MacGameBarCore` (`swift test`) — faster, cleaner macro syntax (`@Test`, `#expect`), better parameterized tests than legacy `XCTest`. | `HIGH (official Apple Xcode 16+/26+ toolchain)` |
| **OSLog (`os.Logger`)** | Apple SDK (built-in) | Structured zero-overhead diagnostic logging | Always — replaces `print()` and third-party loggers (`CocoaLumberjack`/`swift-log`); exportable via `OSLogStore` for GitHub issue bug reports. | `HIGH (official Apple Foundation/os docs)` |

> **Intentionally Zero External Dependencies for:**
> - **Steam VDF/ACF parsing:** Write a ~150-line pure-Swift recursive-descent KeyValues parser inside `MacGameBarCore` with fixture unit tests. Existing Swift VDF packages on GitHub are small, rarely maintained, and pre-Swift 6 concurrency.
> - **Gamepad UI navigation:** Write a dedicated `@MainActor @Observable` `ControllerNavigationEngine` in `MacGameBarCore` rather than importing an unmaintained SwiftUI gamepad wrapper.
> - **Login item:** Use `SMAppService.mainApp` directly instead of `LaunchAtLogin-Modern` (only needed if supporting macOS <13).

### Development, Build & CI Tools

| Tool | Version / Runner | Purpose | Notes | Confidence & Source Class |
|------|------------------|---------|-------|---------------------------|
| **XcodeGen** (`yonaskolb/XcodeGen`) | `2.49.x` (`brew install xcodegen`) | Generates `MacGameBar.xcodeproj` deterministically from `project.yml` | **Critical for Windows-authored development:** edit `project.yml` and `.swift` files cleanly on Windows without ever committing fragile `.pbxproj` files. CI and Mac contributors run `xcodegen generate`. | `HIGH (verified GitHub releases + jdx/mise registry)` |
| **Swift Package Manager (SwiftPM)** | Bundled with Swift 6 | Hosts `Packages/MacGameBarCore` local package + resolves Sparkle | Enables fast headless `swift test` runs on CI without launching Xcode UI, while XcodeGen links `MacGameBarCore` into the `.app` target. | `HIGH (official Swift toolchain docs)` |
| **GitHub Actions macOS Runners** | **`macos-26`** (Xcode 26.x / Swift 6.1–6.2+) and **`xcode-27`** (macOS 27 / Xcode 27 / Swift 6.4); optional **`macos-15`** (Xcode 16.4) | Continuous compilation, `swift test`, `.app` archive, DMG packaging, and notarized releases on Apple Silicon (`arm64`) | Use `macos-26` or `xcode-27` as primary CI runner because compiling `#available(macOS 26, *)` `NSGlassEffectView` / `.glassEffect()` requires Xcode 26+ SDK. | `HIGH (verified GitHub Actions runner-images docs + GitHub blog)` |
| **SwiftLint / `swift-format`** | Apple `swift-format` (bundled in Xcode 16+/26+) | Automated style & Swift 6 hygiene in CI | Run `swift format lint` in GitHub Actions to keep Windows-authored Swift edits clean and idiomatic. | `MEDIUM (Apple Swift toolchain docs)` |
| **`create-dmg`** | Latest Homebrew (`brew install create-dmg`) | Produces polished drag-to-Applications `.dmg` installers in GitHub Actions | Pairs cleanly with `codesign --options runtime --timestamp`, `xcrun notarytool submit --wait`, and `xcrun stapler staple`. | `HIGH (verified GitHub Actions notarization workflows)` |
| **Homebrew Cask** | Custom tap (`homebrew-tap`) → `homebrew/cask` | One-command open-source macOS install (`brew install --cask macgamebar`) | Standard distribution channel for open-source macOS utilities alongside GitHub Releases `.dmg`. | `HIGH (standard macOS OSS ecosystem)` |

---

## Installation & Project Bootstrap

Because the repo is authored from Windows and built/tested on macOS (local M3 Mac mini + GitHub Actions), bootstrap relies on `Package.swift` + `project.yml` + `brew` on macOS:

```bash
# macOS local dev & GitHub Actions CI tools
brew install xcodegen create-dmg

# Generate Xcode project from committed project.yml (never commit .xcodeproj)
xcodegen generate

# Run headless core unit tests (VDF parser, gamepad reducer, session manager)
swift test --package-path Packages/MacGameBarCore

# Build Apple Silicon app bundle (unsigned/ad-hoc for PR CI & local M3 testing)
xcodebuild -project MacGameBar.xcodeproj \
  -scheme MacGameBar \
  -configuration Debug \
  -arch arm64 \
  CODE_SIGN_IDENTITY="-" \
  CODE_SIGNING_REQUIRED=NO \
  build
```

**Core `project.yml` Package Dependency (Sparkle 2 + local core):**
```yaml
packages:
  MacGameBarCore:
    path: Packages/MacGameBarCore
  Sparkle:
    url: https://github.com/sparkle-project/Sparkle
    from: 2.10.1
```

**Required `Info.plist` & Entitlements Baseline:**
- `Info.plist`: `LSUIElement = true` (menu-bar background agent; hides Dock icon until user wants it or permanently agent-mode).
- `MacGameBar.entitlements`:
  - `com.apple.security.app-sandbox = false` (required for reading Steam libraries, `IOHIDManager` global HID, `NSRunningApplication`, and `AXUIElement`)
  - Hardened Runtime enabled via Xcode build setting `ENABLE_HARDENED_RUNTIME = YES` (mandatory for Apple `notarytool` notarization; add `com.apple.security.cs.allow-jit` only if needed by any future JS runtime — `WKWebView` runs JIT in its own Apple-signed XPC process, so the host app does NOT need `allow-jit`).

---

## Alternatives Considered

| Category | Recommended | Alternative | When to Use Alternative | Confidence & Source Class |
|----------|-------------|-------------|-------------------------|---------------------------|
| **App Framework** | **Native Swift 6 + SwiftUI + AppKit (`NSPanel`)** | **Tauri v2 + `tauri-nspanel`** | Choose Tauri v2 only if the team strongly prefers React/TypeScript UI AND accepts ~35–60 MB idle RAM plus writing/maintaining Rust-to-Objective-C FFI bindings for `GCController`, `IOHIDManager`, `AXUIElement`, and `NSWorkspace` across macOS 26/27 SDK updates. | `HIGH (Tauri v2 docs + verified memory/overlay comparisons)` |
| **App Framework** | **Native Swift 6 + SwiftUI + AppKit (`NSPanel`)** | **Electron** | Choose Electron only if bundling Chromium is mandatory (e.g., embedding Greenlight's JS player directly with Mainline WebRTC codecs) and ~150–300 MB idle background RAM + fragile fullscreen Spaces behavior is acceptable. For an always-on Game Bar daemon, this is the wrong default. | `HIGH (verified Electron vs native macOS benchmarks)` |
| **Controller Input** | **Dual-layer `GCController` + `IOHIDManager`** | **SDL3 (`SDL_Gamepad`)** | Choose SDL3 only if building a cross-platform Windows/Linux/macOS launcher that needs identical C controller mappings across OSes. On macOS-only, SDL3 still wraps `GCController`/`IOHIDManager`, hits the exact same OS Guide interception/TCC walls, and complicates AppKit runloop lifecycle. | `HIGH (official libsdl.org SDL3 docs + Apple GameController docs)` |
| **Xbox Cloud & Remote Play** | **`WKWebView` (`xbox.com/play` + `xbox.com/remoteplay`) + optional Better xCloud `WKUserScript`** | **External Chromium/Edge App-Mode Launcher** | Offer as an optional **Settings → Xbox Engine: Microsoft Edge / Chrome (App Mode)** pluggable backend for users who want Chromium's H.264 **Mainline** WebRTC codec profile and higher bitrate stability without MacGameBar bundling a 150 MB browser. | `MEDIUM (Better xCloud Safari vs Chrome docs + Xbox Support docs)` |
| **Xbox Cloud & Remote Play** | **`WKWebView` unified web client** | **Native Swift/Metal WebRTC Engine (e.g., `andreencar/iGreenLight` pattern)** | Consider for **v2+** if native 1440p Remote Play + MetalFX spatial upscaling + zero WebView overhead becomes a top user request. Too high-risk for v1 because reverse-engineered Microsoft xHome/xCloud auth APIs can break without warning and bundling Google's WebRTC XCFramework heavily bloats CI & build times. | `MEDIUM (verified github.com/andreencar/iGreenLight README & MIT license)` |
| **Project Generation** | **XcodeGen (`project.yml`) + SwiftPM Core** | **Tuist (`Project.swift`)** | Choose Tuist if MacGameBar grows into a 10+ module multi-target workspace needing binary caching and Swift-typed build graphs. Overkill for a single macOS app + 1 core package. | `HIGH (XcodeGen & Tuist primary docs)` |
| **Project Generation** | **XcodeGen (`project.yml`) + SwiftPM Core** | **Pure SwiftPM (`executableTarget`)** | Never for the final `.app` shell — SwiftPM alone cannot cleanly assemble a signed `.app` bundle with `Sparkle.framework` embedding, asset catalogs, Hardened Runtime, and `SMAppService.mainApp` without brittle custom shell scripts. Keep SwiftPM for `MacGameBarCore`. | `HIGH (Sparkle official docs + Apple bundle signing docs)` |

---

## What NOT to Use

| Avoid | Why | Use Instead | Confidence & Source Class |
|-------|-----|-------------|---------------------------|
| **Electron** for the background Game Bar daemon | Consumes 150–300+ MB RAM idle (with Chromium helper processes), ships an 80–150 MB installer, and struggles with macOS Full-Screen Spaces (`BrowserWindow` loses z-order or triggers Space switches compared to true `NSPanel`). | Native **Swift 6 + SwiftUI + AppKit `NSPanel`** (~15–25 MB idle, <15 MB bundle). | `HIGH (verified macOS benchmarks + AppKit panel docs)` |
| **Embedded CEF (Chromium Embedded Framework)** inside Swift | Adds 150–250+ MB bundle bloat, complex multi-helper-app code signing/notarization failures under Hardened Runtime, and massive CI build weight. | Built-in **`WKWebView`** for v1 + optional user-installed **Edge/Chrome `--app`** launcher backend. | `HIGH (Apple notarization docs + WebKit capabilities)` |
| **App Sandbox (`com.apple.security.app-sandbox = true`)** | Blocks reading Steam's `~/Library/Application Support/Steam` and external SSD library paths without repeated `NSOpenPanel` grants, blocks `AXUIElement` cross-app window control, and complicates global `IOHIDManager` monitoring. | **Non-sandboxed** app with **Hardened Runtime**, **Developer ID** signing, **Notarization**, DMG + Homebrew Cask distribution. | `HIGH (official Apple App Sandbox & TCC docs)` |
| **Reverse-engineered Xbox streaming protocols (`Greenlight` / `xbox-xcloud-client` / `XStreamingDesktop` / `iGreenLight`) as the ONLY v1 engine** | Unofficial clients rely on Microsoft's private xHome/xCloud auth & streaming APIs, which Microsoft explicitly does not endorse and periodically breaks; plus `Greenlight` / `XStreamingDesktop` are Electron-based. | Official **`xbox.com/play` + `xbox.com/remoteplay`** inside native **`WKWebView`** behind a `StreamingBackend` protocol (with optional Better xCloud `WKUserScript`). | `MEDIUM (official Xbox Support docs + Greenlight/iGreenLight README disclaimers)` |
| **Deprecated macOS APIs:** `SMLoginItemSetEnabled`, `NSApplication.ActivationOptions.activateIgnoringOtherApps`, `CGWindowListCreateImage` (if capturing thumbnails), `NSVisualEffectView`-only without macOS 26 check | Deprecated or removed in macOS 14–27 SDKs; causes compiler warnings/errors or broken behavior on macOS 27 Golden Gate. | `SMAppService.mainApp`, `NSRunningApplication.activate()`, `#available(macOS 26, *)` `NSGlassEffectView` with `NSVisualEffectView` fallback. | `HIGH (official Apple API deprecation docs)` |
| **Committing `MacGameBar.xcodeproj/project.pbxproj` to git** | Impossible to edit reliably from the Windows dev environment (`d:\code\gamebar-macosx`) and creates constant merge conflicts. | Commit **`project.yml`** (XcodeGen) + **`Packages/MacGameBarCore/Package.swift`** and `.gitignore` the generated `.xcodeproj`. | `HIGH (verified XcodeGen workflow best practices)` |
| **SwiftUI's native macOS `@FocusState` alone for gamepad navigation** | SwiftUI's macOS focus system is designed around keyboard Tab/Full Keyboard Access and breaks inside `.nonactivatingPanel` overlays that must not steal activation from a fullscreen game. | Custom deterministic **`ControllerNavigationEngine`** (`@MainActor @Observable` in `MacGameBarCore`) driving highlight/selection state directly from `GCController`/`IOHIDManager`. | `MEDIUM (AppKit .nonactivatingPanel behavior + macOS SwiftUI engineering patterns)` |

---

## Stack Patterns by Variant

**If running on macOS 26 Tahoe or macOS 27 Golden Gate (primary target):**
- Compile with **Xcode 26+** (`macos-26` or `xcode-27` GitHub Actions runner) so `NSGlassEffectView` and SwiftUI `.glassEffect()` are available in the SDK.
- Wrap the `NSPanel`'s `NSHostingView` inside `NSGlassEffectView.contentView` (with `hostingView.sizingOptions = []`) for authentic refractive Liquid Glass HUD chrome.
- Include explicit onboarding guidance for disabling macOS's built-in **Games** app controller shortcut (**System Settings → Game Controllers → Controller Shortcuts**).

**If running on macOS 15 Sequoia (compatibility floor):**
- Guard all Liquid Glass calls behind `if #available(macOS 26, *)`, falling back to `NSVisualEffectView(material: .hudWindow, blendingMode: .behindWindow, state: .active)` and SwiftUI `.ultraThinMaterial`.
- Guard macOS 15 Launchpad Guide-button shortcut guidance in onboarding.

**If the user lacks an Apple Developer ID yet (early open-source / local M3 testing):**
- CI builds unsigned / ad-hoc signed (`CODE_SIGN_IDENTITY="-"`) arm64 `.app` zip artifacts on every push/PR; local testing on the M3 Mac mini runs via `xattr -cr MacGameBar.app`.
- Note: Ad-hoc builds **cannot** be notarized (`notarytool` requires a paid Apple Developer Program Developer ID cert) and macOS TCC resets Input Monitoring/Accessibility permissions whenever an ad-hoc binary's CDHash changes on rebuild! For local dev ergonomics, use a consistent self-signed local certificate on the Mac mini, and enable Developer ID + `notarytool` + Sparkle appcast signing when cutting public GitHub Releases.

**If `WKWebView` WebRTC stream quality (Baseline H.264) proves inferior for a user's Remote Play setup:**
- Activate the pluggable **`ChromiumAppModeBackend`** (detects `/Applications/Microsoft Edge.app` or `/Applications/Google Chrome.app` and launches `--app=https://www.xbox.com/remoteplay --start-fullscreen`) while MacGameBar's native `NSPanel` overlay & `NSRunningApplication` lifecycle still float above and close it cleanly by controller.

---

## Version Compatibility & Known Constraints

| Component A | Compatible With | Notes / Watchouts | Confidence & Source Class |
|-------------|-----------------|-------------------|---------------------------|
| **Swift 6 (`swift-tools-version: 6.0`)** | Xcode 16.4 (`macos-15`), Xcode 26.x (`macos-26`), Xcode 27 (`xcode-27`) | Keep `Package.swift` tools version at `6.0` (or `6.2` if dropping `macos-15` CI) so both Sequoia and Tahoe/Golden Gate toolchains compile cleanly. | `HIGH (GitHub Actions runner-images manifests)` |
| **Xcode 26+ SDK (`NSGlassEffectView`)** | Deployment target `macOS 15.0` | **Must compile on Xcode 26+ (`macos-26` or `xcode-27` runner)** to reference `NSGlassEffectView` / `.glassEffect()` inside `#available(macOS 26, *)` blocks; compiling that code on Xcode 16.4 (`macos-15` runner) requires `#if compiler(>=6.2)` or keeping CI on `macos-26`/`xcode-27`. | `HIGH (Apple SDK availability rules + macOS 26 compatibility docs)` |
| **Sparkle `2.10.1`** | macOS 12.0+ (arm64 / universal), SwiftPM, XcodeGen `2.49.x` | Must be embedded & signed into `Contents/Frameworks/Sparkle.framework` (not merely linked) or the `.app` crashes on launch with `@rpath/Sparkle.framework` missing. | `HIGH (official Sparkle docs + GitHub releases)` |
| **`WKWebView` Gamepad API** | macOS 15–27, `xbox.com/play`, `xbox.com/remoteplay` | Requires **`window.makeFirstResponder(webView)`**, **`isElementFullscreenEnabled = true`**, desktop Safari **User-Agent**, and a physical button press after page load to wake `navigator.getGamepads()`. Lacks Chromium's H.264 Mainline WebRTC profile (uses Baseline). | `MEDIUM (WebKit docs + Better xCloud Safari docs — verify zero-click wake flow on M3 hardware)` |
| **Steam `librarycache` artwork** | Current macOS Steam Client (`~/Library/Application Support/Steam/appcache/librarycache/`) | Recent Steam client updates store some per-game assets inside nested `<appID>/` subdirectories alongside flat `<appID>_library_600x900.jpg` files. Support both flat and nested lookup paths with graceful placeholder fallback. | `MEDIUM (verified Steam community / OSS launcher conventions)` |
| **`IOHIDManager` Guide Button (`0x0C`/`0x0223`)** | macOS 15 / 26 / 27 (Xbox Series X\|S & One S BLE/USB) | Requires user-granted **Input Monitoring** (`kTCCServiceListenEvent`). On macOS 26/27, OS-level **Games** app interception may still fire alongside raw HID read unless the user disables *Controller Shortcuts* in System Settings. **Unverified on macOS 27 Golden Gate hardware — flag for Phase 1 hardware spike on M3 Mac mini.** | `LOW (unverified on macOS 27 Golden Gate hardware; based on macOS 15/26 behavior + Apple docs)` |

---

## Sources

- **Apple Developer Documentation (`developer.apple.com`)** — `GCController.shouldMonitorBackgroundEvents`, `GCExtendedGamepad.buttonHome`, `GCControllerElement.preferredSystemGestureState`, `NSWorkspace`, `NSRunningApplication`, `SMAppService.mainApp`, `MenuBarExtra` (`HIGH — official vendor docs`)
- **WebKit & MDN Documentation (`webkit.org`, `mozilla.org`)** — `WKWebView` Gamepad API (`navigator.getGamepads`) `firstResponder` & activation gesture rules, `isElementFullscreenEnabled`, WebRTC H.264 hardware decoding (`HIGH — official browser engine docs`)
- **Xbox Official Support (`xbox.com`)** — Browser-based Xbox Remote Play (`xbox.com/remoteplay`) & Xbox Cloud Gaming (`xbox.com/play`) macOS 14.1.2+ / Safari 16+ official requirements (`HIGH — official vendor docs`)
- **Better xCloud Documentation (`redphx.github.io/better-xcloud`)** — Safari/WebKit limitations (no H.264 Mainline WebRTC profile vs Chrome/Edge), Remote Play support, `better-xcloud.user.js` injection behavior (`MEDIUM — primary OSS vendor docs`)
- **iGreenLight (`github.com/andreencar/iGreenLight`)** — Native Swift + SwiftUI + Metal + VideoToolbox + MetalFX Xbox Remote Play/xCloud client architecture & MIT license (`MEDIUM — primary GitHub repo`)
- **Greenlight (`github.com/unknownskl/greenlight`) & XStreamingDesktop (`github.com/Geocld/XStreamingDesktop`)** — Electron/TypeScript Xbox streaming client landscape & macOS signing/controller caveats (`MEDIUM — primary GitHub repos`)
- **Sparkle Releases (`github.com/sparkle-project/Sparkle/releases`)** — Verified latest stable `2.10.1` & `2.11.0-beta.1`, macOS 12+ requirement, framework embedding rules (`HIGH — official GitHub releases`)
- **XcodeGen Releases (`github.com/yonaskolb/XcodeGen/releases` / `jdx.dev`)** — Verified current `2.49.x` release line (`MEDIUM-HIGH — primary release index`)
- **GitHub Actions Runner Images (`github.com/actions/runner-images` & `github.blog`)** — Verified `macos-15` (Xcode 16.4), `macos-26` (Xcode 26.x / Swift 6.1–6.2+), and `xcode-27` (macOS 27 Golden Gate / Xcode 27 / Swift 6.4 on Apple Silicon) (`HIGH — official GitHub runner docs`)
- **SDL3 Documentation (`libsdl.org`)** — `SDL_HINT_JOYSTICK_ALLOW_BACKGROUND_EVENTS` and `SDL_GAMEPAD_BUTTON_GUIDE` macOS constraints (`HIGH — official library docs`)
- **Tauri v2 & macOS Overlay Comparisons (`tauri.app`, macOS SwiftUI/AppKit `NSPanel` + `NSGlassEffectView` references)** — `tauri-nspanel`, idle memory footprint comparisons, `NSGlassEffectView` + `NSHostingView.sizingOptions = []` macOS 26 Tahoe guidance (`MEDIUM — primary vendor docs + verified engineering guides`)
- **macOS 27 Golden Gate Release Info (`apple.com`, `wikipedia.org`)** — macOS 27 Golden Gate (Sept 2026), Xcode 27, Swift 6.4 (`HIGH — official Apple release info + corroborating reference`)

---
*Stack research for: MacGameBar (macOS Apple Silicon native controller-driven Game Bar & game launcher)*
*Researched: 2026-12-03*
