# Feature Research: MacGameBar

**Domain:** Controller-driven macOS Game Bar overlay & couch-gaming launcher (Apple Silicon macOS, zero-keyboard/mouse Xbox + Steam workflow)
**Researched:** 2026-12-03
**Confidence:** MEDIUM (verified websearch synthesis across primary vendor docs — Apple, Microsoft Xbox, Valve Steam — plus open-source competitor docs and macOS gaming community reports)

---

## Feature Landscape

### Table Stakes (Users Expect These)

Features required for a genuine zero-keyboard, zero-mouse couch-gaming experience on macOS. Missing any of these forces the player off the couch to grab a mouse or keyboard, breaking the core value proposition.

| Feature | Why Expected | Complexity | Notes & Confidence |
|---------|--------------|------------|--------------------|
| **Background menu-bar agent (`LSUIElement`) + Login Auto-Start** | A Mac mini connected to a TV must be controller-ready immediately after boot or wake without launching an app manually. | LOW | Use `SMAppService.mainApp` (opt-in toggle during onboarding, sync UI against `.enabled`/`.requiresApproval` status) and hide Dock icon (`LSUIElement = true`). Menu bar icon provides desktop fallback for settings/quit. **Confidence:** MEDIUM (verified websearch + Apple `SMAppService` developer docs) |
| **Reliable Overlay Summon Trigger (Xbox Guide + Fallback Chord)** | Picking up the controller and pressing Guide is the universal muscle memory from Xbox, Windows Game Bar, and SteamOS. Must still work when macOS or Steam intercepts Guide. | HIGH | Primary trigger: Xbox Guide button (short press outside stream; long-press or chord inside Xbox stream so single press still opens in-stream Xbox Guide). Configurable fallback chord (e.g., `View + Menu` or `LB + RB + View`) is mandatory because macOS Tahoe/Sequoia binds Guide to Apple Games/Launchpad and Steam hooks Guide chords globally. **Confidence:** HIGH (cross-checked Apple Support docs + Steam Controller docs + community conflict reports) |
| **One-Time macOS Permissions & Conflict Onboarding Wizard** | macOS TCC permissions (Input Monitoring, Accessibility) and OS Guide-button bindings silently break global gamepad apps if not guided cleanly on first run. | MEDIUM | Pre-onboarding value screen before triggering TCC prompts; deep-links (`x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility` / `Privacy_InputMonitoring`); live 1–2s polling to auto-advance when granted; explicit checklist step to disable *System Settings > Game Controllers > Home button shortcut* and Steam Guide Chord conflicts. **Confidence:** MEDIUM (verified websearch + macOS TCC engineering checklists) |
| **Floating Translucent Game Bar Overlay Over Full-Screen Apps** | Core identity of a "Game Bar": summonable mid-game over native macOS Full-Screen Spaces and borderless games without minimizing or destroying the running game. | HIGH | Compact, focused layout (inspired by Windows Game Bar Compact Mode + SteamOS QAM) that sits above full-screen windows, dims or blurs backdrop slightly, and restores exact game focus on dismiss (`B` or trigger again). **Confidence:** MEDIUM (verified websearch + Windows Game Bar Compact Mode & macOS panel conventions) |
| **100% Gamepad Focus Navigation Engine** | Zero keyboard/mouse requires predictable spatial navigation across every screen, modal, and error dialog—never a dead-end or lost focus ring. | MEDIUM | D-pad + Left Stick with 15–20% radial deadzone and cardinal angle lock (preventing accidental diagonals); delta-time key-repeat (0.4s initial delay, ~0.1s repeat); universal `A` Confirm, `B` Back/Dismiss, `LB`/`RB` section/tab switching, `X`/`Y` contextual actions; strict modal focus trapping and focus restoration on close. **Confidence:** HIGH (established 10-foot UI standards across Microsoft Xbox UX docs, Unity/SDL gamepad guidelines, and Playnite/SteamOS) |
| **10-Foot TV-Readable UI & Persistent Button Glyph Prompts** | Readable from 8–10 feet on a living room TV without squinting, and self-documenting without memorizing shortcuts. | LOW | High-contrast dark translucent surface, unmistakable focus indicator (105–108% scale + bright ring/glow), safe-area overscan padding, and persistent bottom action bar showing context-sensitive Xbox glyphs (`[A] Launch  [B] Close  [X] Quit App  [Y] Expand Hub`). **Confidence:** HIGH (cross-checked Microsoft 10-foot UI guidelines + SteamOS/Playnite UX patterns) |
| **Xbox Cloud Gaming (xCloud) Fullscreen Launch** | One of the two primary gaming destinations; opening Safari/Chrome manually, fighting mouse-first web UI, and pressing `Ctrl+Cmd+F` ruins couch play. | HIGH | Persistent Microsoft auth (sign in once, stay signed in across reboots); launches directly into borderless fullscreen with zero browser chrome; enables controller-friendly navigation (`Better xCloud`-style UI improvements or native/WebKit/Chromium wrapper); full gamepad + rumble passthrough. **Confidence:** MEDIUM (verified websearch across Better xCloud docs, Greenlight, and browser codec reports) |
| **Xbox Remote Play (Local Console Streaming)** | Second half of "Xbox Play": stream from the user's own Xbox Series X/S or Xbox One on LAN without Microsoft's missing macOS Xbox app. | HIGH | Discovers/lists registered consoles, sends Wake-on-LAN / Instant-On power-on signal, displays clear controller-navigable connection state (*Waking console… / Connecting… / Retry*), streams fullscreen with native gamepad & rumble passthrough. **Confidence:** MEDIUM (verified websearch across Greenlight, iGreenLight, xStreaming, and OneCast feature sets) |
| **Steam Big Picture One-Press Launch & Activation** | Gives immediate fallback access to the entire Steam ecosystem (store, downloads, friends, non-installed games, controller remapping) in a proven 10-foot UI. | LOW | Uses `steam://open/bigpicture` (and launches Steam if not running, with a visible "Starting Steam…" progress state); brings existing Big Picture window reliably to the foreground if already running in another Space. **Confidence:** MEDIUM (verified websearch + Valve Steam URL protocol documentation) |
| **Steam Installed & Recently Played Library Discovery** | Users want to jump straight into their installed Steam games from MacGameBar without waiting for Steam Big Picture to boot every time. | MEDIUM | Parses `~/Library/Application Support/Steam/steamapps/libraryfolders.vdf` (supporting external/secondary drives), `appmanifest_<AppID>.acf` (installed state + title), `userdata/<SteamID>/config/localconfig.vdf` (`LastPlayed` timestamps for "Recent" sorting), and local box art from `appcache/librarycache/` (with clean typographic fallback tiles). One-press launch via `steam://rungameid/<AppID>`. **Confidence:** HIGH (cross-checked Valve VDF/ACF community documentation + multiple macOS Steam library tools) |
| **Controller-Driven Session Switching & Clean/Force Quit** | Without a mouse or `Cmd+Tab` / `Cmd+Q` / `Cmd+Option+Esc`, a hung game or finishing a session strands the user on the couch. | MEDIUM | Active Sessions strip in the Game Bar showing currently running games/streams/Steam; one-press to focus/resume; `X` (or Quit action) sends graceful terminate first, then offers **Force Quit** option if process fails to exit within timeout—protected by a focus-trapped confirmation modal defaulting to **Cancel**. **Confidence:** MEDIUM (verified websearch across Windows Game Bar Home widget + SteamOS session switching + macOS process lifecycle patterns) |
| **Sleep/Wake & Controller Reconnect Resilience** | Living-room Mac minis sleep between sessions; Bluetooth Xbox controllers sleep after inactivity and reconnect when the player picks them up. | MEDIUM | Automatically re-attaches HID / `GCController` listeners after macOS wake or controller power-on without requiring app restart; shows brief non-intrusive toast/indicator on controller reconnect. **Confidence:** MEDIUM (verified websearch + macOS `GCController` / Bluetooth couch-gaming user reports) |

---

### Differentiators (Competitive Advantage)

Features that elevate MacGameBar clearly above opening Steam Big Picture alone, manually running Better xCloud in Chrome, or using Apple's native macOS Tahoe Games app.

| Feature | Value Proposition | Complexity | Notes & Confidence |
|---------|-------------------|------------|--------------------|
| **Dual-Mode Surface: Quick Floating Bar ↔ Expandable Full-Screen Hub** | Windows Game Bar is overlay-only (cramped for browsing); Playnite/Steam Big Picture are full-screen-only (heavy to summon mid-game). Combining an instant translucent quick bar (recent 3–5 titles + active session + quick Xbox/Steam tiles) with a `Y`-button expansion into a full-screen 10-foot cover-art grid delivers both speeds in one app. | MEDIUM | Share one focus-navigation model and data store across both layouts with smooth spring transition; pressing `B` from Full-Screen Hub collapses back to Quick Bar or dismisses cleanly. **Confidence:** MEDIUM (synthesized from Windows Game Bar Compact Mode vs Playnite/SteamOS UX tradeoffs) |
| **Context-Aware Guide Button Arbitration (In-Stream vs System)** | Biggest pain point in multi-platform couch gaming is Guide-button collisions between macOS, Steam, and Xbox streams. Smart routing—where inside an active Xbox stream a **short Guide press** passes through to the Xbox Dashboard while **long-press Guide** or **`View + Menu`** summons MacGameBar—eliminates the #1 friction of browser/Electron streaming clients. | MEDIUM | Display a subtle first-launch hint badge when entering an Xbox stream (e.g., *"Hold Guide or press View+Menu for MacGameBar"*). **Confidence:** MEDIUM (derived from SteamOS QAM chord conventions + Xbox/Steam Guide conflict reports) |
| **Unified Cross-Ecosystem "Continue Playing" Row** | Neither Apple's Games app (App Store/Arcade focus) nor Steam Big Picture (Steam focus) nor Greenlight (Xbox focus) shows your last Xbox Cloud game, your local Xbox Remote Play console, and your recently played Steam games side-by-side in one single 10-foot strip. | LOW | Merge Steam `LastPlayed` timestamps with MacGameBar's own Xbox Cloud / Remote Play launch history into a unified "Recent / Continue" row right at default focus when the overlay opens. **Confidence:** MEDIUM (direct gap analysis across Apple Games app, Steam, Playnite, and Greenlight) |
| **Controller Connection & Battery Telemetry in Overlay Header + Menu Bar** | Console players expect to glance at the Game Bar to see controller battery level and current clock—especially on wireless Bluetooth Xbox pads before a battery dies mid-boss. | LOW | Read `GCController.battery` (charge level + charging state) and show compact battery pill + time in the overlay top corner and menu bar popover. Low-battery toast warning (<15%) prevents surprise disconnects. **Confidence:** MEDIUM (Apple `GCController.battery` API + Xbox/SteamOS QAM UX norms) |
| **Subtle Audio + Optional Haptic Focus Feedback** | Crisp, quiet UI tick sounds (and optional light rumble pulse on confirm/error) make a 10-foot overlay feel like a native console OS rather than a bolted-on desktop utility. | LOW | Respect macOS mute/system sound settings; include a quick toggle in Settings for UI sounds and menu haptics. **Confidence:** HIGH (established console UX convention — Xbox Dashboard, SteamOS, tvOS) |
| **Zero-Bloat Native Apple Silicon Feel** | Unlike Electron wrappers (Greenlight desktop can exhibit macOS controller input bugs and high idle RAM), a lightweight macOS-native menu-bar agent idles near-zero CPU/RAM so it never steals performance from local Steam games. | MEDIUM | Emphasize lightweight background footprint when overlay is hidden (pause UI rendering/timers completely when dismissed). **Confidence:** MEDIUM (verified websearch comparing Greenlight Electron macOS input/resource reports vs native `iGreenLight` Swift/Metal approach) |
| **Quick Master Volume & Mute Control in Overlay (v1.x candidate)** | Couch gamers constantly adjust TV/Mac audio between loud Steam games and quieter Xbox streams without wanting to hunt for a TV remote. | LOW | Simple `LB/RB` or inline slider in the Quick Bar header for macOS master output volume + mute toggle (explicitly *not* a per-app CoreAudio mixer). **Confidence:** MEDIUM (verified websearch — core feature of SteamOS QAM and Apple Game Overlay) |

---

### Anti-Features (Commonly Requested, Often Problematic)

Features that sound appealing because Windows Game Bar or SteamOS has them, but create disproportionate engineering risk, macOS permission bloat, or UX regressions for v1.

| Anti-Feature | Why Requested | Why Problematic | Alternative |
|--------------|---------------|-----------------|-------------|
| **FPS Counter / GPU / CPU / Frame-Time Performance HUD** | Signature widget of Windows Game Bar and SteamOS QAM. | On macOS, accurate per-game FPS requires Metal layer injection (blocked by SIP/hardened runtime) or privileged `powermetrics`/private APIs; fragile across macOS releases and completely irrelevant to Xbox Cloud/Remote Play streams. **Confidence:** HIGH (macOS SIP/Metal architecture constraints + `PROJECT.md` Out of Scope) | Defer to v2+; document Apple's built-in Metal Performance HUD (`MTL_HUD_ENABLED=1`) or stream-stats toggle inside Xbox client if ever needed later. |
| **Gameplay DVR / Screen Recording / Clip Sharing** | Standard feature in Windows Game Bar (`Win+Alt+R`). | Adds Screen Recording TCC permission friction (another frightening macOS prompt), massive video encoder/storage/file-management scope, and competes directly with macOS's native Game Controller Share-button capture. **Confidence:** HIGH (macOS TCC model + Apple Game Controllers docs + `PROJECT.md` Out of Scope) | Rely on macOS native Share-button / screenshot capture in *System Settings > Game Controllers*; revisit only in v2+ if community demands it. |
| **Xbox Live Social Overlay (Party Chat, Friends List, Messaging, Achievements)** | Present in Windows Game Bar and partially in Greenlight/Apple Games app. | Relies on unofficial/reverse-engineered Xbox Live REST & WebSocket endpoints that break frequently, adds WebRTC voice-chat echo-cancellation complexity, and duplicates the real Xbox Guide already reachable inside Xbox Cloud/Remote Play. **Confidence:** MEDIUM (community client maintenance history + `PROJECT.md` Out of Scope) | Pass short Guide button presses cleanly into Xbox Cloud / Remote Play so users use Microsoft's own in-stream Xbox Guide for party/friends/achievements. |
| **Per-App Audio Mixer Widget** | Popular Windows Game Bar widget for balancing Discord vs Game volume. | macOS lacks a simple per-app volume API prior to complex CoreAudio Process Taps / virtual audio driver installation, causing audio routing glitches, sample-rate drift, and uninstall headaches. **Confidence:** MEDIUM (macOS CoreAudio architecture constraints + `PROJECT.md` Out of Scope) | Ship at most a clean **system master volume / mute** control (v1.x); leave per-app audio mixing to dedicated tools (SoundSource) or v2+. |
| **Virtual Mouse Cursor / On-Screen Keyboard as Primary Navigation** | Tools like Enjoyable and Controlly let sticks move the macOS cursor so "any app works." | Driving a desktop cursor with a thumbstick feels terrible on a TV, invites accidental clicks on tiny window controls, and encourages lazy non-10-foot UI design. **Confidence:** HIGH (established 10-foot UX consensus across Playnite, SteamOS, and macOS couch-gaming community feedback) | Enforce 100% native spatial focus navigation across every MacGameBar view and Xbox stream wrapper. Only consider a hidden emergency mouse-chord fallback in v1.x/v2 if a third-party game launcher dialog truly blocks progress. |
| **Multi-Launcher Kitchen Sink in v1 (Heroic, Whisky, CrossOver, RetroArch, App Store)** | Playnite users love unifying every store and emulator in one library. | Every external launcher has different manifest formats, Wine/GPTK prefix quirks, artwork scrapers, and exit-detection edge cases—easily tripling v1 scope before core Xbox + Steam works reliably. **Confidence:** MEDIUM (Playnite ecosystem scope comparison + `PROJECT.md` v1 focus) | Design the internal `GameSource` / `LauncherProvider` abstraction cleanly in v1 for **Xbox Cloud**, **Xbox Remote Play**, and **Steam**, then add Heroic/Whisky/CrossOver/Apple Games providers cleanly in v2. |
| **Custom Theme Engine / Community Skin Marketplace** | Playnite Fullscreen is famous for PS5/Switch/Xbox community themes. | Huge UI framework, versioning, and support burden for zero validation value before core launching/session switching works. **Confidence:** HIGH (scope-management consensus) | Ship one cohesive, macOS-native translucent dark 10-foot UI with crisp focus states and high legibility. |
| **Auto-Killing Background Steam Daemons Without Consent** | Sometimes suggested to work around Steam Guide-button hijacking. | Silently terminating Steam interrupts background downloads, cloud save syncs, and causes data loss. **Confidence:** HIGH (Steam cloud-save & download lifecycle behavior) | Guide the user once during onboarding to disable Steam's Guide Button Chord, and provide MacGameBar's fallback chord (`View + Menu`) so both coexist safely. |

---

## Feature Dependencies

```
[One-Time macOS Permissions & Conflict Onboarding]
    ├──enables──> [Background Menu-Bar Agent + Login Auto-Start]
    └──enables──> [Xbox Guide Button + Fallback Chord Trigger]
                      └──requires──> [Sleep/Wake & Controller Reconnect Handler]

[Xbox Guide Button + Fallback Chord Trigger]
    └──summons──> [Floating Translucent Game Bar Overlay (over Full-Screen)]
                      ├──requires──> [100% Gamepad Focus Navigation Engine]
                      ├──requires──> [10-Foot UI + Contextual Button Glyphs]
                      ├──expands-to──> [Full-Screen Library Hub]
                      ├──hosts──> [Active Session Switcher & Clean/Force Quit]
                      ├──hosts──> [Steam Integration]
                      │               ├──> [Steam Big Picture One-Press Launch]
                      │               └──> [Steam Local Library Discovery + Box Art]
                      └──hosts──> [Xbox Play Integration]
                                      ├──requires──> [Persistent Microsoft/Xbox Auth]
                                      ├──> [Xbox Cloud Gaming Fullscreen Launch]
                                      └──> [Xbox Remote Play (Discovery + Wake + Stream)]

[Xbox Play Integration] ──conflicts-without-arbitration──> [Xbox Guide Button Trigger]
    (Resolved by Context-Aware Guide Arbitration: short press = Xbox in-stream Guide;
     long-press or View+Menu chord = MacGameBar overlay)

[Controller Battery & Clock Header] ──enhances──> [Floating Translucent Game Bar Overlay]
[Audio + Haptic Focus Feedback] ──enhances──> [100% Gamepad Focus Navigation Engine]
[Unified "Continue Playing" Row] ──enhances──> [Steam Local Library Discovery] + [Xbox Play Integration]
```

### Dependency Notes

- **Trigger & Overlay depend on Onboarding + Permissions:** Without Input Monitoring / Accessibility awareness and clear guidance to turn off macOS's default Home-button Launchpad/Games shortcut, the Guide button trigger will appear "broken" on first install. Onboarding must ship in the same early foundation milestone as the trigger.
- **Full-Screen Hub requires the Gamepad Focus Engine:** Both the Floating Game Bar and the Expandable Full-Screen Hub must share a single deterministic focus-navigation engine (deadzone, cardinal lock, repeat, modal trap) so navigation behavior never diverges between modes.
- **Xbox Play conflicts with raw Guide Button interception:** Inside an active Xbox Cloud or Remote Play stream, players *need* the Xbox Guide button to reach their console's dashboard/quit-game menu. Therefore, Context-Aware Guide Arbitration (or dedicated chord exit) must be designed alongside the Xbox Play streaming surface—not bolted on afterward.
- **Active Session Switcher & Quit enhances both Steam and Xbox Play:** Launching a game or stream without a controller-driven way to return, switch, or force-quit a hung title violates the zero-keyboard/mouse core loop. Session lifecycle management must land before v1 ships.
- **Unified "Continue Playing" Row requires Steam discovery + Xbox launch history:** It is low complexity once both data providers exist, making it a high-impact finishing polish item for v1.

---

## MVP Definition

### Launch With (v1)

Minimum viable product to deliver the core promise: *pick up an Xbox controller on an Apple Silicon Mac mini, press Guide, launch/switch/quit Xbox Play or Steam games without ever touching a keyboard or mouse.*

- [ ] **Background Menu-Bar Agent + Opt-In Login Auto-Start** — always-ready after boot/wake via `SMAppService.mainApp`.
- [ ] **One-Time Onboarding & Permissions Wizard** — deep-links for Input Monitoring / Accessibility, live permission polling, and guided macOS Game Controller Home-button / Steam Guide chord setup.
- [ ] **Reliable Trigger System (Xbox Guide + Configurable Fallback Chord + Wake/Reconnect Resilience)** — single-press Guide outside streams, long-press Guide or `View + Menu` chord everywhere (including inside Xbox streams).
- [ ] **Floating Translucent Game Bar Overlay Over Full-Screen Spaces** — quick-access bar featuring Active Session strip, Continue/Recent row, Xbox Play shortcuts, and Steam shortcuts.
- [ ] **Expandable Full-Screen Library Hub** — one-button (`Y`) toggle from the floating bar into a comfortable 10-foot cover-art grid for browsing larger Steam & Xbox libraries.
- [ ] **100% Gamepad Focus Navigation Engine + 10-Foot UI & Xbox Button Glyphs** — D-pad + Left Stick (radial deadzone, cardinal lock, key repeat), `A`/`B`/`X`/`Y`/`LB`/`RB`, unmistakable focus rings, trapped confirmation modals, subtle UI sound feedback.
- [ ] **Xbox Cloud Gaming (xCloud) Direct Fullscreen Experience** — persistent Microsoft auth, zero browser chrome, controller-friendly UI navigation, full gamepad + rumble passthrough, controller exit to MacGameBar.
- [ ] **Xbox Remote Play Integration** — local console discovery/selection, Wake-on-LAN / Instant-On wake, fullscreen low-latency stream, gamepad + rumble passthrough, controller disconnect/exit.
- [ ] **Steam Big Picture One-Press Launch & Activation** — starts Steam if closed (with progress feedback) or foregrounds an existing Big Picture session.
- [ ] **Steam Local Library Discovery + Box Art + One-Press Launch** — parses `libraryfolders.vdf`, `appmanifest_*.acf`, `localconfig.vdf` (`LastPlayed`), and `librarycache` artwork; launches via `steam://rungameid/<AppID>`.
- [ ] **Controller-Driven Session Lifecycle Management** — summon overlay mid-game, switch between active gaming windows/apps, graceful quit + Force Quit fallback with safe confirmation dialog.
- [ ] **Header Status Telemetry** — connected controller badge, battery level, and clock in overlay header & menu bar.

### Add After Validation (v1.x)

High-value polish items to add right after the v1 core loop is proven stable on physical Apple Silicon hardware.

- [ ] **Quick Master Volume & Mute Control in Overlay** — add once users confirm daily TV/couch usage and request audio tweaks without grabbing the TV remote.
- [ ] **Dynamic Multi-Controller Glyph Packs (PlayStation DualSense & Nintendo Pro)** — add when non-Xbox controller owners adopt the open-source repo.
- [ ] **Stream Quality / Resolution / Bitrate Quick Presets for Xbox Play** — add based on real-world Wi-Fi/Ethernet streaming feedback (e.g., 720p/1080p toggle, clarity/stats overlay toggle).
- [ ] **System Sleep Mac Action via Controller** — "Put Mac to Sleep" in a Power sub-menu (with confirmation) so couch gamers can finish a night without touching the Mac mini.
- [ ] **Pinned Favorites & Hide Non-Game Steam Tools** — filter out Steamworks Common Redistributables / Proton / soundtracks automatically and let users pin favorites to the top of the Floating Bar. *(Note: basic filtering of non-game Steam AppIDs like Steamworks Redistributables should ideally be baked into v1 discovery parsing as a low-cost hygiene rule!)*
- [ ] **Optional Emergency Pointer Chord** — hold a configurable chord (e.g., `LB + RB + Right Stick`) to temporarily nudge a stubborn third-party game's macOS launch dialog (e.g., Unity/Unreal resolution picker).

### Future Consideration (v2+)

Defer until v1 product-market fit and core reliability are rock-solid.

- [ ] **Additional Game Library Providers (Heroic, Whisky, CrossOver, Apple Games / App Store, Emulators)** — defer to avoid v1 manifest/Wine/prefix maintenance explosion; build behind a clean provider protocol in v2.
- [ ] **macOS Performance Telemetry Widget (Optional Metal HUD toggle / basic stats)** — defer due to SIP/sandbox complexity and low relevance to cloud/remote streaming.
- [ ] **Gameplay Capture / Clip Trigger Integration** — defer; macOS native Share button already covers basic clips.
- [ ] **Per-App Audio Routing / Mixer** — defer; high CoreAudio complexity for marginal v1 value.
- [ ] **Customizable Overlay Layout / Accent Themes** — defer until core UX is validated.

---

## Feature Prioritization Matrix

| Feature | User Value | Implementation Cost | Priority |
|---------|------------|---------------------|----------|
| Background menu-bar agent + login auto-start (`SMAppService`) | HIGH | LOW | **P1** |
| One-time macOS permissions & Guide-conflict onboarding wizard | HIGH | MEDIUM | **P1** |
| Xbox Guide + fallback chord trigger + wake/reconnect resilience | HIGH | HIGH | **P1** |
| Floating translucent Game Bar overlay above full-screen Spaces | HIGH | HIGH | **P1** |
| 100% gamepad focus navigation engine + 10-foot UI & Xbox glyphs | HIGH | MEDIUM | **P1** |
| Expandable full-screen hub mode | HIGH | MEDIUM | **P1** |
| Xbox Cloud Gaming fullscreen launch + persistent auth + gamepad exit | HIGH | HIGH | **P1** |
| Xbox Remote Play (wake + stream + gamepad passthrough + exit) | HIGH | HIGH | **P1** |
| Steam Big Picture one-press launch & foreground activation | HIGH | LOW | **P1** |
| Steam local library discovery (`vdf`/`acf`/`LastPlayed` + box art) | HIGH | MEDIUM | **P1** |
| Session switcher + graceful Quit & Force Quit (with confirmation) | HIGH | MEDIUM | **P1** |
| Context-aware Guide arbitration (in-stream vs MacGameBar) | HIGH | MEDIUM | **P1** |
| Unified "Continue Playing" row (Xbox + Steam recent mix) | MEDIUM | LOW | **P1** |
| Controller battery & connection indicator + subtle UI audio cues | MEDIUM | LOW | **P1** |
| Quick master volume & mute slider in overlay | MEDIUM | LOW | **P2** |
| Pinned favorites & manual game hiding | MEDIUM | LOW | **P2** |
| Dynamic PlayStation / Nintendo button glyph hot-swapping | MEDIUM | LOW | **P2** |
| Put Mac to Sleep via controller power action | MEDIUM | LOW | **P2** |
| Xbox stream quality/bitrate presets UI | MEDIUM | MEDIUM | **P2** |
| Emergency pointer chord for stubborn game launcher popups | LOW | MEDIUM | **P2** |
| Non-Steam launcher providers (Heroic, Whisky, CrossOver, App Store) | MEDIUM | HIGH | **P3** |
| Performance HUD / FPS overlay | LOW | HIGH | **P3** |
| Gameplay DVR recording & clip sharing | LOW | HIGH | **P3** |
| Per-app audio mixer | LOW | HIGH | **P3** |
| Xbox Live social / party chat overlay | LOW | HIGH | **P3** |

**Priority key:**
- **P1:** Must have for v1 launch
- **P2:** Should have for v1.x fast-follow
- **P3:** Future consideration (v2+) or explicit anti-feature

---

## Competitor Feature Analysis

| Feature | Windows Game Bar (Compact Mode) | SteamOS / Steam Big Picture + QAM | Playnite Fullscreen | Greenlight / iGreenLight / Better xCloud | Apple Games App & Game Overlay (macOS Tahoe+) | MacGameBar (Our Approach) |
|---------|---------------------------------|-----------------------------------|---------------------|------------------------------------------|-----------------------------------------------|---------------------------|
| **macOS Apple Silicon Native** | No (Windows only) | Partial (Steam client on macOS; lacks SteamOS QAM & OS session control) | No (Windows only) | Partial (Greenlight Electron has macOS pad quirks; iGreenLight is native Swift; Better xCloud is browser script) | Yes (built into macOS Tahoe+) | **Yes — lightweight native macOS menu-bar agent & translucent overlay** |
| **Trigger & Summon Over Full-Screen** | Xbox Guide / `Win+G` | Steam/Guide button + `Guide+A` chord for QAM | Requires external helper script for Guide trigger | No global OS overlay; in-stream menu only | `Cmd+Esc` or controller shortcut (in supported games) | **Global Xbox Guide + configurable fallback chord (`View+Menu`), context-aware in streams** |
| **Dual Overlay + Full-Screen Hub** | Overlay only (Compact single-widget) | Separate Steam Menu + QAM + Full-Screen Home | Full-Screen Hub only (no lightweight mid-game overlay) | Full-screen client only | Lightweight side overlay + separate Games app | **Floating translucent Game Bar by default + one-button (`Y`) expand to Full-Screen Hub** |
| **Xbox Cloud Gaming (xCloud)** | Launches Xbox App / browser | Not integrated (manual non-Steam browser hack) | Launches browser/wrapper | Core focus (full xCloud + controller UI) | Not supported | **First-class fullscreen xCloud launch with persistent auth & controller exit** |
| **Xbox Remote Play (Local Console)** | Via Windows Xbox App | Not integrated | Via external plugin/wrapper | Core focus (Wake-on-LAN + local streaming) | Not supported | **First-class Remote Play discovery, wake, stream & controller exit** |
| **Steam Big Picture + Local Library Grid** | Quick link to Steam + recent games | Native Steam library + Big Picture | Unified Steam library import + cover grid | Not supported | Limited external game launch (no Steam Big Picture/VDF depth) | **Both one-press Steam Big Picture AND native local Steam game grid with box art & recent sorting** |
| **Zero-KB/Mouse Session Switch & Force Quit** | Home widget shows running game & Quit | Concurrent app switcher & Exit Game | Tracks launched game process, returns on exit | Exits stream only (cannot switch/quit Steam games) | Game Mode & volume only (no cross-app force-quit manager) | **Active session switcher + graceful Quit & Force Quit escape hatch across Xbox & Steam** |
| **macOS Permissions & Guide Conflict UX** | N/A | Poor (Steam silently hijacks Guide chords) | N/A | Manual troubleshooting | Native OS | **Guided one-time onboarding with System Settings deep-links & conflict checklist** |

---

## Sources

- **Microsoft Xbox / Windows Game Bar Compact Mode** (`MEDIUM` — verified websearch citing `xbox.com`, `microsoft.com`, Tom's Hardware, TechRadar): Compact Mode single-widget layout, Home widget running/recent games & direct quit, LB/RB widget cycling, contextual Options menus.
- **Valve SteamOS / Steam Deck QAM & Steam on macOS** (`HIGH` — cross-checked Valve `steamcommunity.com` / `steamgames.com` docs & community documentation): Steam Menu vs QAM (`Guide+A` chord on external Xbox pads), `libraryfolders.vdf`, `appmanifest_<AppID>.acf`, `appcache/librarycache/`, `localconfig.vdf` `LastPlayed`, `steam://open/bigpicture`, `steam://rungameid/<AppID>`, and Steam Guide Button Chord conflicts.
- **Apple macOS Game Controllers, Tahoe Games App & Game Overlay** (`HIGH` — cross-checked `apple.com` support documentation + macOS Tahoe coverage): Default Home/Guide button binding to Launchpad / Apple Games app in *System Settings > Game Controllers*, Game Overlay (`Cmd+Esc` / controller), Game Mode, `SMAppService.mainApp` login items, and TCC Accessibility/Input Monitoring onboarding patterns.
- **Playnite Fullscreen Mode** (`MEDIUM` — verified websearch citing `playnite.link` docs + couch-gaming community): 10-foot cover-grid layout, LB/RB filter presets, auto-start on boot, and why external Guide-button helpers are needed on desktop OSes.
- **Greenlight, iGreenLight, Better xCloud, OneCast, xStreaming, Enjoyable, Controlly** (`MEDIUM` — verified websearch citing project GitHub/docs pages & macOS user reports): Xbox Cloud Gaming & Remote Play Wake-on-LAN, Chromium vs Safari codec/fullscreen caveats, Electron macOS controller input bugs vs native `GameController`, and cursor-emulation pitfalls on TVs.
- **10-Foot UI & Gamepad Navigation Standards** (`HIGH` — cross-checked Microsoft Xbox UX docs, Unity UI navigation docs, and open-source gamepad navigation references): Radial deadzones (15–20%), cardinal lock, delta-time key repeat (0.4s delay / 0.1s rate), scale + ring focus indicators, modal focus trapping, and contextual button glyph footers.

---
*Feature research for: MacGameBar (macOS controller-driven Game Bar & couch-gaming launcher)*
*Researched: 2026-12-03*
