---
phase: 06-guided-onboarding-wizard-open-source-release-packaging
plan: "03"
status: complete
subsystem: release-packaging-and-distribution
tags: [sparkle, xcodegen, dmg, notarization, homebrew-cask, github-actions, ci, readme]

requires:
  - phase: 06-guided-onboarding-wizard-open-source-release-packaging
    provides: Guided First-Run Onboarding Wizard, conditional #if canImport(Sparkle) UpdateService, and 21-suite / 103-test baseline from 06-01 and 06-02
provides:
  - Sparkle 2.10.1 feed/auto-check/public-key-placeholder configuration in App/Info.plist and embed: true SwiftPM declaration in project.yml (leaving Packages/MacGameBar/Package.swift zero-dependency)
  - Executable Unix-LF scripts/release-dmg.sh supporting ad-hoc & Developer ID signing, strict codesign verification, create-dmg with native hdiutil drag-to-Applications DMG fallback, xcrun notarytool/stapler notarization, SHA256SUMS.txt, and Sparkle appcast.xml generation
  - Ruby-validated Apple Silicon macOS >= Sequoia Homebrew Cask formula at packaging/homebrew/macgamebar.rb
  - Automated macos-26 GitHub Actions release workflow (.github/workflows/release.yml) with conditional Developer ID signing/notarization and ad-hoc prerelease DMG fallback
  - Extended CI workflow (.github/workflows/ci.yml) triggering on [main, master] with bash -n, ruby -c, and YAML validation alongside Swift tests, CLT assembly, and XcodeGen arm64 build
  - Comprehensive English open-source root README.md covering features, installation, onboarding/conflict setup, Xbox button map, 3-layer Swift 6 architecture, local Apple Silicon dev workflow, release packaging, and MIT license
  - Live Apple Silicon Mac mini end-to-end verification of dist/MacGameBar-0.1.0-arm64.dmg, dist/SHA256SUMS.txt, and dist/appcast.xml
affects: []

actuals:
  tokens: 9896
  tasks: 2
  commits: 2
plan_head_before: "56b293ce26f740be5e4a407d80b639016d20a652"
plan_head_after: "6baa71f6a430d59042184fef0856fc8688cd7879"

tech-stack:
  added: [Sparkle 2.10.1 (XcodeGen app target only; Packages/MacGameBar/Package.swift remains zero-dependency)]
  patterns:
    - "Dual-mode DMG packaging preferring create-dmg with automatic stock macOS hdiutil UDZO + /Applications symlink fallback and hdiutil verify integrity check"
    - "Zero-secret-in-repo release pipeline passing signing certificates, Apple notary credentials, and Sparkle EdDSA keys exclusively via workflow env: and temporary 0600 files / Keychains cleaned up in trap EXIT and if: always()"
    - "Strict dual-build separation: zero-dependency SwiftPM CLT package for offline/fast unit tests and local builds vs. XcodeGen project.yml embedding Sparkle.framework into Release .app bundles"

key-files:
  created:
    - scripts/release-dmg.sh
    - packaging/homebrew/macgamebar.rb
    - .github/workflows/release.yml
    - README.md
  modified:
    - App/Info.plist
    - project.yml
    - .github/workflows/ci.yml

key-decisions:
  - "Declared Sparkle 2.10.1 (embed: true) exclusively in project.yml while keeping Packages/MacGameBar/Package.swift strictly dependencies: [] so CLT-only Apple Silicon builds and swift test remain zero-dependency"
  - "Included automatic hdiutil UDZO drag-to-Applications fallback and hdiutil verify inside scripts/release-dmg.sh so release DMG packaging works reliably on headless SSH/CI and stock macOS without requiring Homebrew create-dmg"
  - "Structured .github/workflows/release.yml to import base64 Developer ID P12 certificates into an isolated RUNNER_TEMP Keychain cleaned up in if: always(), automatically falling back to an ad-hoc prerelease DMG when signing secrets are absent"

patterns-established:
  - "Appcast generation computes exact stat -f%z DMG byte size, RFC-2822 UTC pubDate, and Sparkle 2 RSS enclosure metadata, signing via sign_update when available or emitting a valid xmllint-verified unsigned template with explicit stderr warning"
  - "All packaging scripts, plists, YAML workflows, Homebrew Cask formula, and docs maintain strict Unix LF without UTF-8 BOM and are linted continuously on push/PR in ci.yml"

requirements-completed: [ONBD-02]

duration: 8min
completed: 2026-12-03
---

# Phase 6 Plan 03: Open-Source Release Packaging, Sparkle, CI/Release Workflows & Documentation Summary

**Sparkle 2.10.1 plist/XcodeGen integration, executable dual-mode `scripts/release-dmg.sh` (ad-hoc/Developer ID/notarytool/DMG/SHA256SUMS/appcast.xml), Apple Silicon Homebrew Cask formula, macos-26 GitHub Actions CI & release workflows, and root `README.md` — verified end-to-end live on Apple Silicon Mac mini (`103/103` tests, `0` warnings, `hdiutil verify` VALID DMG, `shasum -c` OK, `xmllint` OK)**

## Performance

- **Duration:** 8 min
- **Started:** 2026-12-03T13:19:25Z
- **Completed:** 2026-12-03T13:27:08Z
- **Tasks:** 2
- **Files modified:** 7

## Accomplishments

- Extended `App/Info.plist` with Sparkle auto-update metadata (`SUFeedURL`, `SUEnableAutomaticChecks = true`, and documented `SUPublicEDKey` placeholder `REPLACE_WITH_SPARKLE_PUBLIC_ED25519_KEY`) without hardcoding any secrets.
- Updated `project.yml` to declare `Sparkle` (`https://github.com/sparkle-project/Sparkle`, `from: 2.10.1`) with `embed: true` on the `MacGameBar` application target while keeping `Packages/MacGameBar/Package.swift` strictly zero-dependency (`dependencies: []`).
- Built executable (`100755`, Unix LF) `scripts/release-dmg.sh` supporting semver validation, pre-built `--app-path` or SwiftPM CLT Release `arm64` builds, `PlistBuddy` version stamping, ad-hoc (`--adhoc`) and Developer ID (`--options runtime --timestamp`) code signing, strict `codesign --verify --deep --strict --verbose=2`, drag-to-Applications DMG creation (`create-dmg` with automatic stock `hdiutil create -format UDZO` + `/Applications` symlink fallback + `hdiutil verify`), optional `xcrun notarytool submit --wait` + `xcrun stapler staple`, `SHA256SUMS.txt`, and `xmllint`-validated Sparkle `appcast.xml` generation.
- Created Ruby-validated Apple Silicon Homebrew Cask formula `packaging/homebrew/macgamebar.rb` (`arch arm: "arm64"`, `depends_on macos: ">= :sequoia"`, GitHub Releases DMG URL, `app "MacGameBar.app"`, `zap` cleanup stanza).
- Added `.github/workflows/release.yml` for `v*.*.*` tags and `workflow_dispatch` on `macos-26` with isolated temporary Keychain handling (`if: always()` cleanup), conditional Developer ID signing/notarization or ad-hoc prerelease DMG fallback, artifact upload, and GitHub Release publishing.
- Updated `.github/workflows/ci.yml` to trigger on `[main, master]` and validate `scripts/release-dmg.sh` (`bash -n`), `packaging/homebrew/macgamebar.rb` (`ruby -c`), and `project.yml`/workflow YAML alongside `plutil -lint`, `swift test`, CLT bundle assembly, and XcodeGen `arm64` build.
- Wrote comprehensive English root `README.md` documenting overview, features, system requirements, Homebrew/DMG installation with Gatekeeper ad-hoc note, 4-step Onboarding & Guide conflict setup, complete Xbox controller button map, 3-layer Swift 6 architecture, local Apple Silicon dev workflow, release packaging/Sparkle configuration, and MIT license.
- Executed the complete live verification gate on `macmini` (`Apple M2`, `macOS 27.2.1`, `Apple Swift 6.1.2`, `MacOSX15.5.sdk`):
  - `plutil -lint App/Info.plist App/MacGameBar.entitlements` → `OK`
  - `bash -n scripts/setup-dev-cert.sh scripts/dev-run.sh scripts/tcc-reset.sh scripts/release-dmg.sh` → `BASH_OK`
  - `ruby -c packaging/homebrew/macgamebar.rb` → `Syntax OK`
  - `ruby -ryaml` on `project.yml`, `.github/workflows/ci.yml`, `.github/workflows/release.yml` → `YAML_OK`
  - `swift test --package-path Packages/MacGameBar` → **103/103 tests passed across 21 suites** (`0.009s`), **0 warnings**
  - `swift build --package-path Packages/MacGameBar --product MacGameBar` → **0 warnings** (`0.16s`)
  - `./scripts/dev-run.sh --build-only --adhoc` & `codesign --verify --verbose=2 dist/MacGameBar.app` → `valid on disk`, `satisfies its Designated Requirement`
  - `./scripts/release-dmg.sh --version 0.1.0 --adhoc --skip-notarize` → built Release `arm64` (`67.73s`, **0 warnings**), produced verified `dist/MacGameBar-0.1.0-arm64.dmg` (`1,844,041 bytes`, `hdiutil verify`: `VALID`), `dist/SHA256SUMS.txt` (`shasum -a 256 -c`: `OK`), and `dist/appcast.xml` (`xmllint --noout`: `XMLLINT_OK`).

## Task Commits

Each task was committed atomically:

1. **Task 1: Configure Sparkle in Info.plist & project.yml, Build scripts/release-dmg.sh, and Create Homebrew Cask Formula** - `a494e60` (`feat`)
2. **Task 2: Add Release Workflow, Update CI Workflow, Write Root README.md, and Execute Full Live Release Packaging Gate on ssh macmini** - `6baa71f` (`feat`)

## Files Created/Modified

- `App/Info.plist` — Added `SUEnableAutomaticChecks`, `SUFeedURL`, and documented `SUPublicEDKey` public-key placeholder.
- `project.yml` — Added `Sparkle` (`from: 2.10.1`) SwiftPM package with `embed: true` on the `MacGameBar` app target.
- `scripts/release-dmg.sh` — Added executable Release arm64 build, signing, strict verification, drag-to-Applications DMG, optional notarization, `SHA256SUMS.txt`, and Sparkle `appcast.xml` packaging script.
- `packaging/homebrew/macgamebar.rb` — Added Apple Silicon `macos: ">= :sequoia"` Homebrew Cask formula with `app` and `zap` stanzas.
- `.github/workflows/release.yml` — Added `macos-26` release automation workflow supporting tagged `v*.*.*` and `workflow_dispatch` releases with conditional Developer ID signing/notarization and ad-hoc prerelease fallback.
- `.github/workflows/ci.yml` — Updated push branches to `[main, master]` and added `release-dmg.sh`, Homebrew Cask `ruby -c`, and YAML validation checks.
- `README.md` — Created comprehensive English open-source user, contributor, architecture, and release documentation.

## Decisions Made

- Kept `Packages/MacGameBar/Package.swift` 100% zero-dependency (`dependencies: []`) and scoped `Sparkle 2.10.1` (`embed: true`) strictly to `project.yml` so Xcode-less SwiftPM CLT development and CI unit testing stay completely self-contained.
- Included `hdiutil verify` directly inside `scripts/release-dmg.sh` alongside automatic fallback from `create-dmg` to native `hdiutil create -format UDZO` over a `/Applications`-symlinked staging folder so every generated DMG is verified on stock macOS without Homebrew dependencies.
- Completed `ONBD-02`, closing all 24/24 v1 requirements across Phases 1–6.

## Deviations from Plan

None - plan executed exactly as written.

## Issues Encountered

None.

## User Setup Required

None for local unsigned/ad-hoc builds or CI. For signed/notarized public GitHub Releases and Sparkle auto-updates, maintainers configure the documented repository secrets (`DEVELOPER_ID_CERT_P12`, `DEVELOPER_ID_CERT_PASSWORD`, `DEVELOPER_ID_IDENTITY`, `APPLE_ID`, `APPLE_TEAM_ID`, `APPLE_APP_PASSWORD`, `SPARKLE_ED_KEY`) and replace `SUPublicEDKey` in `App/Info.plist` with their generated public Ed25519 key (see `README.md`).

## Next Phase Readiness

- All 3 plans of Phase 6 (`06-01`, `06-02`, `06-03`) and all 20/20 v1 plans across Phases 1–6 are executed and verified on Apple Silicon hardware.
- Ready for Phase 6 verification and v1 milestone audit.

## Self-Check: PASSED
