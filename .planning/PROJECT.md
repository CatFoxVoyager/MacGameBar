# MacGameBar

## What This Is

MacGameBar is an open-source macOS clone of the Windows Game Bar designed for a 100% controller-driven, zero-keyboard/zero-mouse ("couch / Mac mini") gaming experience. Running silently as a background menu-bar agent, it lets an Xbox controller user press the Xbox Guide button at any time to summon a floating translucent Game Bar overlay (or expand into a full-screen hub) to launch Xbox Cloud Gaming, Xbox Remote Play, Steam Big Picture, or installed Steam games directly — and return, switch, or quit sessions purely with the controller.

## Core Value

Pick up an Xbox controller on macOS, press the Guide button, and seamlessly launch, switch, and exit Xbox Play (Cloud & Remote Play) or Steam games without ever touching a keyboard or mouse.

## Requirements

### Validated

(None yet — ship to validate)

### Active

- [ ] Background menu-bar agent with auto-launch at macOS login so the controller works immediately after boot/wake
- [ ] Reliable Xbox Guide button detection/interception on macOS (plus configurable fallback gamepad combo e.g. View+Menu when macOS or Steam captures Guide)
- [ ] Floating translucent Game Bar overlay appearing above desktop and full-screen games/apps, 100% navigable with Xbox controller (D-pad/stick, A/B, bumpers)
- [ ] Expandable full-screen hub mode accessible from the overlay for browsing larger game libraries comfortably from a distance
- [ ] Xbox Cloud Gaming (xCloud) launcher opening directly in a controller-ready full-screen experience without browser chrome friction
- [ ] Xbox Remote Play integration for streaming from a local Xbox console, launchable and controllable purely via gamepad
- [ ] Steam Big Picture one-press launcher (starts Steam in Big Picture mode or brings an existing session to front)
- [ ] Steam local library discovery displaying installed and recently played Steam games directly inside MacGameBar with one-press launch
- [ ] Controller-driven session lifecycle management: summon overlay mid-game, switch between active gaming apps/sessions, and cleanly quit/close the running game or stream without keyboard/mouse

### Out of Scope

- Performance overlay widgets (FPS counter, GPU/CPU telemetry, frame-time graphs) — secondary to core controller launching; defer beyond v1
- Screen capture, gameplay DVR recording, and clip sharing — secondary; macOS native capture or later milestone
- Xbox Live social features (party chat, friends list, messaging, achievements overlay) — high complexity, not core to v1 launch workflow
- Advanced per-app audio mixer widgets — nice-to-have for later, not required to ship core couch-gaming loop
- Windows / Linux support — macOS-first project specifically solving the macOS Xbox controller & launcher friction
- Multilingual UI / translations in v1 (e.g., French) — v1 ships in English only; localization will be added post-v1 once UI copy stabilizes

## Context

- **Hardware & OS target**: Maintainer's primary test machine is an Apple Silicon Mac mini (M3 / Apple Silicon arm64) running macOS 27 (latest macOS release as of late 2026); open-source distribution should target modern Apple Silicon macOS (macOS 15+ / 26+ / 27+).
- **macOS Xbox Guide challenge**: Recent macOS versions bind the Xbox Guide button by default to Launchpad / Apple's Games app (`GameController` framework / System Settings > Game Controllers) and Steam also hooks the Guide button when running. Handling IOKit HID / `GCController` input reliably while coexisting with macOS system bindings and Steam Input is a primary architectural risk to research carefully.
- **Xbox Play on macOS**: Microsoft does not ship a native macOS Xbox app. Community solutions rely on dedicated WebKit/Chromium/Electron wrappers for Xbox Cloud Gaming (e.g., Better xCloud patterns) and open-source Xbox streaming protocol implementations (e.g., Greenlight / xStreaming / `xbox-xcloud-client` / xHome protocol) for Remote Play. Research must evaluate the cleanest, most reliable native-vs-hybrid approach for macOS.
- **Steam on macOS**: Steam stores local library manifests in `~/Library/Application Support/Steam/steamapps/libraryfolders.vdf` and `appmanifest_*.acf` files and supports URL schemes (`steam://open/bigpicture`, `steam://rungameid/<id>`). Focus management when switching between overlay, Steam Big Picture, and full-screen games requires macOS Accessibility / `NSRunningApplication` / Window level handling (`NSPanel` with `.nonactivatingPanel`, `.canJoinAllSpaces`, `.fullScreenAuxiliary`).
- **Distribution**: Open-source repository; clean onboarding UX for required macOS permissions (Input Monitoring / Accessibility) is essential for community adoption.

## Constraints

- **Platform**: macOS on Apple Silicon (arm64 primary, macOS 27 target; maintain compatibility with recent macOS 15+/26+ where practical) — target hardware is Mac mini Apple Silicon.
- **Input**: 100% controller-navigable core loop (no keyboard or mouse required after initial one-time setup/permissions) — core value of the project.
- **License / Ecosystem**: Open-source friendly dependencies only (no proprietary closed-source SDKs that block community builds) — project is open source.
- **Development environment**: Repository is currently being scaffolded from a Windows host (`d:\code\gamebar-macosx`), with testing on a physical Apple Silicon Mac mini — keep build/test structure clean, reproducible, and CI-friendly (e.g., GitHub Actions macOS runners).
- **Language / Localization**: English-only UI in v1 (use standard SwiftUI localizable strings so translations such as French can be added cleanly post-v1 without refactoring) — maintainer preference to ship English first and translate later.

## Key Decisions

| Decision | Rationale | Outcome |
|----------|-----------|---------|
| Floating translucent Game Bar overlay as default + expandable full-screen hub | Fast non-intrusive access mid-session like Windows Game Bar, plus comfortable couch browsing when needed | — Pending |
| Support both Xbox Cloud Gaming and Xbox Remote Play in v1 | User relies on both cloud and local console streaming under "Xbox Play" | — Pending |
| Support both Steam Big Picture shortcut and installed/recent Steam game grid in v1 | Direct launch for favorite games plus fallback to full Steam Big Picture UX | — Pending |
| Defer FPS/capture/social widgets out of v1 | Keeps v1 tightly focused on solving the macOS controller launch & session-switching problem first | — Pending |
| Project name: MacGameBar (open source) | Clear, descriptive default name accepted by maintainer | — Pending |
| English-only UI for v1 (translations post-v1) | Standard open-source default and faster v1 iteration; defer French/other translations until UI stabilizes | — Pending |

## Evolution

This document evolves at phase transitions and milestone boundaries.

**After each phase transition** (via `/gsd-transition`):
1. Requirements invalidated? → Move to Out of Scope with reason
2. Requirements validated? → Move to Validated with phase reference
3. New requirements emerged? → Add to Active
4. Decisions to log? → Add to Key Decisions
5. "What This Is" still accurate? → Update if drifted

**After each milestone** (via `/gsd-complete-milestone`):
1. Full review of all sections
2. Core Value check — still the right priority?
3. Audit Out of Scope — reasons still valid?
4. Update Context with current state

---
*Last updated: 2026-12-03 after adding v1 English-only language constraint*
