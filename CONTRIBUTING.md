# Contributing to MacGameBar

Thank you for your interest in contributing to **MacGameBar**! Whether you are fixing a macOS controller edge case, improving 10-foot TV UI polish, adding localization, or reporting a bug on your Apple Silicon Mac, contributions are welcome.

## Prerequisites

- **Hardware:** Apple Silicon Mac (`arm64` — M1 / M2 / M3 / M4)
- **OS:** macOS 15.0 Sequoia or newer
- **Toolchain:** Apple Command Line Tools (`swift` 6.0+) — full `Xcode.app` is optional
- **Optional:** `brew install xcodegen` if you prefer developing in Xcode

## Local Development Workflow

1. **Fork and clone** the repository:
   ```bash
   git clone https://github.com/CatFoxVoyager/MacGameBar.git
   cd MacGameBar
   ```
2. **Create a persistent local dev certificate (one-time)** so macOS TCC preserves Input Monitoring & Accessibility permissions across rebuilds:
   ```bash
   ./scripts/setup-dev-cert.sh
   ```
3. **Run repository checks and unit tests:**
   ```bash
   ./scripts/verify-repo.sh
   swift test --package-path Packages/MacGameBar
   ```
4. **Build and launch locally:**
   ```bash
   ./scripts/dev-run.sh
   ```

## Architectural Guardrails

All pull requests must pass `./scripts/verify-repo.sh` and `swift test`:

- **Pure-Swift Core (`MacGameBarCore`):** Keep `Packages/MacGameBar/Package.swift` at `dependencies: []` with Foundation-only, `Sendable` value types and deterministic state machines.
- **Controller-First Focus:** Drive all overlay navigation through `FocusNavigationEngine` — never rely on SwiftUI `@FocusState` inside `.nonactivatingPanel` overlays.
- **Strictly Passive HID:** `IOHIDPassiveSource` must never seize devices (`kIOHIDOptionsTypeSeizeDevice`) and must never match keyboard usage pages.
- **Structured Logging:** Use `os.Logger` (`OSLog`), never `print()`.
- **No Generated Project Files or Secrets:** Never commit `MacGameBar.xcodeproj/`, `dist/`, `.p12`, or `.keychain-db` files.

## Submitting a Pull Request

1. Create a focused branch from `main` (e.g., `feat/my-improvement` or `fix/controller-reconnect`).
2. Add or update Swift Testing unit tests in `Packages/MacGameBar/Tests/MacGameBarCoreTests/`.
3. Verify `./scripts/verify-repo.sh` and `swift test --package-path Packages/MacGameBar` pass with zero warnings.
4. Open a pull request using the PR template and describe how you tested on macOS hardware.

## Reporting Bugs & Feature Ideas

- Open a [Bug Report](https://github.com/CatFoxVoyager/MacGameBar/issues/new?template=bug_report.yml) with your macOS version, Apple Silicon model, and Xbox controller connection type (Bluetooth / USB-C).
- Open a [Feature Request](https://github.com/CatFoxVoyager/MacGameBar/issues/new?template=feature_request.yml) for couch-UX or streaming improvements.
