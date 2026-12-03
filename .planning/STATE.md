---
gsd_state_version: "1.0"
current_phase: 1
current_phase_name: Native Agent Foundation & Dual-Layer Controller Engine
status: executing
stopped_at: Phase 1 context gathered
last_updated: "2026-12-03T08:25:51.074Z"
last_activity: 2026-12-03
last_activity_desc: Initial roadmap created (6 phases, 24/24 v1 requirements mapped)
state_head: fb5078c0e8a246055d40162b2b6f4deee4310ebf
progress:
  total_phases: 6
  completed_phases: 0
  total_plans: 5
  completed_plans: 0
  percent: 0
---

# Project State

## Project Reference

See: .planning/PROJECT.md (updated 2026-12-02)

**Core value:** Pick up an Xbox controller on macOS, press the Guide button, and seamlessly launch, switch, and exit Xbox Play (Cloud & Remote Play) or Steam games without ever touching a keyboard or mouse.
**Current focus:** Phase 1 — Native Agent Foundation & Dual-Layer Controller Engine

## Current Position

Phase: 1 (Native Agent Foundation & Dual-Layer Controller Engine) — READY TO EXECUTE
Plan: 0 of TBD in current phase
Status: Ready to execute
Last activity: 2026-12-03 — Initial roadmap created (6 phases, 24/24 v1 requirements mapped)

Progress: [░░░░░░░░░░] 0%

## Performance Metrics

**Velocity:**
- Total plans completed: 0
- Average duration: -
- Total execution time: 0.0 hours

**By Phase:**

| Phase | Plans | Total | Avg/Plan |
|-------|-------|-------|----------|
| - | - | - | - |

**Recent Trend:**
- Last 5 plans: -
- Trend: -

*Updated after each plan completion*

## Accumulated Context

### Decisions

Decisions are logged in PROJECT.md Key Decisions table.
Recent architectural decisions from research guiding v1 implementation:

- [Architecture]: Strict 3-layer split (`MacGameBarCore` pure Swift + `MacGameBarMacOS` OS adapters + `MacGameBarUI` focus-driven SwiftUI) generated via XcodeGen (`project.yml`) for Windows authoring and Apple Silicon CI.
- [Overlay Isolation]: Activating auxiliary `NSPanel` (`LSUIElement = true`, zero open desktop windows, `.canJoinAllSpaces` + `.fullScreenAuxiliary`, `orderOut(nil)` when hidden) to prevent both Space-yanking and ghost inputs; reserve `.nonactivatingPanel` for passive HUD toasts.
- [Xbox Runtime]: Pluggable `SessionRunner` defaulting to isolated Chromium/Edge `--app --start-fullscreen --user-data-dir` container, with hardened `WKWebView` fallback and optional Greenlight sidecar detection.
- [Signing]: Unsigned/ad-hoc PR CI, persistent local Keychain dev certificate (`MacGameBarDev`) to prevent TCC CDHash resets during Mac mini dev, Developer ID + `notarytool` + Sparkle EdDSA for public releases.
- [Language]: App UI ships in English only for v1; translations (e.g., French) deferred to v1.x/post-v1 (author UI copy with standard SwiftUI localizable string keys for easy String Catalog localization later).

### Pending Todos

None yet.

### Blockers/Concerns

- [Phase 1 Hardware Verification]: Confirm macOS 27 Golden Gate `System Settings > Game Controllers` preemption behavior, BLE 5.x (`0x0C`/`0x0223`) vs. USB-C HID delivery in `LSUIElement` mode, and sleep/wake reconnect on target Apple Silicon Mac mini.
- [Phase 2 Hardware Verification]: Confirm modern `NSApp.activate()` cooperative activation over macOS 27 native Full-Screen Spaces and Metal games (zero Space-yanking, zero ghost inputs, `NSGlassEffectView` rendering, `orderOut(nil)` scanout restoration).
- [Phase 4 Hardware Verification]: Confirm Chromium `--app --start-fullscreen` zero-click `navigator.getGamepads()` wake, audio autoplay, persistent Microsoft OAuth, and `xbox.com/remoteplay` LAN Sleep wake under macOS 27 Local Network Privacy.
- [Phase 6 Release Prerequisite]: Confirm Apple Developer ID account availability prior to notarized DMG and Sparkle release workflow finalization.

## Deferred Items

Items acknowledged and deferred at milestone close, most recent first:

| Category | Item | Status | Deferred At | Milestone |
|----------|------|--------|-------------|-----------|
| *(none)* | | | | |

## Session Continuity

Last session: 2026-12-03T07:28:12.441Z
Stopped at: Phase 1 context gathered
Resume file: .planning/phases/01-native-agent-foundation-dual-layer-controller-engine/01-CONTEXT.md
