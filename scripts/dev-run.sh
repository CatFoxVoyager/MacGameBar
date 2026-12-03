#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

BUILD_ONLY=false
FORCE_ADHOC=false
CONFIG="debug"

usage() {
    cat << EOF
Usage: $(basename "$0") [--build-only] [--adhoc] [--release]

Options:
  --build-only  Build, assemble, and sign dist/MacGameBar.app without launching it
  --adhoc       Force ad-hoc (-) code signing (for CI or headless verification)
  --release     Build release configuration instead of debug
  -h, --help    Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --build-only)
            BUILD_ONLY=true
            shift
            ;;
        --adhoc)
            FORCE_ADHOC=true
            shift
            ;;
        --release)
            CONFIG="release"
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Error: Unknown option '$1'" >&2
            usage >&2
            exit 1
            ;;
    esac
done

PACKAGE_PATH="$REPO_ROOT/Packages/MacGameBar"
APP_BUNDLE="$REPO_ROOT/dist/MacGameBar.app"
INFO_PLIST="$REPO_ROOT/App/Info.plist"
ENTITLEMENTS="$REPO_ROOT/App/MacGameBar.entitlements"
DESIRED_IDENTITY="${MACGAMEBAR_SIGN_IDENTITY:-MacGameBarDev}"

echo "Building MacGameBar ($CONFIG) via SwiftPM CLT..."
swift build --package-path "$PACKAGE_PATH" -c "$CONFIG" --product MacGameBar

BIN_DIR="$(swift build --package-path "$PACKAGE_PATH" -c "$CONFIG" --show-bin-path)"
BINARY_PATH="$BIN_DIR/MacGameBar"

if [[ ! -x "$BINARY_PATH" ]]; then
    echo "Error: Built executable not found at '$BINARY_PATH'" >&2
    exit 1
fi

echo "Assembling app bundle at '$APP_BUNDLE'..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"
cp "$BINARY_PATH" "$APP_BUNDLE/Contents/MacOS/MacGameBar"
chmod +x "$APP_BUNDLE/Contents/MacOS/MacGameBar"
cp "$INFO_PLIST" "$APP_BUNDLE/Contents/Info.plist"
if [[ -f "$REPO_ROOT/App/AppIcon.icns" ]]; then
    cp "$REPO_ROOT/App/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
fi
if [[ -f "$REPO_ROOT/Packages/MacGameBar/Sources/MacGameBarUI/Resources/MacGameBarLogo.png" ]]; then
    cp "$REPO_ROOT/Packages/MacGameBar/Sources/MacGameBarUI/Resources/MacGameBarLogo.png" "$APP_BUNDLE/Contents/Resources/MacGameBarLogo.png"
fi
for resource_bundle in "$BIN_DIR"/*.bundle; do
    if [[ -d "$resource_bundle" ]]; then
        ditto "$resource_bundle" "$APP_BUNDLE/Contents/Resources/$(basename "$resource_bundle")"
    fi
done
printf 'APPL????' > "$APP_BUNDLE/Contents/PkgInfo"

if [[ "$FORCE_ADHOC" == "true" ]]; then
    SIGN_ID="-"
    echo "Using ad-hoc (-) signing (--adhoc specified)."
elif security find-identity -v -p codesigning 2>/dev/null | grep -Fq "\"${DESIRED_IDENTITY}\""; then
    SIGN_ID="$DESIRED_IDENTITY"
    echo "Signing with persistent Keychain identity '${SIGN_ID}'."
else
    SIGN_ID="-"
    echo "WARNING: Trusted code-signing identity '${DESIRED_IDENTITY}' not found in Keychain." >&2
    echo "WARNING: Falling back to ad-hoc (-) signing. Ad-hoc rebuilds change CDHash and reset macOS TCC Input Monitoring permissions." >&2
    echo "WARNING: Run './scripts/setup-dev-cert.sh' once to create a persistent local dev certificate." >&2
fi

codesign --force --options runtime \
    --entitlements "$ENTITLEMENTS" \
    --sign "$SIGN_ID" \
    "$APP_BUNDLE"

codesign --verify --verbose=2 "$APP_BUNDLE"

if [[ "$BUILD_ONLY" == "true" ]]; then
    echo "Build and verification complete (--build-only): $APP_BUNDLE"
    exit 0
fi

echo "Launching MacGameBar..."
pkill -x MacGameBar || true
open "$APP_BUNDLE"
