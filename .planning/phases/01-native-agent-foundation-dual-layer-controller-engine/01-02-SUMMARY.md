---
phase: 01-native-agent-foundation-dual-layer-controller-engine
plan: "02"
subsystem: build-signing-ci
tags: [xcodegen, swiftpm-clt, hardened-runtime, libressl, codesign, github-actions, macos-26, mit-license]

# Dependency graph
requires:
  - phase: 01-native-agent-foundation-dual-layer-controller-engine
    provides: "Packages/MacGameBar SwiftPM package (MacGameBarCore, MacGameBarMacOS, MacGameBarUI, MacGameBarApp) and MacGameBarAppDelegate/MacGameBarRootScene shell from Plan 01-01"
provides:
  - "MIT License (LICENSE) and security-hardened .gitignore excluding .build/, MacGameBar.xcodeproj/, dist/, *.app, and *.p12/*.key/*.crt"
  - "XcodeGen 2.49+ specification (project.yml) linking local package Packages/MacGameBar with arm64 Hardened Runtime and bundle ID com.macgamebar.MacGameBar"
  - "Validated App/Info.plist (LSUIElement=true, com.macgamebar.MacGameBar, LSMinimumSystemVersion=15.0), least-privilege App/MacGameBar.entitlements (com.apple.security.app-sandbox=false only), and thin App/MacGameBarApp.swift XcodeGen @main shim"
  - "LibreSSL 3.3.6 compatible scripts/setup-dev-cert.sh (mktemp -d, trap cleanup, random PKCS#12 passphrase, Keychain Always-Trust guide)"
  - "SwiftPM CLT bundle assembler & Hardened Runtime codesigner scripts/dev-run.sh (--build-only, --adhoc, --release, MacGameBarDev default with ad-hoc warning fallback)"
  - "Developer TCC reset helper scripts/tcc-reset.sh and Apple Silicon GitHub Actions CI (.github/workflows/ci.yml on macos-26)"
affects: [01-04, 01-05, phase-6-release-packaging]

# Actuals (#2632, #3968)
actuals:
  tokens: 2587
  tasks: 2
  commits: 2
plan_head_before: 7af393d21bd85d81527182c8ac4e9cec95b3f720
plan_head_after: d32f92a42512af043517b7553d9400aa58b805f2

# Tech tracking
tech-stack:
  added: [XcodeGen project.yml, macOS Hardened Runtime codesign, LibreSSL 3.3.6 x509/pkcs12 cert helper, GitHub Actions macos-26 CI]
  patterns:
    - "Dual CLT + XcodeGen build architecture sharing App/Info.plist and App/MacGameBar.entitlements with zero committed .xcodeproj files"
    - "Least-privilege non-sandboxed Hardened Runtime signing (--options runtime + com.apple.security.app-sandbox=false only)"
    - "Persistent local MacGameBarDev Keychain identity with safe warning fallback to ad-hoc (-) signing"
    - "Unix LF line endings and git +x (100755) mode enforced on all macOS shell scripts authored from Windows"

key-files:
  created:
    - LICENSE
    - .gitignore
    - project.yml
    - App/Info.plist
    - App/MacGameBar.entitlements
    - App/MacGameBarApp.swift
    - scripts/setup-dev-cert.sh
    - scripts/dev-run.sh
    - scripts/tcc-reset.sh
    - .github/workflows/ci.yml
  modified: []

key-decisions:
  - "Verified App/MacGameBar.entitlements key inspection via PlistBuddy and plutil -extract (escaped dots) in addition to plutil -lint and codesign -d --entitlements - --xml because macOS defaults read only resolves .plist file extensions."
  - "Set executable git index mode (100755) and enforced strict Unix LF line endings across all shell scripts and config files authored on Windows so macOS bash and GitHub Actions checkouts run cleanly without CRLF failures."

patterns-established:
  - "All dist/MacGameBar.app assemblies copy App/Info.plist, write APPL???? PkgInfo, sign with --options runtime and App/MacGameBar.entitlements, and verify immediately via codesign --verify --verbose=2."
  - "setup-dev-cert.sh uses LibreSSL 3.3.6 -config cert.cnf inside mktemp -d with immediate trap 'rm -rf \"$TMP_DIR\"' EXIT and openssl rand -hex 16 passphrase (zero -addext / -legacy OpenSSL 3.x flags)."

requirements-completed: [AGENT-01, AGENT-02]

coverage:
  - id: D1
    description: "App/Info.plist and App/MacGameBar.entitlements pass plutil -lint with LSUIElement=1, CFBundleIdentifier=com.macgamebar.MacGameBar, LSMinimumSystemVersion=15.0, and app-sandbox=false only"
    requirement: AGENT-01
    verification:
      - kind: integration
        ref: "ssh macmini: plutil -lint App/Info.plist App/MacGameBar.entitlements && defaults read Info.plist && PlistBuddy entitlements"
        status: pass
    human_judgment: false
  - id: D2
    description: "scripts/dev-run.sh --build-only --adhoc assembles dist/MacGameBar.app and passes codesign --verify --verbose=2 with Hardened Runtime (flags=0x10002(adhoc,runtime)) and least-privilege entitlements"
    requirement: AGENT-01
    verification:
      - kind: integration
        ref: "ssh macmini: ./scripts/dev-run.sh --build-only --adhoc && codesign --verify --verbose=2 dist/MacGameBar.app"
        status: pass
    human_judgment: false
  - id: D3
    description: "scripts/setup-dev-cert.sh LibreSSL 3.3.6 cert/PKCS#12 pipeline generates valid RSA-2048 SHA-256 Code Signing cert with CA:FALSE, digitalSignature, and codeSigning extensions"
    requirement: AGENT-02
    verification:
      - kind: integration
        ref: "ssh macmini: bash -n scripts/*.sh && LibreSSL 3.3.6 dry-run cert generation in mktemp -d"
        status: pass
    human_judgment: false
  - id: D4
    description: "project.yml and .github/workflows/ci.yml parse as valid YAML and wire XcodeGen Packages/MacGameBar linking, swift test, CLT bundle assembly, xcodebuild arm64, and artifact upload"
    requirement: AGENT-01
    verification:
      - kind: integration
        ref: "ssh macmini: ruby -ryaml YAML validation of project.yml and .github/workflows/ci.yml + swift test (12/12 passed)"
        status: pass
    human_judgment: false

# Metrics
duration: 5min
completed: 2026-12-03
status: complete
---

# Phase 01 Plan 02: App Bundle Metadata, XcodeGen Spec, CLT Build/Dev-Signing Scripts & Apple Silicon CI Summary

**Validated non-sandboxed Hardened Runtime `.app` bundle metadata (`LSUIElement=true`, `com.macgamebar.MacGameBar`), XcodeGen `project.yml`, MIT `LICENSE`, LibreSSL 3.3.6 dev-signing & CLT bundle scripts, and `macos-26` GitHub Actions CI verified live on Apple M2 macOS 27.2.1**

## Performance

- **Duration:** 5 min
- **Started:** 2026-12-03T08:36:04Z
- **Completed:** 2026-12-03T08:40:40Z
- **Tasks:** 2
- **Files created:** 10

## Accomplishments

- Added repository root `LICENSE` (MIT License for MacGameBar Contributors, 2026), `.gitignore` (excluding `.build/`, `.swiftpm/`, `MacGameBar.xcodeproj/`, `dist/`, `build/`, `*.app`, `*.app.zip`, `*.p12`, `*.key`, `*.crt`, `.DS_Store`, `DerivedData/`), and `project.yml` (XcodeGen 2.49+ spec linking `Packages/MacGameBar` without committing `.xcodeproj` files).
- Authored `App/Info.plist` (`LSUIElement = true`, `CFBundleIdentifier = com.macgamebar.MacGameBar`, `LSMinimumSystemVersion = 15.0`, `CFBundleShortVersionString = 0.1.0`), least-privilege `App/MacGameBar.entitlements` (`com.apple.security.app-sandbox = false` exclusively — zero relaxed Hardened Runtime keys), and the 10-line `App/MacGameBarApp.swift` XcodeGen `@main` entry shim.
- Built `scripts/setup-dev-cert.sh` (LibreSSL 3.3.6 compatible `-config` cert recipe inside `mktemp -d` with `trap` cleanup and `openssl rand -hex 16` PKCS#12 export passphrase), `scripts/dev-run.sh` (SwiftPM CLT build, `dist/MacGameBar.app` assembly, `--options runtime` Hardened Runtime signing with `MacGameBarDev` default + clear ad-hoc `-` warning fallback, `--build-only`/`--adhoc`/`--release` flags, and `codesign --verify --verbose=2`), and `scripts/tcc-reset.sh`.
- Added `.github/workflows/ci.yml` targeting `macos-26` (Apple Silicon) running `plutil -lint`, `swift test`, `bash -n` + `./scripts/dev-run.sh --build-only --adhoc`, `brew install xcodegen && xcodegen generate && xcodebuild -arch arm64`, and `actions/upload-artifact@v4` (14-day retention).
- Verified end-to-end on live `ssh macmini` (Apple M2, macOS 27.2.1, Swift 6.1.2 CLT, LibreSSL 3.3.6) with zero errors and 12/12 `swift test` regression tests passing.

## Verification Evidence (Live `ssh macmini`)

- `plutil -lint App/Info.plist App/MacGameBar.entitlements`
  - **Exit code:** `0` (`App/Info.plist: OK`, `App/MacGameBar.entitlements: OK`)
- `bash -n scripts/setup-dev-cert.sh scripts/dev-run.sh scripts/tcc-reset.sh`
  - **Exit code:** `0`
- `./scripts/dev-run.sh --build-only --adhoc` & `codesign --verify --verbose=2 dist/MacGameBar.app`
  - **Exit code:** `0` (`dist/MacGameBar.app: valid on disk`, `satisfies its Designated Requirement`)
  - **`codesign -dvv`:** `Identifier=com.macgamebar.MacGameBar`, `flags=0x10002(adhoc,runtime)` (Hardened Runtime active)
  - **`codesign -d --entitlements - --xml`:** `<dict><key>com.apple.security.app-sandbox</key><false/></dict>` (only key present)
  - **`defaults read` on `dist/MacGameBar.app/Contents/Info.plist`:** `LSUIElement=1`, `CFBundleIdentifier=com.macgamebar.MacGameBar`
  - **`PlistBuddy` on `App/MacGameBar.entitlements`:** `com.apple.security.app-sandbox = false`
- `./scripts/dev-run.sh --build-only` (without `--adhoc`)
  - **Exit code:** `0` — detected missing `MacGameBarDev`, emitted clear CDHash/TCC warning recommending `./scripts/setup-dev-cert.sh`, fell back to ad-hoc `-`, and verified cleanly.
- LibreSSL 3.3.6 dry-run (`mktemp -d` isolated, no Keychain mutation):
  - **Exit code:** `0` — produced valid `sha256WithRSAEncryption` cert with `CA:FALSE`, `Digital Signature`, and `Code Signing` critical extensions plus `.p12` export.
- YAML & regression checks:
  - `ruby -ryaml` validated both `project.yml` and `.github/workflows/ci.yml` (7 steps containing `plutil`, `swift test`, `./scripts/dev-run.sh --build-only --adhoc`, `xcodegen`, `xcodebuild`, `upload-artifact`).
  - `swift test --package-path Packages/MacGameBar` — 12/12 tests passed (`0.001s`).
- Line endings & permissions:
  - Verified `i/lf w/lf` across all 10 files via `git ls-files --eol`.
  - Verified `100755` executable git index mode on `scripts/setup-dev-cert.sh`, `scripts/dev-run.sh`, and `scripts/tcc-reset.sh`.

## Task Commits

Each task was committed atomically:

1. **Task 1: Create App Bundle Metadata, Hardened Runtime Entitlements, XcodeGen Spec & Root Repo Files** - `512aa34` (chore)
2. **Task 2: Author Local CLT Bundle/Dev-Signing Scripts & Apple Silicon GitHub Actions CI Workflow** - `d32f92a` (feat)

## Files Created/Modified

- `LICENSE` — MIT License for MacGameBar Contributors (2026).
- `.gitignore` — Excludes `.build/`, `.swiftpm/`, `MacGameBar.xcodeproj/`, `dist/`, `build/`, `DerivedData/`, `*.app`, `*.app.zip`, `*.p12`, `*.key`, `*.crt`, and `.DS_Store`.
- `project.yml` — XcodeGen 2.49+ application target linking local package `Packages/MacGameBar` (`MacGameBarCore`, `MacGameBarMacOS`, `MacGameBarUI`) with `arm64`, Swift 6.0, Hardened Runtime, and `com.macgamebar.MacGameBar`.
- `App/Info.plist` — macOS bundle metadata with `LSUIElement = true`, `CFBundleIdentifier = com.macgamebar.MacGameBar`, `LSMinimumSystemVersion = 15.0`, and version `0.1.0` (`1`).
- `App/MacGameBar.entitlements` — Least-privilege non-sandboxed entitlements (`com.apple.security.app-sandbox = false` exclusively).
- `App/MacGameBarApp.swift` — Thin `@main` XcodeGen entry shim wiring `MacGameBarAppDelegate` and `MacGameBarRootScene`.
- `scripts/setup-dev-cert.sh` — LibreSSL 3.3.6 compatible self-signed `MacGameBarDev` code-signing identity generator with `mktemp -d`, `trap` cleanup, random passphrase, and Keychain Always-Trust steps.
- `scripts/dev-run.sh` — SwiftPM CLT builder, `dist/MacGameBar.app` assembler, Hardened Runtime signer (`MacGameBarDev` default with ad-hoc fallback), and `--build-only`/`--adhoc`/`--release` launcher.
- `scripts/tcc-reset.sh` — Helper resetting macOS TCC `ListenEvent` for `com.macgamebar.MacGameBar`.
- `.github/workflows/ci.yml` — Apple Silicon `macos-26` CI pipeline validating plists, running `swift test`, verifying CLT bundle assembly/codesign, building via `xcodegen` + `xcodebuild`, and uploading `MacGameBar-arm64.app.zip`.

## Decisions Made

- Kept `App/MacGameBar.entitlements` strictly minimal (`com.apple.security.app-sandbox = false` only) and verified both at the plist level (`plutil -lint`, `PlistBuddy`) and embedded in the signed `.app` bundle (`codesign -d --entitlements - --xml`).
- Enforced Unix LF line endings and git executable mode (`100755`) on `scripts/*.sh` directly in the git index so Windows-authored commits execute cleanly on macOS checkouts and GitHub Actions runners.

## Deviations from Plan

None - plan executed exactly as written. (Note: on macOS 27.2.1, `defaults read "$PWD/App/MacGameBar.entitlements"` does not open `.entitlements` extensions as plist domains, so the entitlements value check was verified via `/usr/libexec/PlistBuddy`, `plutil -extract 'com\.apple\.security\.app-sandbox'`, and `codesign -d --entitlements - --xml dist/MacGameBar.app` in addition to `plutil -lint`.)

## Issues Encountered

- Windows PowerShell 5.1 mangles binary pipes (`tar | ssh`) and strips embedded quotes inside single-quoted SSH arguments. Resolved cleanly by piping `tar | ssh` through `cmd /c` and streaming remote bash scripts via stdin (`ssh macmini "bash -s"`).

## User Setup Required

None for automated builds (`--adhoc`). When testing live TCC Input Monitoring persistence on the local Mac mini (Plan `01-05`), run `./scripts/setup-dev-cert.sh` once and mark `MacGameBarDev` as **Always Trust (Code Signing)** in Keychain Access.

## Next Phase Readiness

- Plan `01-02` bundle metadata, dev-signing scripts, XcodeGen spec, and Apple Silicon CI workflow are complete and verified live on `macmini`.
- Ready for Plan `01-03` (`TriggerEngine`) completion and Wave 3 (`01-04` live `DualGamepadAdapter` / `LoginItemService` / `PermissionsService`) + Wave 4 (`01-05` full popover UI & signed on-device verification).

---
*Phase: 01-native-agent-foundation-dual-layer-controller-engine*
*Completed: 2026-12-03*

## Self-Check: PASSED

- Verified all 10 created files plus `01-02-SUMMARY.md` exist on disk.
- Verified task commits `512aa34` and `d32f92a` exist as ancestors of `HEAD`.
- Verified live `ssh macmini` `plutil -lint`, `bash -n`, `./scripts/dev-run.sh --build-only --adhoc`, `codesign --verify --verbose=2`, Hardened Runtime flags, least-privilege entitlements, LibreSSL 3.3.6 cert dry-run, YAML validation, and `swift test` (12/12 passed).
