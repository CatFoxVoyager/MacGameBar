# Phase 1: Native Agent Foundation & Dual-Layer Controller Engine - Discussion Log

> **Audit trail only.** Do not use as input to planning, research, or execution agents.
> Decisions are captured in CONTEXT.md — this log preserves the alternatives considered.

**Date:** 2026-12-03
**Phase:** 1-native-agent-foundation-dual-layer-controller-engine
**Areas discussed:** Menu-Bar Popover & Phase 1 Diagnostics, Trigger Behavior & Fallback Chord Rules, Multiple Controllers & Reconnect Feedback, Local Mac Mini Dev Workflow & App Identity

---

## Menu-Bar Popover & Phase 1 Diagnostics

### Menu bar presentation style
| Option | Description | Selected |
|--------|-------------|----------|
| Rich SwiftUI popover (Recommended) | `MenuBarExtra(.window)` showing live connected controller (name, BT/USB, battery), Input Monitoring status + System Settings button, Launch at Login toggle, live Last Trigger indicator, Settings, and Quit | ✓ |
| Minimal native dropdown menu | Standard macOS dropdown menu without live diagnostics panel | |
| You decide / Other | Let agent choose or custom description | |

**User's choice:** Rich SwiftUI popover (Recommended)
**Notes:** English UI for v1.

### Phase 1 trigger verification feedback (before Phase 2 overlay)
| Option | Description | Selected |
|--------|-------------|----------|
| Animated menu-bar icon + live popover log + optional diagnostic sound/banner toggle (Recommended) | Icon pulse, rolling event log (`GCController` vs. `IOHIDManager`, timestamp, duration), and optional couch diagnostic toggle | ✓ |
| Live popover log + OSLog only | Completely silent outside popover until Phase 2 | |
| You decide / Other | Let agent choose or custom description | |

**User's choice:** Animated menu-bar icon + live popover log + optional diagnostic sound/banner toggle (Recommended)
**Notes:** Helps verify BLE 5.x/USB-C Guide and fallback chord on the physical Mac mini immediately in Phase 1.

### Menu bar icon style and Launch at Login default
| Option | Description | Selected |
|--------|-------------|----------|
| Adaptive SF Symbol + opt-in Launch at Login OFF by default (Recommended) | Outline when disconnected, filled when connected, pulse on trigger; `SMAppService.mainApp` toggle OFF by default with System Settings Login Items link on `.requiresApproval` | ✓ |
| Static icon + auto-enable Launch at Login on first launch | Always same icon and auto-register on launch | |
| You decide / Other | Let agent choose or custom description | |

**User's choice:** Adaptive SF Symbol + opt-in Launch at Login OFF by default (Recommended)
**Notes:** Follows macOS best practices and `SMAppService` approval flow.

---

## Trigger Behavior & Fallback Chord Rules

### Fallback chord hold timing
| Option | Description | Selected |
|--------|-------------|----------|
| Brief ~250ms hold (Recommended) | Hold `View + Menu` ~250ms to prevent accidental gameplay triggers | ✓ |
| Instant simultaneous press (0ms) | Fire immediately when both buttons press together | |
| Long ~500ms hold | Extra safe against false positives, slightly slower | |
| You decide / Other | Let agent choose or custom description | |

**User's choice:** Brief ~250ms hold (Recommended)
**Notes:** Balanced responsiveness vs. false-positive protection.

### Fallback chord customization UX
| Option | Description | Selected |
|--------|-------------|----------|
| Curated safe presets (Recommended) | `View + Menu` (default), `LB + RB + View`, `LB + RB + Menu`, `Menu + L3`, or `Disabled` | ✓ |
| Free-form custom chord recorder | Hold any 2–3 buttons to record | |
| You decide / Other | Let agent choose or custom description | |

**User's choice:** Curated safe presets (Recommended)
**Notes:** Avoids users accidentally binding core gameplay buttons like A/B.

### Guide button short-press vs long-press distinction
| Option | Description | Selected |
|--------|-------------|----------|
| Distinct `guideShortPress` (<500ms) and `guideLongPress` (>=500ms) from Phase 1 (Recommended) | Prepares Phase 4 Context-Aware Guide Arbitration cleanly from day one | ✓ |
| Immediate `onDown` trigger in Phase 1 only | Refactor later in Phase 4 for short vs. long press | |
| You decide / Other | Let agent choose or custom description | |

**User's choice:** Distinct `guideShortPress` (<500ms) and `guideLongPress` (>=500ms) from Phase 1 (Recommended)
**Notes:** Keeps `MacGameBarCore` trigger contracts stable across Phases 1–6.

---

## Multiple Controllers & Reconnect Feedback

### Multi-controller trigger policy
| Option | Description | Selected |
|--------|-------------|----------|
| Any connected controller (Recommended) | Any connected Xbox controller can summon MacGameBar and becomes active | ✓ |
| Player 1 controller only | Lock trigger strictly to `playerIndex == .index1` | |
| You decide / Other | Let agent choose or custom description | |

**User's choice:** Any connected controller (Recommended)
**Notes:** Great for couch co-op and hot-swapping when a controller battery dies.

### Sleep/wake and Bluetooth reconnect feedback
| Option | Description | Selected |
|--------|-------------|----------|
| Silent menu-bar icon & popover update (Recommended) | No extra macOS Notifications permission required; subtle HUD toasts come in Phase 2 | ✓ |
| macOS Notification Center banner | Post `UNUserNotificationCenter` banner on every reconnect | |
| You decide / Other | Let agent choose or custom description | |

**User's choice:** Silent menu-bar icon & popover update (Recommended)
**Notes:** Keeps Phase 1 zero-friction on macOS permissions.

---

## Local Mac Mini Dev Workflow & App Identity

### Mac mini testing and CI workflow
| Option | Description | Selected |
|--------|-------------|----------|
| Both local Mac mini scripts + GitHub Actions CI (Recommended) | `./scripts/setup-dev-cert.sh` + `./scripts/dev-run.sh` with persistent `MacGameBarDev` Keychain cert AND GitHub Actions `swift test` + `.app.zip` artifact | ✓ |
| Local scripts only | Defer CI to Phase 6 | |
| GitHub Actions artifacts only | Download CI builds without local Xcode | |
| Other | Custom workflow | |

**User's choice:** Both local Mac mini scripts + GitHub Actions CI (Recommended)
**Notes:** Prevents TCC CDHash resets on local M3 Mac mini testing while catching build/test regressions automatically on every Windows push.

### Bundle Identifier and open-source license
| Option | Description | Selected |
|--------|-------------|----------|
| `com.macgamebar.MacGameBar` + MIT License (Recommended) | Neutral community bundle ID and permissive MIT license | ✓ |
| `io.github.<user>.MacGameBar` + MIT License | Personal GitHub namespace | |
| `com.macgamebar.MacGameBar` + Apache-2.0 or GPL-3.0 | Alternative OSI licenses | |
| Other | Custom Bundle ID / license | |

**User's choice:** `com.macgamebar.MacGameBar` + MIT License (Recommended)
**Notes:** Standard open-source macOS project defaults.

---

## the agent's Discretion

- Internal SwiftPM module file structure inside `Packages/MacGameBarCore` and `project.yml` layout
- Exact SF Symbol variant and popover visual spacing
- 50ms cross-layer deduplication implementation details between `GCController` and passive `IOHIDManager`

## Deferred Ideas

None — discussion stayed within phase scope.
