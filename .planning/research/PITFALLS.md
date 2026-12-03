# Pitfalls Research

**Domain:** macOS Controller-First Game Overlay, Xbox Cloud/Remote Play Client & Steam Launcher (Apple Silicon, macOS 15–27+)
**Researched:** 2026-12-03
**Confidence:** Seam tier: MEDIUM (`classify-confidence --provider websearch --verified`) | Source class: Primary vendor documentation (Apple Developer Docs, Apple TN3179, WebKit, Microsoft/Xbox Support, Valve/Steam) cross-checked against open-source issue trackers (SDL, Better xCloud, Greenlight, macOS overlay/TCC engineering post-mortems).

---

## Critical Pitfalls

### Pitfall 1: Xbox Guide Button Hijacking by macOS System Shortcuts and Steam Input

**Confidence:** Seam: MEDIUM (`websearch --verified`) | Source class: Primary vendor docs (Apple `GCController` docs, Steam Support) + corroborated macOS 15/26 user & developer reports (cross-checked HIGH).

**What goes wrong:**
Pressing the Xbox Guide (Home) button either launches macOS Launchpad / Apple's Games app / macOS 26+ Game Overlay instead of MacGameBar, triggers Steam's Big Picture / Guide Button Chord simultaneously, or produces zero events in MacGameBar whenever another app is frontmost.

**Why it happens:**
1. **OS-level interception:** macOS 15 (Sequoia) and macOS 26 (Tahoe) / 27+ bind the controller Home button at the system daemon level via **System Settings > Game Controllers > Controller Shortcuts** (and backing `com.apple.GameController` defaults) to open Launchpad or the Apple Games app / Game Overlay before user-space apps see the press.
2. **Background event suppression in `GCController`:** Since macOS 11.3, Apple changed `GCController.shouldMonitorBackgroundEvents` to default to `false`. An accessory/menu-bar app running in the background receives **no** `GCController` callbacks unless it explicitly opts in—and even with it enabled, callbacks stall if the main run loop is throttled unless a dedicated serial `controller.handlerQueue` is assigned.
3. **Steam Input contention:** When Steam is running, **Settings > Controller > Guide Button Focuses Steam** and Steam's global Guide Button Chord configuration hook the Xbox Guide button independently, causing double-triggers (both MacGameBar and Steam Big Picture popping up together).

**How to avoid:**
1. **Dual-layer detection with a mandatory fallback chord:** Listen on both `GCController` (with `GCController.shouldMonitorBackgroundEvents = true` and a dedicated serial `DispatchQueue` assigned to `controller.handlerQueue`) AND raw `IOHIDManager` (see Pitfall 2). Always ship an out-of-the-box configurable fallback trigger chord (e.g., **View + Menu** held for 250ms, or **LB + RB + Menu**) so users are never stranded even if an OS update re-enables system Guide capture.
2. **Guided first-run conflict remediation:** In onboarding, detect connected controllers and walk the user through:
   - Toggling off **System Settings > Game Controllers > Press HOME button / Enable controller shortcuts** (deep-link via `x-apple.systempreferences:com.apple.Game-Controller-Settings.extension`), with documented fallback `defaults write com.apple.GameController bluetoothPrefsMenuLongPressAction -integer 0` and `bluetoothPrefsShareLongPressSystemGestureMode -integer -1` (noting these private keys can shift across macOS 26/27 releases—verify on target OS).
   - Disabling **Guide Button Focuses Steam** in Steam's Controller settings (or inspecting Steam's `config/config.vdf` to warn when enabled).
3. **Debounce & long-press separation:** Distinguish short-press Guide (summon/dismiss MacGameBar) from long-press Guide (Xbox hardware power-off at ~6 seconds) and suppress repeat bursts during wake/reconnect.

**Warning signs:**
- Pressing the Xbox button while Finder or a game is focused opens Apple Games / Launchpad instead of logging an event in MacGameBar.
- Pressing Guide opens *both* MacGameBar and Steam Big Picture in rapid succession.
- Controller works while MacGameBar's settings window is focused, then stops responding the instant any other app becomes frontmost.

**Phase to address:**
Phase 1 (Core Background Agent & Controller Input Engine) and Onboarding/Setup UX phase.

---

### Pitfall 2: Xbox Controller Bluetooth (BLE Firmware 5.x+) vs. USB Wired HID Divergence

**Confidence:** Seam: MEDIUM (`websearch --verified`) | Source class: Primary open-source engine trackers (SDL/Godot GitHub issues) + macOS HID/IOKit technical reports (cross-checked HIGH for USB/BLE divergence; MEDIUM for exact minor firmware report IDs).

**What goes wrong:**
The Xbox Guide button works over Bluetooth on one controller but is completely invisible over USB—or works on older firmware 4.x controllers and silently breaks on firmware 5.x+ BLE Xbox Series X|S / One S controllers, or rumble/device identification silently breaks when plugged in via USB-C.

**Why it happens:**
1. **Consumer Page `0x0C` / Usage `0x223` (`AC Home`) on BLE Firmware 5.x+:** Microsoft's 5.x BLE firmware update moved the Xbox Guide button onto **HID Usage Page `0x0C` (Consumer Control), Usage `0x223` (`AC Home`)** (and shifted BLE report IDs compared to 4.x Classic Bluetooth). If `IOHIDManager` only matches `kHIDPage_GenericDesktop` (`0x01`) + `kHIDUsage_GD_Gamepad` (`0x05`), macOS filters out the Consumer Control element entirely, so the Guide button never fires.
2. **USB Wired vs. Bluetooth `GCController` gaps:** macOS 15 Sequoia added native system-level USB wired Xbox controller support via `GCController` (replacing legacy `360Controller` kexts), triggering an Apple Silicon "Allow accessory to connect" prompt. However, Apple's native USB driver abstracts away exact hardware variant PIDs (misidentifying Series X|S pads as generic Xbox One controllers) and **does not expose USB rumble/haptics** through `GCController` (whereas Bluetooth rumble works).
3. **Multi-controller and sleep/wake churn:** Bluetooth Xbox controllers auto-sleep after ~15 minutes of inactivity and reconnect with a new `GCController` / `IOHIDDeviceRef` instance; holding stale references causes silent input death mid-session.

**How to avoid:**
1. **Broaden `IOHIDManager` matching & element inspection:** Do not restrict `IOHIDManager` matching exclusively to Generic Desktop Gamepad when detecting Guide. Match Xbox Vendor ID (`0x045E`) and/or include `kHIDPage_Consumer` (`0x0C`) / Usage `0x223` (`AC Home`), then enumerate all elements via `IOHIDDeviceCopyMatchingElements(device, NULL, kIOHIDOptionsTypeNone)` to locate both standard gamepad controls and Consumer `0x0C`/`0x223`.
2. **Unified Controller Abstraction Layer:** Build an internal `ControllerInputRouter` that subscribes to `GCController` (`GCControllerDidConnect` / `GCControllerDidDisconnect`) for normalized cross-transport navigation (D-pad, thumbsticks, A/B/X/Y, bumpers) and augments it with an optional `IOHIDManager` Guide-button listener, deduplicating events by timestamp window (~50ms) so a single press never fires twice.
3. **Test matrix enforcement:** Explicitly verify both **Bluetooth (BLE 5.x firmware)** and **USB-C wired** Xbox Series X|S / One S controllers on Apple Silicon macOS 15/26/27, plus wake-from-controller-sleep reconnects.

**Warning signs:**
- D-pad and A/B work in `IOHIDManager`, but pressing the Xbox Guide button emits zero callbacks.
- Switching the same Xbox controller from Bluetooth to USB-C causes Guide detection or haptics to stop working.
- Input dies permanently after the controller powers off from idle and is turned back on.

**Phase to address:**
Phase 1 (Core Background Agent & Controller Input Engine).

---

### Pitfall 3: Ghost Input Leakage Into Underlying Games and Streams While Navigating the Overlay

**Confidence:** Seam: MEDIUM (`websearch --verified`) | Source class: Primary Apple Developer Documentation (`GCController.shouldMonitorBackgroundEvents`, `IOHIDDeviceOpen` `kIOHIDOptionsTypeSeizeDevice`) + macOS input architecture reports (cross-checked HIGH).

**What goes wrong:**
You press Guide mid-game to summon MacGameBar, press Down-Down-A on the D-pad to pick a tile or quit, and meanwhile the game or xCloud stream underneath also receives Down-Down-A—unpausing the game, attacking an NPC, changing a setting, or deleting a save slot behind the overlay.

**Why it happens:**
This is a fundamental architectural collision on macOS:
1. **The `.nonactivatingPanel` trap:** To float over a full-screen game Space without yanking the user back to Desktop Space 1 (see Pitfall 4), overlays use `NSPanel` with `.nonactivatingPanel` and `orderFrontRegardless()`. Because the overlay **does not activate** MacGameBar, **the underlying game or browser remains the frontmost active macOS application**. Therefore, even well-behaved games (`GCController.shouldMonitorBackgroundEvents = false`) and Chromium/WebKit's Web Gamepad API continue receiving every single controller press!
2. **Why `kIOHIDOptionsTypeSeizeDevice` is NOT a silver bullet:** Calling `IOHIDDeviceOpen(device, kIOHIDOptionsTypeSeizeDevice)` grabs exclusive access at the IOKit level and blocks raw IOKit/HIDAPI clients, **but** modern macOS routes standard Xbox/PlayStation controllers through Apple's Game Controller daemon multiplexing layer (`GCController`). Seizing raw HID frequently fails to block `GCController`-based native games, can fail with `kIOReturnExclusiveAccess` when Steam Input already holds the device, and can leave the controller wedged if MacGameBar crashes while holding the seize lock.
3. **Background-listening games:** Some engines (SDL with `SDL_HINT_JOYSTICK_ALLOW_BACKGROUND_EVENTS`, CrossOver/Wine/GPTK, or Steam Input virtual controllers) read HID even when unfocused.

**How to avoid:**
1. **Active-mode activation for `.accessory` agents (primary mitigation):** Because MacGameBar is an `LSUIElement = YES` / `.accessory` app with `.canJoinAllSpaces` + `.fullScreenAuxiliary`, test explicitly activating the overlay panel (`makeKey()` + `NSApp.activate(ignoringOtherApps: true)` on an accessory app with **no** standard non-auxiliary windows open!) when the overlay opens, and restoring focus to the previous `NSRunningApplication` when the overlay closes. On macOS, activating an `.accessory` app whose *only* visible window is a `.fullScreenAuxiliary` + `.canJoinAllSpaces` panel shifts key/application focus *without* triggering a Space switch—immediately silencing every standard `GCController` game (where `shouldMonitorBackgroundEvents == false`) and every Chromium/WebKit xCloud tab (which pauses `navigator.getGamepads()` on blur).
2. **Pause-on-open for MacGameBar-owned streams:** For MacGameBar's own embedded xCloud / Remote Play container, explicitly gate/drop gamepad forwarding in our native/JS bridge whenever `overlayState == .visible`. Zero ghost input is 100% guaranteed for Xbox Play sessions we host.
3. **Opt-in experimental IOKit seize / honest limitation disclosure:** Only consider `kIOHIDOptionsTypeSeizeDevice` as an opt-in fallback for raw-IOKit/CrossOver/Wine games—always wrapped with crash-safe cleanup and release on overlay dismiss—never as the sole default mechanism. Document clearly which game runtimes (e.g., Wine/CrossOver games opting into raw background HID) still require pausing the game before opening the overlay.

**Warning signs:**
- Pressing D-pad or A inside MacGameBar moves the cursor/character in the game visible behind the translucent blur.
- Calling `NSApp.activate` to stop ghost input causes macOS to swipe away from the full-screen game back to Desktop 1 (meaning an auxiliary/policy flag is wrong or a non-auxiliary main window is open).
- Dismissing the overlay leaves the game unable to see the controller (seize lock leaked or previous `NSRunningApplication` was not reactivated).

**Phase to address:**
Phase 2 (Floating Overlay Window & Controller Focus Architecture) — must be prototyped and hardware-tested on macOS 27 against a full-screen Metal game, Steam Big Picture, and xCloud before building feature screens.

---

### Pitfall 4: Full-Screen Spaces & Metal Game Overlay Z-Order Failures and Space-Yanking

**Confidence:** Seam: MEDIUM (`websearch --verified`) | Source class: Primary Apple Developer Documentation (`NSWindow.CollectionBehavior`, `CGDisplayCapture`, `CGShieldingWindowLevel`, Direct-to-Display Metal) + macOS overlay developer post-mortems (cross-checked HIGH).

**What goes wrong:**
Summoning the Game Bar while playing a native full-screen Metal game, MoltenVK/GPTK title, or Steam Big Picture either renders the overlay invisibly *behind* the game, flashes briefly and vanishes, or violently triggers a macOS Mission Control swipe back to Desktop Space 1.

**Why it happens:**
1. **Regular app activation policy:** Any standard Dock app (`NSApplication.ActivationPolicy.regular`) presenting a window triggers macOS WindowServer Space-switching rules and causes macOS to ignore `.fullScreenAuxiliary` over full-screen Spaces. Even setting `.accessory` *after* the first `NSPanel` is instantiated fails because the window inherits desktop-app restrictions at creation time.
2. **Wrong window class / collection behavior / level:** Standard `NSWindow` instances get stripped from full-screen Spaces. An `NSPanel` missing **both** `.canJoinAllSpaces` and `.fullScreenAuxiliary` (or missing `hidesOnDeactivate = false`) disappears in full-screen Spaces. Using `.floating` window level is too low—many full-screen games and menu bars render above `.floating`.
3. **Expanded Full-Screen Hub trap:** If the user expands the floating overlay into MacGameBar's "full-screen hub" using native macOS `toggleFullScreen(_:)`, that creates a *new* macOS Full-Screen Space—breaking auxiliary overlay behavior and causing Space-swipe whiplash when returning to a game.
4. **Legacy `CGDisplayCapture` games:** Older OpenGL/SDL/ported games that call legacy `CGDisplayCapture()` create a hardware shielding window at `CGShieldingWindowLevel()`, which sits outside Mission Control Spaces and blocks standard AppKit panels unless layered above the shield (which Apple restricts and can still clip/flicker). Modern Apple Silicon Metal/GPTK games use borderless or native full-screen windows with Direct-to-Display `CAMetalLayer`, which *do* allow properly configured auxiliary panels.

**How to avoid:**
1. **Enforce `LSUIElement = YES` in `Info.plist` AND `NSApp.setActivationPolicy(.accessory)` before creating any windows.** Never let MacGameBar run as a `.regular` app while hosting overlays.
2. **Exact `NSPanel` overlay recipe:**
   - Subclass `NSPanel` with `styleMask: [.borderless, .nonactivatingPanel]` (overriding `canBecomeKey` as needed when accepting focus).
   - Set `collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]`.
   - Set `level = .statusBar` or `.mainMenu` (or `.screenSaver` when testing above aggressive borderless Metal games; avoid exceeding necessary levels so system sheets remain usable).
   - Set `isFloatingPanel = true`, `hidesOnDeactivate = false`, and position relative to the active screen containing the frontmost game (`NSScreen.main` / active display bounds), not hardcoded `NSScreen.screens[0]`.
3. **Implement the "Full-Screen Hub" as a borderless screen-filling `NSPanel`, NOT `toggleFullScreen(_:)`:** Expanding from the floating bar to the full-screen library hub should smoothly animate the auxiliary `NSPanel` frame to `screen.frame`, preserving `.canJoinAllSpaces` + `.fullScreenAuxiliary` with zero Mission Control Space transition.
4. **Explicitly handle multi-monitor & Display Capture edge cases:** Recompute panel frame on `NSApplication.didChangeScreenParametersNotification`; detect and document legacy `CGDisplayCapture` games where macOS prevents overlays until the user switches apps.

**Warning signs:**
- Overlay works over desktop apps and windowed games, but disappears or swipes to Desktop 1 as soon as a game enters macOS native Full Screen.
- Overlay appears on Display 1 when the game is running on Display 2 (Mac mini dual-monitor setup).
- Expanding to Full-Screen Hub causes a slow black Space-switch animation and hides the running game permanently.

**Phase to address:**
Phase 2 (Floating Overlay Window & Full-Screen Hub Shell).

---

### Pitfall 5: `WKWebView` Gamepad API Silence, WebRTC Codec Bottlenecks & Microsoft OAuth Traps in Xbox Cloud Gaming

**Confidence:** Seam: MEDIUM (`websearch --verified`) | Source class: Primary WebKit bug tracker / Apple WebKit docs + Better xCloud official documentation + Microsoft/macOS developer reports (cross-checked HIGH).

**What goes wrong:**
Embedding `xbox.com/play` inside a naive Swift `WKWebView` yields a dead controller (`navigator.getGamepads()` returns `[]`), lower-bitrate/stuttering WebRTC video compared to Chromium, silent audio until a mouse click occurs, and broken Microsoft 2FA/passkey login popups that fail silently or dump the user into an unnavigable web dialog without a keyboard.

**Why it happens:**
1. **`WKWebView` Gamepad API gaps:** WebKit's `WKWebView` on macOS frequently fails to expose connected controllers to `navigator.getGamepads()` unless the view strictly holds `firstResponder` AND receives a physical wake-up button press—and even then, WebKit's Gamepad/WebRTC pipeline lags Chromium on macOS. Better xCloud explicitly recommends Chrome/Edge over Safari/WebKit because Safari lacks higher-tier codec profiles (e.g., 1080p/1440p high-bitrate / AV1 profiles), suffers stricter script-injection policies, and has inferior WebRTC jitter/controller data-channel stability.
2. **Broken Microsoft OAuth popups (`window.open`):** Microsoft login (`login.microsoftonline.com` / `login.live.com`) spawns popups for MFA, account selection, and consent. A `WKWebView` that does not implement `WKUIDelegate.webView(_:createWebViewWith:for:windowFeatures:)` **reusing the exact `configuration` parameter passed by WebKit** silently drops the login flow or loses cookies between parent and popup.
3. **Autoplay audio lock:** Without `configuration.mediaTypesRequiringUserActionForPlayback = []`, WebKit mutes the xCloud WebRTC audio track until a mouse click occurs—breaking the zero-mouse couch loop.
4. **Auth expiry & passkey/2FA friction:** Microsoft session cookies/tokens eventually expire; if re-authentication happens in-overlay without a fallback or clear "Sign in on phone / QR / remote code" UX, a couch user without a keyboard is completely stuck.

**How to avoid:**
1. **Make the browser engine decision deliberately in Architecture/Phase 3:**
   - **Option A (Recommended for stream quality + Better xCloud parity):** Launch or host a dedicated Chromium-based runtime (e.g., Chrome/Edge PWA/app-mode `--app=https://www.xbox.com/play --start-fullscreen` with isolated profile + Better xCloud, or embedded CEF/Chromium) where Gamepad API, WebRTC hardware VideoToolbox decoding, and Better xCloud work reliably out of the box—wrapped and lifecycle-managed by MacGameBar.
   - **Option B (If using native `WKWebView`):** You **must** (a) wire `configuration.websiteDataStore = WKWebsiteDataStore.default()`, (b) set `configuration.mediaTypesRequiringUserActionForPlayback = []`, (c) implement `createWebViewWith` reusing the passed `configuration` plus `webViewDidClose`, (d) force `window.makeFirstResponder(webView)` on show, AND (e) implement a native `GCController`-to-JS `navigator.getGamepads()` polyfill bridge as a verified fallback if WebKit drops native gamepad events.
2. **Design for zero-keyboard session longevity:** Use persistent profile/cookie storage (`WKWebsiteDataStore.default()` or dedicated Chromium `--user-data-dir`), detect redirects to `login.live.com` / `login.microsoftonline.com`, and surface a clear, friendly prompt ("Microsoft sign-in required — use Microsoft Authenticator / device code or connect keyboard once") instead of hanging on a blank/clipped popup.

**Warning signs:**
- `xbox.com/play` loads and plays video, but displays "No controller detected" despite the Xbox controller navigating MacGameBar cleanly.
- Clicking "Sign In" does nothing at all (missing `createWebViewWith` delegate).
- xCloud stream launches with no sound until the user clicks the screen with a mouse.
- Video looks noticeably softer (720p low bitrate) or stutters compared to Chrome/Edge on the same Mac mini.

**Phase to address:**
Phase 3 (Xbox Cloud Gaming Integration).

---

### Pitfall 6: Xbox Remote Play Protocol Churn, macOS 15+ Local Network Privacy, and Console Wake Failures

**Confidence:** Seam: MEDIUM (`websearch --verified`) | Source class: Primary Apple Technical Note TN3179 + Official Xbox Support docs (NAT/ports/Sleep mode) + Greenlight / `xbox-xcloud-player` GitHub issue history (cross-checked HIGH).

**What goes wrong:**
A custom native Remote Play client built on reverse-engineered xHome APIs breaks overnight with HTTP `400`/`401` errors after a Microsoft backend change; or on macOS 15+ Sequoia/26/27, LAN discovery silently hangs forever on "Connecting to console"; or waking a sleeping Xbox fails silently from the couch.

**Why it happens:**
1. **Microsoft auth & protocol churn:** Open-source native/Electron Remote Play clients like Greenlight (`xbox-xcloud-player`) rely on reverse-engineered XAL/XSTS token exchanges (`xsts.auth.xboxlive.com/xsts/authorize`) and xHome session endpoints (`/v5/sessions/home/play`). Microsoft periodically changes OAuth/XAL headers and token payloads, breaking third-party clients for days or weeks at a time. Meanwhile, Microsoft officially migrated Xbox Remote Play onto the web at **`xbox.com/remoteplay`** (also supported by Better xCloud), which tracks Microsoft's auth changes automatically.
2. **macOS 15+ Local Network Privacy has NO check API:** Starting in macOS 15 Sequoia, any app attempting local subnet UDP discovery or LAN streaming triggers a TCC Local Network prompt and requires `NSLocalNetworkUsageDescription` in `Info.plist`. Crucially, **Apple Technical Note TN3179 confirms there is no public API to synchronously query whether Local Network permission is granted**—if denied or if an ad-hoc build invalidates it, LAN packets fail silently or throw `kDNSServiceErr_PolicyDenied`.
3. **Xbox console power & network prerequisites:** Remote Play wake fails if the Xbox is in *Shutdown (energy saving)* instead of *Sleep* (formerly Instant-On; system updates occasionally reset this!), if the home network has *Strict* or *Double NAT*, if macOS Application Firewall blocks incoming/outgoing UDP, or if router UPnP/port forwarding blocks **UDP 9002** (Remote Play handshake/wake), **TCP/UDP 3074**, or **UDP 5050** (local console discovery/wake).

**How to avoid:**
1. **Prefer `xbox.com/remoteplay` (with optional Better xCloud enhancements) as the primary Remote Play transport** rather than betting v1 exclusively on reverse-engineered XAL/XSTS token code. If you also embed a custom xHome/Greenlight protocol layer, isolate it behind a swappable `RemotePlayProvider` interface so auth churn never bricks MacGameBar.
2. **Proper macOS 15+ Local Network declaration & UX:** Add a clear `NSLocalNetworkUsageDescription` to `Info.plist`. Because TN3179 offers no pre-flight query API, treat local discovery timeouts (>5s) or `NWError`/`kDNSServiceErr_PolicyDenied` as an actionable UI state guiding the user to **System Settings > Privacy & Security > Local Network** (and macOS Firewall exceptions).
3. **Resilient console wake flow:** Distinguish "Waking console..." (up to 15–30 seconds for Sleep wake + xHome signaling) from "Console unreachable." Show concrete controller-readable diagnostics: verify Xbox **Sleep** power mode, Open/Moderate NAT, and UDP 9002/3074/5050 reachability.

**Warning signs:**
- Logs show `Error fetching xsts.auth.xboxlive.com/xsts/authorize. statuscode: 400` or `401` on `/v5/sessions/home/play`.
- Remote Play works in Chrome/Safari at `xbox.com/remoteplay`, but fails to discover the local Xbox from inside the standalone MacGameBar app (Local Network TCC blocked or missing `NSLocalNetworkUsageDescription`).
- Remote Play connects immediately when the Xbox is already turned on, but times out indefinitely whenever the Xbox is asleep.

**Phase to address:**
Phase 3/4 (Xbox Remote Play Integration & Diagnostics).

---

### Pitfall 7: Steam Client Launch Friction, Modal Dialog Traps, and Process-Tree PID Drift (Rosetta 2 / CrossOver / Reaper)

**Confidence:** Seam: MEDIUM (`websearch --verified`) | Source class: Primary Valve/Steam support docs + corroborated macOS Steam/CrossOver/Wine process-tracking reports (cross-checked HIGH).

**What goes wrong:**
Launching Steam Big Picture via `steam://open/bigpicture` leaves Steam minimized in the background or trapped behind an unclickable macOS update/login/EULA dialog; launching an installed Steam game works, but MacGameBar's "Focus Running Game" and "Quit Running Game" buttons either focus the Steam client instead of the game or kill `steam_osx` while leaving the actual game running orphaned on screen.

**Why it happens:**
1. **Cold-start delay & modal traps:** Steam on macOS takes 5–20+ seconds to cold-start and regularly spawns desktop-only modal dialogs (client updates, Steam Guard login, EULA, shader pre-caching, cloud-sync conflict) that open *behind* Big Picture or steal focus into an invisible desktop window—completely blocking a controller-only user.
2. **`steam://open/bigpicture` / `-gamepadui` focus quirks:** On macOS, triggering `steam://open/bigpicture` when Steam is minimized, hidden in another Space, or not yet running often opens the normal desktop Steam window first or fails to raise the Big Picture window to the foreground.
3. **PID & Bundle ID divergence across native, Rosetta 2, and CrossOver/Wine:** Steam does **not** run games inside `steam_osx`. Steam invokes its `reaper` helper (`reaper SteamLaunch AppId=<id> -- ...`), which spawns the actual game executable—often a separate `.app` bundle (native arm64 or x86_64 under Rosetta 2), a third-party launcher (Paradox, Larian, 2K), or a CrossOver/Whisky/GPTK bottle (`wineserver` / `wine64-preloader` / `.exe`). Frequently the game reparents to `launchd` (PID 1), meaning `steam_osx`'s PID and bundle ID (`com.valvesoftware.steam`) have **nothing in common** with the running game window!

**How to avoid:**
1. **Parse Steam VDF/ACF properly & map executables:** Read `~/Library/Application Support/Steam/steamapps/libraryfolders.vdf` (handling multi-volume external SSD libraries on Mac mini!) and `appmanifest_<appid>.acf` (`installdir`, `StateFlags` — filter to `StateFlags & 4 != 0` so uninstalled/downloading apps aren't shown as playable, plus `LastPlayed` timestamps for "Recently Played").
2. **Multi-signal running-game tracking (never track only `steam_osx` PID):**
   - Monitor `NSWorkspace.didLaunchApplicationNotification` / `didTerminateApplicationNotification` AND scan process command lines / executable paths (`proc_pidpath` / `libproc`) against the launched game's `installdir` path and Steam's `reaper SteamLaunch AppId=<id>` command-line arguments!
   - When switching focus, activate the matched game `NSRunningApplication` (or its Accessibility `AXUIElement` window) rather than `com.valvesoftware.steam`.
   - When quitting a game from MacGameBar: attempt graceful `NSRunningApplication.terminate()` on the matched game app first; wait ~3–5 seconds; offer controller-confirmed Force Quit (`forceTerminate()` / `SIGTERM` -> `SIGKILL` on the tracked game PID/process group) while keeping `steam_osx` alive so cloud saves can finish syncing!
3. **Resilient Steam Big Picture launch sequence:** Check whether `com.valvesoftware.steam` is already running. If not, launch Steam (`open -a Steam --args -gamepadui` or `steam://open/bigpicture`), show a controller-cancellable "Starting Steam..." progress state, poll until Steam's window appears, and explicitly call `runningSteamApp.activate(options: [.activateAllWindows])` after invocation. Warn/guide users to keep Big Picture in **Windowed / Borderless** mode if exclusive mode triggers macOS focus bugs, and detect if Steam stays on a non-Big-Picture dialog for >15 seconds.

**Warning signs:**
- Pressing "Steam Big Picture" plays the Big Picture sound, but the desktop stays visible because the window opened behind another app or minimized.
- "Quit Game" closes Steam itself instead of the game—or claims the game quit while the Rosetta 2 / CrossOver game window stays frozen on screen.
- External SSD Steam libraries on a Mac mini don't appear in MacGameBar because only the default `~/Library/Application Support/Steam/steamapps` directory was scanned.

**Phase to address:**
Phase 4 (Steam Integration & Session Lifecycle Management).

---

### Pitfall 8: macOS TCC Silent Invalidation via Ad-Hoc Signing, App Sandbox Incompatibility, and Sequoia Gatekeeper Lockdown

**Confidence:** Seam: MEDIUM (`websearch --verified`) | Source class: Primary Apple Developer Documentation (TCC, App Sandbox, Gatekeeper/Notarization) + macOS Sequoia developer post-mortems (cross-checked HIGH).

**What goes wrong:**
During development, Input Monitoring and Accessibility suddenly stop working after every single Xcode/Swift rebuild even though **System Settings > Privacy & Security** still shows MacGameBar's toggle switched **ON**. Later, open-source users downloading a GitHub Release on macOS 15–27+ hit an unbypassable Gatekeeper block (right-click -> Open is gone!) or an App Sandbox crash when trying to read Steam libraries or quit games.

**Why it happens:**
1. **CDHash-bound TCC grants on ad-hoc builds:** TCC records a cryptographic code requirement (`csreq`) when permissions are granted (`kTCCServiceAccessibility`, `kTCCServiceListenEvent` for Input Monitoring, and Local Network). With Developer ID signing, TCC binds to `Team ID + Bundle ID` so permissions survive updates. With **ad-hoc signing (`codesign -s -`)**, TCC binds strictly to the binary's **CDHash**. Every code edit changes the CDHash, so `tccd` silently rejects the new binary while leaving the stale entry visually enabled in System Settings!
2. **App Sandbox hard incompatibility:** MacGameBar fundamentally cannot run inside the macOS App Sandbox (and therefore cannot ship on the Mac App Store as a single sandboxed binary) because App Sandbox blocks:
   - Global raw HID monitoring (`IOHIDManager` background listening without restricted hardware-specific entitlements)
   - Accessibility APIs (`AXUIElement` window inspection/focus)
   - Arbitrary process inspection and `NSRunningApplication.terminate()` on external games
   - Reading `~/Library/Application Support/Steam/` and external Steam library folders without repeated user `NSOpenPanel` grants
3. **macOS 15+ Sequoia Gatekeeper change:** Apple removed the classic **Control-click -> Open** Gatekeeper bypass for unsigned/unnotarized apps. Unnotarized open-source binaries now force users through **System Settings > Privacy & Security > Open Anyway** or `xattr -dr com.apple.quarantine`, which kills couch-first adoption unless releases are Developer ID signed & notarized (or clearly documented with Homebrew Cask / `xattr` instructions).
4. **Stale `AXIsProcessTrusted()` reads & `SMAppService` traps:** Querying `AXIsProcessTrusted()` immediately inside `com.apple.accessibility.api` distributed notifications can return stale `false` without a small async delay (~50ms). Meanwhile, `SMAppService.mainApp.register()` for auto-launch at login fails if the app is run from a DMG/Downloads/translocated path rather than `/Applications`.

**How to avoid:**
1. **Never use ad-hoc signing (`-`) for daily macOS development:** Document and script a one-time local Keychain self-signed Code Signing certificate (e.g., `MacGameBarDev`) in the contributor guide and build scripts so TCC grants persist across local rebuilds. Provide a dev helper script (`tccutil reset Accessibility <bundle-id>` and `tccutil reset ListenEvent <bundle-id>`) for clean resets.
2. **Explicitly disable App Sandbox (`com.apple.security.app-sandbox = false`), enable Hardened Runtime, and distribute outside the Mac App Store:** Target GitHub Releases + Homebrew Cask, signed with a **Developer ID Application** certificate and notarized via `notarytool` (with stapled ticket) in GitHub Actions macOS CI. If an open-source contributor builds without a Developer ID, document the exact Sequoia `xattr -dr com.apple.quarantine` / Privacy & Security "Open Anyway" flow.
3. **Unified Permissions Health Screen at First Launch:** Check `IOHIDCheckAccess(kIOHIDRequestTypeListenEvent)` (Input Monitoring) and `AXIsProcessTrusted()` (Accessibility, polling/delayed-recheck on activation), clearly explain *why* each permission is needed, verify the app is installed in `/Applications` before calling `SMAppService.mainApp.register()`, and gracefully degrade features if a single permission is revoked (e.g., fallback to `GCController`-only mode if Input Monitoring is denied).

**Warning signs:**
- Input Monitoring or Accessibility works once, then silently stops returning events immediately after rebuilding the app while System Settings still shows the switch ON.
- `NSWorkspace` or `FileManager` throws `EPERM` / Operation not permitted when reading `~/Library/Application Support/Steam/steamapps/libraryfolders.vdf` (App Sandbox accidentally left enabled in Xcode target!).
- End users report "MacGameBar cannot be opened because Apple cannot verify it is free of malware" with no "Open" button on right-click.
- Auto-launch at login silently fails when testing directly from `~/Downloads` or Xcode DerivedData.

**Phase to address:**
Phase 1 (Project Scaffold, Signing/Entitlements, Permissions Onboarding) and Release/Distribution Phase.

---

## Technical Debt Patterns

| Shortcut | Immediate Benefit | Long-term Cost | When Acceptable |
|----------|-------------------|----------------|-----------------|
| Ad-hoc signing (`codesign -s -`) during development | Zero certificate setup on day 1 | TCC permissions silently break on every single build, causing false bug hunts in HID/Accessibility code | Never for ongoing macOS testing — set up a local self-signed Keychain cert in Phase 1 |
| Tracking only `steam_osx` PID for Steam games | 5 lines of code using `NSWorkspace` | Focus-switching and Quit fail on almost every real Steam game (native, Rosetta 2, CrossOver/Wine) | Never — implement `installdir` + `reaper` process matching from the start of Steam phase |
| Hardcoding `~/Library/Application Support/Steam/steamapps` | Skips VDF parser | Misses all games installed on external Thunderbolt/USB SSDs (extremely common on base-storage Mac minis) | Never — parse `libraryfolders.vdf` in v1 |
| Using native `toggleFullScreen(_:)` for the Expanded Hub | Built-in macOS animation | Creates a separate Mission Control Space, causing Space-swipe whiplash and breaking auxiliary overlay layering | Never — animate a borderless auxiliary `NSPanel` to `screen.frame` instead |
| Relying solely on reverse-engineered XAL/XSTS Remote Play APIs | Looks "100% native" in a demo | Breaks unpredictably whenever Microsoft changes Xbox auth endpoints, creating constant maintenance emergencies | Only as an optional secondary provider behind `xbox.com/remoteplay` |
| Ignoring `handlerQueue` and using `GCController` defaults | Faster initial prototype | Background controller input silently stops or queues up behind stalled main run loops | Never — set `shouldMonitorBackgroundEvents = true` and a dedicated serial queue in Phase 1 |

---

## Integration Gotchas

| Integration | Common Mistake | Correct Approach |
|-------------|----------------|------------------|
| **Apple `GameController` + `IOHIDManager`** | Matching only `kHIDPage_GenericDesktop` / `Gamepad` and missing the Xbox BLE 5.x Guide button on `kHIDPage_Consumer` (`0x0C`) / `0x223` | Combine `GCController` (`shouldMonitorBackgroundEvents = true`) with broad `IOHIDManager` element inspection including `0x0C`/`0x223`, plus event deduplication |
| **Xbox Cloud Gaming (`xbox.com/play`)** | Wrapping `xbox.com/play` in a bare `WKWebView` without popup delegate, autoplay override, or Gamepad API verification | Prefer a managed Chromium app-mode/embedded Chromium path (Better xCloud + full codec/Gamepad support); if `WKWebView` is used, implement `createWebViewWith` (reusing `configuration`), `mediaTypesRequiringUserActionForPlayback = []`, `WKWebsiteDataStore.default()`, and a native `GCController`-to-JS bridge |
| **Xbox Remote Play** | Assuming LAN UDP discovery "just works" or checking a nonexistent Local Network permission API | Add `NSLocalNetworkUsageDescription`, handle silent timeout / `kDNSServiceErr_PolicyDenied` gracefully (per Apple TN3179), prefer `xbox.com/remoteplay` web flow, and surface Xbox Sleep-mode / UDP 9002 diagnostics |
| **Steam on macOS** | Firing `open steam://open/bigpicture` once and assuming Big Picture is now focused and ready | Detect cold-start vs running `com.valvesoftware.steam`, poll for window readiness, explicitly `activate(options: [.activateAllWindows])`, and provide a controller-accessible cancel/fallback if a Steam update/login modal stalls launch |
| **Steam Local Library (`VDF`/`ACF`)** | Treating every `appmanifest_*.acf` file as a playable macOS game | Parse `libraryfolders.vdf` across all mounted volumes, check `StateFlags` (`& 4` = Fully Installed), exclude Steamworks Common Redistributables / Proton / tools (`appid` allow/block heuristics or executable check), and handle external drives disconnected at boot |
| **macOS Login Items (`SMAppService`)** | Calling `SMAppService.mainApp.register()` from Downloads/DerivedData | Detect non-`/Applications` launch paths and prompt user to move MacGameBar to `/Applications` before enabling Launch at Login |

---

## Performance Traps

| Trap | Symptoms | Prevention | When It Breaks |
|------|----------|------------|----------------|
| **Tight polling loop on `IOHIDManager` / `GCController` in background** | Idle menu-bar agent burns 5–15% CPU, prevents Mac mini sleep, steals frame time from Metal games | Use event-driven callbacks (`valueChangedHandler`, `IOHIDDeviceRegisterInputValueCallback`) with zero polling timers when overlay is hidden | Immediately noticeable during GPU-bound 60/120fps gaming or idle power draw |
| **Keeping translucent `NSVisualEffectView` / SwiftUI animations rendering while hidden** | GPU compositor overhead and frame pacing micro-stutters in full-screen Metal games (breaks Direct-to-Display scanout!) | Fully `orderOut(nil)` the overlay `NSPanel` and stop all SwiftUI/CA animations when dismissed—**never** leave an invisible `alphaValue = 0` panel floating above a Metal game! | Breaks immediately in Direct-to-Display Metal games (adds extra WindowServer composite pass + latency) |
| **Re-parsing all Steam VDF/ACF files and decoding full-res artwork on every Guide press** | 300–1000ms hitch when summoning the overlay | Cache parsed library metadata and downsampled cover artwork in memory/disk; refresh asynchronously via `FSEvents` / `DispatchSource` watching `steamapps/` directories | Noticeable once a user has 30+ installed Steam games or slow external USB storage |
| **Running a heavy Electron/Chromium helper continuously in the background** | 300–600MB RAM idle footprint on an 8GB/16GB Apple Silicon Mac mini | Keep the background MacGameBar menu-bar agent pure lightweight native Swift/AppKit (<40MB RAM) and spawn the xCloud/Remote Play web runtime *only* when an Xbox Play session is active | Breaks on 8GB/16GB Apple Silicon Macs running memory-hungry games (GPTK/CrossOver/AAA native) |

---

## Security Mistakes

| Mistake | Risk | Prevention |
|---------|------|------------|
| **Requesting unnecessary TCC permissions (e.g., Screen Recording or Full Disk Access)** | High — erodes open-source user trust, triggers macOS 15+ recurring monthly Screen Recording Nag dialogs, and increases attack surface | Request **only** the minimum required permissions: Input Monitoring (optional if `GCController` suffices), Accessibility (for window focus/switching), and Local Network (only if direct LAN Xbox discovery is enabled). Never request Screen Recording in v1 (since capture/DVR is out of scope). |
| **Persisting Microsoft OAuth refresh/XSTS tokens in plaintext JSON in `~/.config`** | High — any local process can steal full Xbox Live / Microsoft account session access | Store any native auth tokens exclusively in **macOS Keychain** (`SecItemAdd` with `kSecAttrAccessibleAfterFirstUnlock`) or rely on the browser's encrypted cookie/session store. |
| **Disabling `WKWebView` / Chromium TLS validation or injecting untrusted remote scripts** | Critical — MITM interception of Microsoft account credentials during xCloud login | Never bypass TLS verification; bundle pinned, hash-verified userscripts if integrating Better xCloud rather than auto-fetching arbitrary remote JS at runtime. |
| **Executing shell commands with unescaped Steam game names or paths (`Process` / `sh -c`)** | Medium — broken launches or command injection from special characters (`'`, `` ` ``, `$`) in Steam game folder names | Always invoke `NSWorkspace.shared.open(_:)` with validated `steam://rungameid/<digits>` URLs or pass structured argument arrays directly to `Process` without invoking `/bin/sh`. |
| **Leaving `kIOHIDOptionsTypeSeizeDevice` active without crash/exit cleanup** | Medium — soft-locks the user's controller until reboot or disconnect | Avoid exclusive seize by default; if ever enabled as an opt-in, guard with signal handlers, timeout watchdog, and guaranteed release on window hide/deinit. |

---

## UX Pitfalls

| Pitfall | User Impact | Better Approach |
|---------|-------------|-----------------|
| **Requiring a mouse click to dismiss a macOS permission prompt or Microsoft login popup mid-session** | Destroys the core "never touch keyboard/mouse" value proposition on a living-room Mac mini | Front-load **all** one-time setup (TCC permissions, disabling macOS Game Controller Home shortcut, disabling Steam Guide hijack, signing into Microsoft/Steam) into a crisp first-run Setup Wizard while the user is at the desk—so subsequent couch sessions are 100% controller-only. |
| **No visual confirmation when Guide is intercepted by macOS/Steam or when controller disconnects** | User mashes the Xbox button wondering if MacGameBar crashed | Show subtle non-intrusive HUD toast on controller connect/disconnect and surface a clear status indicator in the menu bar / setup checklist when macOS Home shortcuts or Steam Guide capture are detected. |
| **Unbounded thumbstick drift causing rapid runaway scrolling in the overlay** | Impossible to select a game on slightly worn Xbox analog sticks | Enforce a strict radial deadzone (~0.25–0.30), directional axis hysteresis, and discrete key-repeat cadence (initial 350ms delay, then 120ms repeat) for analog sticks and D-pad. |
| **Blindly calling `forceTerminate()` when quitting a game** | Corrupts unsaved game progress and skips Steam Cloud sync | Always send graceful `terminate()` first, display a 5-second "Closing game..." status with live process monitoring, and only reveal a controller-confirmed "Force Quit" action if the game hangs. |
| **Tiny 10pt desktop typography in the floating overlay or hub** | Unreadable from 8–10 feet away on a living-room TV connected to a Mac mini | Design the overlay and Full-Screen Hub for **10-foot UI legibility** (large bold typography, high-contrast focus ring with clear scale/glow, generous hit targets, minimal text density). |
| **Overlay opening behind a blank screen after Mac mini wakes from sleep** | Mac mini HDMI/DisplayPort display enumeration changes on wake, leaving the panel off-screen | Re-query `NSScreen.main` / active screen bounds on *every* summon and clamp the overlay frame strictly within `visibleFrame`/`frame`. |

---

## "Looks Done But Isn't" Checklist

- [ ] **Xbox Guide Button Interception:** Often works only when MacGameBar is focused or only over Bluetooth — verify Guide button summons overlay while **in the background** over a full-screen game with **both Bluetooth BLE (5.x firmware) and USB-C wired** Xbox controllers, AND verify fallback chord (View+Menu) works when macOS/Steam hijacks Guide.
- [ ] **Overlay Z-Order Over Full-Screen Games:** Often tested only over windowed apps or Safari — verify overlay floats cleanly *without* switching Spaces over: (1) a native macOS Full-Screen Space game, (2) a borderless Metal/GPTK/CrossOver game, and (3) Steam Big Picture, AND verify `orderOut(nil)` fully restores Metal Direct-to-Display when hidden.
- [ ] **Ghost Input Isolation:** Often missed when testing on an empty desktop — verify pressing D-pad/A inside MacGameBar does **not** move menus or characters in an active xCloud stream or native `GCController` game underneath, and that dismissing the overlay immediately restores controller input to the game.
- [ ] **Xbox Cloud Gaming Controller & Audio:** Often looks done when the landing page renders — verify a full xCloud game launches, plays audio **without any mouse click**, responds to all Xbox buttons/triggers/sticks (including Guide chord/dismiss), and persists Microsoft login across app restarts and Mac mini reboots.
- [ ] **Xbox Remote Play Cold Wake:** Often tested only when the Xbox is already turned on — verify waking an Xbox from **Sleep mode** on the local LAN under macOS 15–27+ with Local Network Privacy enabled, and verify graceful diagnostics when Local Network permission is denied or the console is unreachable.
- [ ] **Steam Game Lifecycle (Focus & Quit):** Often tested only with one simple native game — verify launching, summoning MacGameBar mid-game, returning focus to the game, and cleanly quitting across: (1) an Apple Silicon native Steam game, (2) a Rosetta 2 Intel game, (3) a game installed on an external SSD library, and (4) Steam cold-started from closed state.
- [ ] **TCC Persistence & Fresh-Machine Install:** Often works only on the developer's Mac — verify rebuilding with the dev signing cert preserves TCC grants (no silent CDHash invalidation), and verify downloading the release build on a clean Mac mini handles Gatekeeper (Developer ID notarized or documented Sequoia flow) and `SMAppService` Launch at Login from `/Applications`.

---

## Recovery Strategies

| Pitfall | Recovery Cost | Recovery Steps |
|---------|---------------|----------------|
| **macOS 26/27 update changes `com.apple.GameController` shortcut keys or re-enables Apple Games Guide capture** | LOW | Fallback gamepad chord (View + Menu) keeps MacGameBar immediately usable; ship a lightweight config/UI copy update pointing to the updated System Settings toggle. |
| **Ad-hoc signing breaks TCC during development** | LOW | Create a persistent local Keychain Code Signing cert, switch build scripts off `-s -`, run `tccutil reset Accessibility <id>` and `tccutil reset ListenEvent <id>`, and re-grant once. |
| **Ghost input leaks into a specific game engine (e.g., CrossOver/Wine raw HID)** | MEDIUM | Keep active-panel focus switching as default (fixes all `GCController` + browser streams); add per-app behavior overrides (e.g., opt-in `kIOHIDOptionsTypeSeizeDevice` or "Pause reminder" badge) without rewriting the overlay. |
| **`WKWebView` xCloud suffers poor WebRTC quality or broken `navigator.getGamepads()`** | MEDIUM | Because Xbox Play transport is isolated behind a launcher/session adapter, swap the xCloud runtime to managed Chromium app-mode / embedded Chromium without touching the overlay UI or controller engine. |
| **Microsoft breaks third-party xHome/Greenlight auth tokens (XAL/XSTS 400/401)** | LOW–MEDIUM | Route Remote Play through official `xbox.com/remoteplay` web flow (with optional Better xCloud) as the resilient primary/fallback provider so users aren't blocked waiting for protocol reverse-engineering fixes. |
| **Steam game PID tracking misses a third-party launcher or CrossOver bottle** | MEDIUM | Fall back to enumerating visible frontmost `NSRunningApplication` / `CGWindowListCopyWindowInfo` captured at the moment the user pressed Guide from the game, allowing "Return to Game" and "Quit Frontmost App" to work even for unrecognized launchers! |

---

## Pitfall-to-Phase Mapping

| Pitfall | Prevention Phase | Verification |
|---------|------------------|--------------|
| **Pitfall 1: Xbox Guide Hijacking (macOS & Steam)** | Phase 1 (Core Agent & Controller Engine) + Onboarding Phase | Press Guide + fallback chord (View+Menu) while Finder, Steam, and a game are focused; verify single trigger, zero Apple Games/Launchpad hijack after setup |
| **Pitfall 2: Bluetooth BLE 5.x vs. USB Wired HID Divergence** | Phase 1 (Core Agent & Controller Engine) | Hardware test both Bluetooth BLE 5.x and USB-C wired Xbox controllers through connect, idle sleep, and reconnect cycles |
| **Pitfall 3: Ghost Input Leakage** | Phase 2 (Overlay Shell & Focus Architecture) | Open overlay over active xCloud stream and native `GCController` game; mash D-pad/A in overlay; confirm zero movement behind overlay and instant input restoration on dismiss |
| **Pitfall 4: Full-Screen Spaces & Metal Overlay Z-Order** | Phase 2 (Overlay Shell & Full-Screen Hub) | Summon floating bar and expand to Full-Screen Hub over native full-screen Space, borderless Metal/GPTK game, and Steam Big Picture without Space-yanking; verify `orderOut` removes window completely |
| **Pitfall 5: `WKWebView` Gamepad, WebRTC & OAuth Traps** | Phase 3 (Xbox Cloud Gaming) | Cold-launch xCloud game purely by controller: verify 1080p stream, instant audio (no click), working gamepad controls, OAuth login persistence across reboot |
| **Pitfall 6: Remote Play Churn, Local Network Privacy & Wake** | Phase 3/4 (Xbox Remote Play) | Test Remote Play cold-wake from Xbox Sleep mode on LAN; test explicit denial of macOS Local Network permission to verify clear diagnostic recovery UI |
| **Pitfall 7: Steam Launch Friction & PID Drift** | Phase 4 (Steam Library & Session Lifecycle) | Test cold-start Big Picture, external SSD `libraryfolders.vdf` discovery, and launch/switch/quit across native arm64 + Rosetta 2 games without leaving orphans or killing Steam |
| **Pitfall 8: TCC Ad-Hoc Invalidation, Sandbox & Gatekeeper** | Phase 1 (Build/Signing Foundation) + Release Phase | Rebuild app twice with dev cert and confirm Accessibility + Input Monitoring survive without re-prompt; test notarized DMG/app install on fresh macOS 15/26/27 user account |

---

## Sources

*(Each source carries both the classifier seam tier and its source-class designation per project verification protocol.)*

- **Apple Developer Documentation — `GCController.shouldMonitorBackgroundEvents` & `IOHIDDeviceOpen` (`kIOHIDOptionsTypeSeizeDevice`)** — Seam: MEDIUM (`websearch --verified`) | Source class: Primary vendor documentation (`developer.apple.com`), corroborated by SDL/game engine issue reports (cross-checked HIGH).
- **Apple Technical Note TN3179 — Understanding Local Network Privacy (`NSLocalNetworkUsageDescription`, no public synchronous query API, `kDNSServiceErr_PolicyDenied`)** — Seam: MEDIUM (`websearch --verified`) | Source class: Primary vendor technical note (`developer.apple.com`), corroborated by macOS 15 Sequoia developer analyses (cross-checked HIGH).
- **Apple Developer Documentation — `NSWindow.CollectionBehavior` (`.fullScreenAuxiliary`, `.canJoinAllSpaces`), `CGDisplayCapture`, `CGShieldingWindowLevel`, Direct-to-Display Metal** — Seam: MEDIUM (`websearch --verified`) | Source class: Primary vendor documentation (`developer.apple.com`) + macOS full-screen overlay engineering writeups (cross-checked HIGH).
- **Apple Developer Documentation & Security Architecture — TCC (`AXIsProcessTrustedWithOptions`, `kTCCServiceAccessibility`, `kTCCServiceListenEvent`), CDHash ad-hoc signing behavior, App Sandbox, and macOS 15 Sequoia Gatekeeper changes** — Seam: MEDIUM (`websearch --verified`) | Source class: Primary vendor documentation + corroborated macOS developer post-mortems (cross-checked HIGH).
- **WebKit Bug Tracker & Better xCloud Official Documentation — `WKWebView` `navigator.getGamepads()` behavior, Safari vs. Chromium WebRTC/codec support on Xbox Cloud Gaming, `WKUIDelegate` OAuth popup handling** — Seam: MEDIUM (`websearch --verified`) | Source class: Primary browser engine & project documentation (`webkit.org`, `better-xcloud.github.io`) (cross-checked HIGH).
- **Xbox Official Support & Greenlight (`unknownskl/greenlight` / `xbox-xcloud-player`) Issue Trackers — `xbox.com/remoteplay` web transition, XAL/XSTS HTTP 400/401 token churn, Xbox Sleep mode wake requirements, UDP 9002 / 3074 / 5050 ports** — Seam: MEDIUM (`websearch --verified`) | Source class: Primary vendor support (`support.xbox.com`) + upstream open-source issue tracker (`github.com`) (cross-checked HIGH).
- **SDL / Godot GitHub Issues & macOS GameController Community Reports — macOS 15+ native USB wired Xbox controller support (missing USB rumble/variant IDs), Xbox BLE Firmware 5.x+ Consumer Control `0x0C` / `0x223` (`AC Home`), macOS 26 Tahoe Games App Home button shortcuts** — Seam: MEDIUM (`websearch --verified`) | Source class: Upstream engine issue trackers (`github.com`) + corroborated macOS 15/26 community reports (MEDIUM–HIGH).
- **Valve / Steam Support & macOS CrossOver/Wine Community Reports — `steam://open/bigpicture` / `-gamepadui` macOS focus bugs, blocking update dialogs, Steam `reaper` process & Rosetta 2 / CrossOver PID tree behavior** — Seam: MEDIUM (`websearch --verified`) | Source class: Primary vendor docs (`steampowered.com`) + corroborated macOS gaming engineering reports (cross-checked HIGH).

---
*Pitfalls research for: MacGameBar (macOS Apple Silicon Xbox Controller Game Overlay & Launcher)*
*Researched: 2026-12-03*
