---
phase: 04-xbox-play-cloud-gaming-remote-play-guide-arbitration
plan: "01"
subsystem: xbox-core
tags: [swift6, foundation, xbox, cloud-gaming, remote-play, guide-arbitration, allowlist, swift-testing]

requires:
  - phase: 03-steam-library-discovery-artwork-one-press-launching
    provides: Foundation-only MacGameBarCore module conventions, GameEcosystem (.xboxCloud, .xboxRemotePlay), AppStateMachine, and 14-suite / 69-test baseline
provides:
  - Pure-Swift XboxPlayModels (XboxStreamMode, XboxStreamingBackendKind, ChromiumBrowserBrand, InstalledChromiumBrowser, XboxRuntimeEnvironment, ResolvedXboxBackend, XboxBackendSelectionResult, XboxActiveStreamSession, RemotePlayDiagnosticState, XboxSessionRunnerError, XboxSessionRunning protocol, and strict HTTPS XboxAllowedDomainPolicy)
  - Deterministic XboxBackendSelectionPolicy prioritizing Edge -> Chrome -> Brave -> Chromium under .auto with automatic Built-in WebKit fallback when zero Chromium browsers are installed
  - Context-aware GuideArbitrationPolicy and AppStateMachine.handleTrigger(_:at:activeXboxStream:) integration passing short Guide through inside hidden Xbox streams while summoning via long Guide or fallback chord and dismissing on any trigger when visible
  - Extended AgentSettings persisting xboxBackendKind (.auto) and showXboxGuideHint (true) with 100% Phase 1-3 backward compatibility
  - 14 new Swift Testing tests across XboxBackendSelectionTests, GuideArbitrationTests, and XboxDomainPolicyTests (83/83 total tests passing across 17 suites on Apple Silicon)
affects: [04-02, 04-03, phase-5-unified-couch-hub]

actuals:
  tokens: 11172
  tasks: 2
  commits: 2
plan_head_before: "ee66efc36022f22bdb8c5dfa08d2260366552ceb"
plan_head_after: "5e7d083479814f0d07b6d9c9a9b82acffdd8681e"

tech-stack:
  added: []
  patterns:
    - "Foundation-only Sendable Xbox streaming domain models, backend selection policy, and strict HTTPS allowlist inside MacGameBarCore"
    - "Context-aware Guide button arbitration separating short Guide pass-through from long-press Guide and fallback-chord summon during active Xbox streams"
    - "Defense-in-depth URL validation rejecting non-HTTPS schemes, embedded userinfo (URL and URLComponents), control/whitespace hosts, double trailing dots, and lookalike suffixes"

key-files:
  created:
    - Packages/MacGameBar/Sources/MacGameBarCore/Models/XboxPlayModels.swift
    - Packages/MacGameBar/Sources/MacGameBarCore/Xbox/XboxBackendSelectionPolicy.swift
    - Packages/MacGameBar/Sources/MacGameBarCore/Xbox/GuideArbitrationPolicy.swift
    - Packages/MacGameBar/Tests/MacGameBarCoreTests/XboxBackendSelectionTests.swift
    - Packages/MacGameBar/Tests/MacGameBarCoreTests/GuideArbitrationTests.swift
    - Packages/MacGameBar/Tests/MacGameBarCoreTests/XboxDomainPolicyTests.swift
  modified:
    - Packages/MacGameBar/Sources/MacGameBarCore/Models/AgentDiagnostics.swift
    - Packages/MacGameBar/Sources/MacGameBarCore/State/AppStateMachine.swift

key-decisions:
  - "Checked both URL.user/password and URLComponents.user/password in XboxAllowedDomainPolicy while stripping at most a single trailing FQDN dot so malformed or lookalike hosts fail closed"
  - "Defaulted activeXboxStream to nil in AppStateMachine.handleTrigger(_:at:activeXboxStream:) and appended defaulted xboxBackendKind/showXboxGuideHint parameters to AgentSettings.init so all 69 Phase 1-3 tests and callers remain source-compatible"
  - "Kept .auto zero-browser Built-in WebKit resolution as didFallback == false with an explanatory reason string, reserving didFallback == true for explicit .chromiumAppMode or .greenlightSidecar overrides when their runtime is absent"

patterns-established:
  - "XboxSessionRunning protocol isolates Wave 2 macOS Chromium, WKWebView, and Greenlight runners behind a Sendable async interface"
  - "Canonical RemotePlayDiagnosticState factory helpers lock English diagnostic copy for Apple TN3179 Local Network denial, Xbox Sleep wake, and UDP 9002 reachability"

requirements-completed: [XBOX-01, XBOX-02, XBOX-03, XBOX-04]

coverage:
  - id: D1
    description: "XboxPlayModels defines XboxStreamMode launch URLs, XboxStreamingBackendKind, XboxActiveStreamSession, RemotePlayDiagnosticState, XboxSessionRunning, and strict HTTPS XboxAllowedDomainPolicy"
    requirement: "XBOX-01"
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/XboxDomainPolicyTests.swift"
        status: pass
    human_judgment: false
  - id: D2
    description: "RemotePlayDiagnosticState exposes canonical English wake, Local Network permission denied, and UDP 9002 unreachable banner/blocking states alongside Xbox Remote Play URL mapping"
    requirement: "XBOX-02"
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/XboxDomainPolicyTests.swift"
        status: pass
    human_judgment: false
  - id: D3
    description: "XboxBackendSelectionPolicy prioritizes Edge -> Chrome -> Brave -> Chromium under .auto with seamless zero-browser Built-in WebKit fallback and explicit override diagnostics"
    requirement: "XBOX-03"
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/XboxBackendSelectionTests.swift"
        status: pass
    human_judgment: false
  - id: D4
    description: "GuideArbitrationPolicy and AppStateMachine pass short Guide through inside hidden active Xbox streams while summoning on long Guide or fallback chord and dismissing cleanly when visible"
    requirement: "XBOX-04"
    verification:
      - kind: unit
        ref: "Packages/MacGameBar/Tests/MacGameBarCoreTests/GuideArbitrationTests.swift"
        status: pass
    human_judgment: false

duration: 4min
completed: 2026-12-03
status: complete
---

# Phase 4 Plan 01: Pure-Swift Xbox Play Models, Backend Selection Policy & Guide Arbitration Summary

**Pure-Swift Foundation-only `XboxPlayModels` with strict HTTPS `XboxAllowedDomainPolicy`, deterministic `XboxBackendSelectionPolicy` (Edge -> Chrome -> Brave -> Chromium -> WebKit), context-aware `GuideArbitrationPolicy` integrated into `AppStateMachine`, extended `AgentSettings`, and 14 new Swift Testing tests passing 83/83 across 17 suites on Apple Silicon.**

## Performance

- **Duration:** 4 min
- **Started:** 2026-12-03T11:46:31Z
- **Completed:** 2026-12-03T11:50:34Z
- **Tasks:** 2
- **Files modified:** 8 (6 created, 2 modified)

## Accomplishments
- Implemented pure-Swift, Foundation-only `XboxPlayModels.swift` defining `XboxStreamMode` (`.cloudGaming` -> `https://www.xbox.com/play`, `.remotePlay` -> `https://www.xbox.com/remoteplay`), `XboxStreamingBackendKind`, `ChromiumBrowserBrand`, `InstalledChromiumBrowser`, `XboxRuntimeEnvironment`, `ResolvedXboxBackend`, `XboxBackendSelectionResult`, `XboxActiveStreamSession`, `RemotePlayDiagnosticState` (with canonical D-05 English factory helpers), `XboxSessionRunnerError`, `XboxSessionRunning`, and `XboxAllowedDomainPolicy` (`T-04-01`, `T-04-01-SC`).
- Built `XboxBackendSelectionPolicy.swift` enforcing `.auto` Chromium priority order (`Edge` -> `Chrome` -> `Brave` -> `Chromium`) with zero-browser automatic Built-in WebKit resolution (`didFallback == false`) and explicit `.chromiumAppMode` / `.greenlightSidecar` unavailable fallback diagnostics (`didFallback == true`).
- Built `GuideArbitrationPolicy.swift` and integrated `activeXboxStream: XboxActiveStreamSession? = nil` into `AppStateMachine.handleTrigger(_:at:activeXboxStream:)` so short Guide passes through inside hidden Xbox Cloud/Remote Play streams without mutating presentation or drain state, while long Guide and fallback chord summon MacGameBar and any trigger or `B` dismisses cleanly when visible (`T-04-02`).
- Extended `AgentSettings` with `xboxBackendKind` (default `.auto`) and `showXboxGuideHint` (default `true`) preserving 100% compatibility with all existing Phase 1–3 callers and tests.
- Added 3 Swift Testing suites (`XboxBackendSelectionTests`, `GuideArbitrationTests`, `XboxDomainPolicyTests`) verified live on `ssh macmini` with **83/83 tests across 17 suites** passing in `0.012s` and clean `MacGameBar` product build with 0 warnings under Swift 6.1.2.

## Task Commits

Each task was committed atomically:

1. **Task 1: Implement Pure-Swift XboxPlayModels, XboxBackendSelectionPolicy, GuideArbitrationPolicy, AgentSettings & AppStateMachine Arbitration** - `52a357a` (feat)
2. **Task 2: Add Swift Testing Suites for XboxBackendSelectionPolicy, GuideArbitrationPolicy & XboxAllowedDomainPolicy** - `5e7d083` (test)

## Files Created/Modified
- `Packages/MacGameBar/Sources/MacGameBarCore/Models/XboxPlayModels.swift` - Pure-Swift Xbox streaming models, `XboxSessionRunning` protocol, `RemotePlayDiagnosticState`, and strict HTTPS `XboxAllowedDomainPolicy`.
- `Packages/MacGameBar/Sources/MacGameBarCore/Xbox/XboxBackendSelectionPolicy.swift` - Deterministic Chromium priority order and Built-in WebKit fallback resolver.
- `Packages/MacGameBar/Sources/MacGameBarCore/Xbox/GuideArbitrationPolicy.swift` - Context-aware Guide button decision matrix (`summonOverlay`, `dismissOverlay`, `passThroughToXboxStream`).
- `Packages/MacGameBar/Sources/MacGameBarCore/Models/AgentDiagnostics.swift` - Added `xboxBackendKind` and `showXboxGuideHint` to `AgentSettings` with backward-compatible initializer defaults.
- `Packages/MacGameBar/Sources/MacGameBarCore/State/AppStateMachine.swift` - Routed `handleTrigger(_:at:activeXboxStream:)` through `GuideArbitrationPolicy.decide`.
- `Packages/MacGameBar/Tests/MacGameBarCoreTests/XboxBackendSelectionTests.swift` - 6 Swift Testing cases verifying `.auto` Chromium cascade, zero-browser WebKit selection, explicit overrides, unavailable fallbacks, and persisted raw-value decoding.
- `Packages/MacGameBar/Tests/MacGameBarCoreTests/GuideArbitrationTests.swift` - 4 Swift Testing cases covering the exhaustive arbitration matrix and end-to-end `AppStateMachine` pass-through, summon, and dismissal behavior.
- `Packages/MacGameBar/Tests/MacGameBarCoreTests/XboxDomainPolicyTests.swift` - 4 Swift Testing cases verifying `XboxStreamMode` URLs, strict HTTPS root/subdomain allowlisting, adversarial URL rejection, `AgentSettings` defaults, and `RemotePlayDiagnosticState` helpers.

## Decisions Made
- Checked both `URL.user`/`password` and `URLComponents.user`/`password` in `XboxAllowedDomainPolicy.isAllowedURL` while stripping at most a single trailing FQDN dot so malformed or lookalike hosts always fail closed.
- Kept `activeXboxStream` defaulted to `nil` in `AppStateMachine.handleTrigger(_:at:activeXboxStream:)` and appended defaulted `xboxBackendKind`/`showXboxGuideHint` parameters to `AgentSettings.init` so all 69 Phase 1–3 tests and callers continue compiling untouched.
- Treated `.auto` resolving to `.wkWebView` when zero Chromium browsers are installed as `didFallback == false` with a clear informational note, reserving `didFallback == true` for explicit `.chromiumAppMode` or `.greenlightSidecar` requests when the requested runtime is unavailable.

## Deviations from Plan

None - plan executed exactly as written.

## Issues Encountered

None - all targets compiled on the first attempt with zero Swift 6.1.2 warnings and all 83 tests across 17 suites passed live on `ssh macmini`.

## User Setup Required

None - no external service configuration required.

## Next Phase Readiness
- Wave 2 (`04-02-PLAN.md`) can now implement `ChromiumBrowserDetector`, `ChromiumAppModeSessionRunner`, hardened `WKWebViewSessionRunner`, `GreenlightSidecarRunner`, `RemotePlayDiagnosticsService`, and `AgentCoordinator` Xbox session/arbitration wiring directly against these locked `MacGameBarCore` contracts.

## Self-Check: PASSED

- Verified all 6 created files and 2 modified files exist on disk with LF line endings, zero `print()`, and Foundation-only imports in `MacGameBarCore`.
- Verified task commits `52a357a` and `5e7d083` are ancestors of `HEAD`.
- Verified `swift test --package-path Packages/MacGameBar` (83/83 tests across 17 suites) and `swift build --package-path Packages/MacGameBar --product MacGameBar` pass with 0 warnings on Apple Silicon `macmini`.

---
*Phase: 04-xbox-play-cloud-gaming-remote-play-guide-arbitration*
*Completed: 2026-12-03*
