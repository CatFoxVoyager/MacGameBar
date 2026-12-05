#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$REPO_ROOT"

echo "=== 1. Validate Plists & Entitlements ==="
plutil -lint App/Info.plist App/MacGameBar.entitlements
if ! grep -Fq "<key>LSUIElement</key>" App/Info.plist || ! grep -Fq "<key>CFBundleIconFile</key>" App/Info.plist; then
    echo "ERROR: App/Info.plist is missing required LSUIElement or CFBundleIconFile keys." >&2
    exit 1
fi

echo "=== 2. Validate Shell Scripts ==="
for script in scripts/*.sh; do
    if [[ ! -x "$script" ]]; then
        chmod +x "$script"
    fi
    bash -n "$script"
done

echo "=== 3. Validate Homebrew Cask & YAML Workflows ==="
ruby -c packaging/homebrew/macgamebar.rb
ruby -ryaml -e 'ARGV.each { |f| YAML.load_file(f) }; puts "YAML_OK"' \
    project.yml .github/workflows/*.yml

echo "=== 4. Verify Version Consistency ==="
./scripts/bump-version.sh --check

echo "=== 5. Static Architecture & Hygiene Guardrails ==="
if grep -rnE '^\s*print\(' Packages/MacGameBar/Sources/; then
    echo "ERROR: Found forbidden print() in Sources (use OSLog Logger instead)." >&2
    exit 1
fi
if grep -rn '@FocusState' Packages/MacGameBar/Sources/; then
    echo "ERROR: Found forbidden @FocusState in Sources (use FocusNavigationEngine instead)." >&2
    exit 1
fi
if grep -rn 'kIOHIDOptionsTypeSeizeDevice' Packages/MacGameBar/Sources/; then
    echo "ERROR: Found forbidden kIOHIDOptionsTypeSeizeDevice (HID capture must remain strictly passive)." >&2
    exit 1
fi
if grep -rn 'activateIgnoringOtherApps' Packages/MacGameBar/Sources/; then
    echo "ERROR: Found deprecated activateIgnoringOtherApps API." >&2
    exit 1
fi

echo "=== 6. Tracked Secret & Artifact Hygiene ==="
if command -v git >/dev/null 2>&1 && git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    FORBIDDEN_TRACKED="$(git ls-files | grep -E '\.(p12|keychain-db|pem|key)$|\.xcodeproj/|^dist/' || true)"
    if [[ -n "$FORBIDDEN_TRACKED" ]]; then
        echo "ERROR: Forbidden sensitive or generated files tracked in git:" >&2
        echo "$FORBIDDEN_TRACKED" >&2
        exit 1
    fi
fi

echo "REPO_VERIFICATION_OK"
