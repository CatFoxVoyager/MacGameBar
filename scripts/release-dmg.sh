#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

PACKAGE_PATH="$REPO_ROOT/Packages/MacGameBar"
INFO_PLIST="$REPO_ROOT/App/Info.plist"
ENTITLEMENTS="$REPO_ROOT/App/MacGameBar.entitlements"
DIST_DIR="$REPO_ROOT/dist"
APP_BUNDLE="$DIST_DIR/MacGameBar.app"

VERSION=""
BUILD_NUMBER=""
APP_PATH=""
ADHOC=false
LOCAL_SIGN=false
LOCAL_SIGN_IDENTITY="${MACGAMEBAR_LOCAL_SIGN_IDENTITY:-MacGameBar Local Dev}"
LOCAL_SIGN_DIR="${MACGAMEBAR_LOCAL_SIGN_DIR:-$HOME/.config/macgamebar/local-dev-signing}"
LOCAL_SIGN_KEYCHAIN=""
SIGN_IDENTITY="${MACGAMEBAR_DEVELOPER_ID:-}"
SKIP_NOTARIZE=false
NOTARY_PROFILE="${MACGAMEBAR_NOTARY_PROFILE:-}"
GITHUB_REPO="${MACGAMEBAR_GITHUB_REPO:-CatFoxVoyager/MacGameBar}"
SPARKLE_ED_KEY_FILE=""

STAGING_DIR=""
TMP_KEY_FILE=""

cleanup() {
    if [[ -n "$STAGING_DIR" && -d "$STAGING_DIR" ]]; then
        rm -rf "$STAGING_DIR"
    fi
    if [[ -n "$TMP_KEY_FILE" && -f "$TMP_KEY_FILE" ]]; then
        rm -f "$TMP_KEY_FILE"
    fi
}
trap cleanup EXIT

usage() {
    cat << EOF
Usage: $(basename "$0") [OPTIONS]

Build, sign, verify, optionally notarize, and package MacGameBar for Apple Silicon (arm64).
Produces:
  dist/MacGameBar-<version>-arm64.dmg
  dist/SHA256SUMS.txt
  dist/appcast.xml

Options:
  --version SEMVER            Release version (default: CFBundleShortVersionString from App/Info.plist)
  --build-number NUM          Bundle build number (default: CFBundleVersion from App/Info.plist)
  --app-path PATH             Use an existing pre-built MacGameBar.app (e.g. from xcodebuild)
  --adhoc                     Sign ad-hoc (-) for local verification or unsigned prereleases
  --local-sign                Sign with a stable local Keychain certificate (default: "MacGameBar Local Dev",
                              override via MACGAMEBAR_LOCAL_SIGN_IDENTITY) so macOS TCC Input Monitoring
                              and Accessibility permissions survive rebuilds; falls back to ad-hoc if missing
  --sign-identity IDENTITY    Developer ID Application signing identity (or MACGAMEBAR_DEVELOPER_ID)
  --skip-notarize             Skip xcrun notarytool submission and stapler stapling
  --notary-profile PROFILE    Keychain profile for xcrun notarytool submit --keychain-profile
                              (otherwise uses APPLE_ID, APPLE_TEAM_ID, APPLE_APP_PASSWORD env vars)
  --github-repo OWNER/REPO    GitHub repository for appcast enclosure URL (default: CatFoxVoyager/MacGameBar)
  --sparkle-ed-key-file PATH  Path to Sparkle EdDSA private key file for sign_update (never echoed)
  -h, --help                  Show this help message
EOF
}

require_arg() {
    if [[ $# -lt 2 || -z "$2" ]]; then
        echo "Error: Option '$1' requires a non-empty value." >&2
        usage >&2
        exit 1
    fi
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --version)
            require_arg "$1" "${2:-}"
            VERSION="$2"
            shift 2
            ;;
        --build-number)
            require_arg "$1" "${2:-}"
            BUILD_NUMBER="$2"
            shift 2
            ;;
        --app-path)
            require_arg "$1" "${2:-}"
            APP_PATH="$2"
            shift 2
            ;;
        --adhoc)
            ADHOC=true
            shift
            ;;
        --local-sign)
            LOCAL_SIGN=true
            SKIP_NOTARIZE=true
            shift
            ;;
        --sign-identity)
            require_arg "$1" "${2:-}"
            SIGN_IDENTITY="$2"
            shift 2
            ;;
        --skip-notarize)
            SKIP_NOTARIZE=true
            shift
            ;;
        --notary-profile)
            require_arg "$1" "${2:-}"
            NOTARY_PROFILE="$2"
            shift 2
            ;;
        --github-repo)
            require_arg "$1" "${2:-}"
            GITHUB_REPO="$2"
            shift 2
            ;;
        --sparkle-ed-key-file)
            require_arg "$1" "${2:-}"
            SPARKLE_ED_KEY_FILE="$2"
            shift 2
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

if [[ -z "$VERSION" ]]; then
    VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$INFO_PLIST")"
fi

if [[ -z "$BUILD_NUMBER" ]]; then
    BUILD_NUMBER="$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$INFO_PLIST")"
fi

if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+([.-][0-9A-Za-z.-]+)?$ ]]; then
    echo "Error: Invalid --version '$VERSION'. Expected semver format (e.g., 0.1.0 or 0.1.0-beta.1)." >&2
    exit 1
fi

if [[ ! "$BUILD_NUMBER" =~ ^[0-9]+(\.[0-9]+)*$ ]]; then
    echo "Error: Invalid --build-number '$BUILD_NUMBER'. Expected numeric version." >&2
    exit 1
fi

if [[ ! "$GITHUB_REPO" =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$ ]]; then
    echo "Error: Invalid --github-repo '$GITHUB_REPO'. Expected OWNER/REPO." >&2
    exit 1
fi

if [[ "$LOCAL_SIGN" == "true" ]]; then
    DEDICATED_KC="${LOCAL_SIGN_DIR}/MacGameBarLocalDev.keychain-db"
    DEDICATED_PASS_FILE="${LOCAL_SIGN_DIR}/keychain.pass"
    if [[ -f "$DEDICATED_KC" && -r "$DEDICATED_PASS_FILE" ]]; then
        security unlock-keychain -p "$(cat "$DEDICATED_PASS_FILE")" "$DEDICATED_KC"
        if security find-identity -p codesigning "$DEDICATED_KC" 2>/dev/null | grep -Fq "\"${LOCAL_SIGN_IDENTITY}\""; then
            SIGN_IDENTITY="$LOCAL_SIGN_IDENTITY"
            LOCAL_SIGN_KEYCHAIN="$DEDICATED_KC"
            echo "Detected dedicated local signing keychain identity '${SIGN_IDENTITY}' (preserves macOS TCC permissions across rebuilds)."
        fi
    fi

    if [[ -z "$SIGN_IDENTITY" ]] && security find-identity -p codesigning 2>/dev/null | grep -Fq "\"${LOCAL_SIGN_IDENTITY}\""; then
        SIGN_IDENTITY="$LOCAL_SIGN_IDENTITY"
        echo "Detected local Keychain signing identity '${SIGN_IDENTITY}' (preserves macOS TCC permissions across rebuilds)."
    fi

    if [[ -z "$SIGN_IDENTITY" ]]; then
        echo "WARNING: Local Keychain identity '${LOCAL_SIGN_IDENTITY}' not found; falling back to ad-hoc (-) signature." >&2
        echo "TIP: Create a Code Signing certificate named '${LOCAL_SIGN_IDENTITY}' in Keychain Access to keep TCC permissions across updates." >&2
        ADHOC=true
    fi
fi

if [[ "$ADHOC" != "true" && -z "$SIGN_IDENTITY" ]]; then
    echo "Error: Developer ID signing identity is required unless --adhoc or --local-sign is passed." >&2
    echo "Provide --sign-identity \"Developer ID Application: ...\" or set MACGAMEBAR_DEVELOPER_ID." >&2
    exit 1
fi

mkdir -p "$DIST_DIR"
rm -rf "$APP_BUNDLE"

if [[ -n "$APP_PATH" ]]; then
    if [[ ! -d "$APP_PATH" || ! -f "$APP_PATH/Contents/Info.plist" ]]; then
        echo "Error: Pre-built app bundle not found or invalid at '$APP_PATH'." >&2
        exit 1
    fi
    echo "Copying pre-built app bundle from '$APP_PATH' to '$APP_BUNDLE'..."
    ditto "$APP_PATH" "$APP_BUNDLE"
else
    echo "Building MacGameBar (release, arm64) via SwiftPM CLT..."
    swift build --package-path "$PACKAGE_PATH" -c release --product MacGameBar

    BIN_DIR="$(swift build --package-path "$PACKAGE_PATH" -c release --show-bin-path)"
    BINARY_PATH="$BIN_DIR/MacGameBar"

    if [[ ! -x "$BINARY_PATH" ]]; then
        echo "Error: Built executable not found at '$BINARY_PATH'." >&2
        exit 1
    fi

    echo "Assembling app bundle at '$APP_BUNDLE'..."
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
fi

echo "Stamping bundle version ${VERSION} (${BUILD_NUMBER})..."
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString ${VERSION}" "$APP_BUNDLE/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion ${BUILD_NUMBER}" "$APP_BUNDLE/Contents/Info.plist"
plutil -lint "$APP_BUNDLE/Contents/Info.plist"

if [[ "$ADHOC" == "true" ]]; then
    echo "WARNING: Signing MacGameBar.app with ad-hoc (-) signature (--adhoc specified)." >&2
    echo "WARNING: Ad-hoc bundles cannot be notarized and trigger Gatekeeper warnings on other Macs." >&2
    if [[ -d "$APP_BUNDLE/Contents/Frameworks" ]]; then
        codesign --force --deep --options runtime \
            --entitlements "$ENTITLEMENTS" \
            --sign "-" \
            "$APP_BUNDLE"
    else
        codesign --force --options runtime \
            --entitlements "$ENTITLEMENTS" \
            --sign "-" \
            "$APP_BUNDLE"
    fi
elif [[ "$LOCAL_SIGN" == "true" ]]; then
    echo "Signing MacGameBar.app with stable local certificate '${SIGN_IDENTITY}'..."
    CODESIGN_ARGS=(--force --options runtime --entitlements "$ENTITLEMENTS" --sign "$SIGN_IDENTITY")
    if [[ -d "$APP_BUNDLE/Contents/Frameworks" ]]; then
        CODESIGN_ARGS=(--force --deep --options runtime --entitlements "$ENTITLEMENTS" --sign "$SIGN_IDENTITY")
    fi
    if [[ -n "$LOCAL_SIGN_KEYCHAIN" ]]; then
        CODESIGN_ARGS+=(--keychain "$LOCAL_SIGN_KEYCHAIN")
    fi
    codesign "${CODESIGN_ARGS[@]}" "$APP_BUNDLE"
else
    echo "Signing MacGameBar.app with Developer ID identity '${SIGN_IDENTITY}'..."
    codesign --force --deep --options runtime --timestamp \
        --entitlements "$ENTITLEMENTS" \
        --sign "$SIGN_IDENTITY" \
        "$APP_BUNDLE"
fi

echo "Verifying code signature..."
codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"

DMG_NAME="MacGameBar-${VERSION}-arm64.dmg"
DMG_PATH="$DIST_DIR/$DMG_NAME"
rm -f "$DMG_PATH"

STAGING_DIR="$(mktemp -d /tmp/macgamebar-dmg.XXXXXX)"
ditto "$APP_BUNDLE" "$STAGING_DIR/MacGameBar.app"

CREATED_WITH_CREATE_DMG=false
if [[ "${MACGAMEBAR_USE_HDIUTIL:-0}" != "1" ]] && command -v create-dmg >/dev/null 2>&1; then
    echo "Packaging DMG with create-dmg..."
    if create-dmg \
        --volname "MacGameBar ${VERSION}" \
        --window-size 600 400 \
        --icon-size 100 \
        --app-drop-link 440 190 \
        --icon "MacGameBar.app" 160 190 \
        --hide-extension "MacGameBar.app" \
        --no-internet-enable \
        "$DMG_PATH" \
        "$STAGING_DIR"; then
        CREATED_WITH_CREATE_DMG=true
    else
        echo "WARNING: create-dmg failed (common in headless SSH/CI); falling back to hdiutil." >&2
        rm -f "$DMG_PATH"
    fi
fi

if [[ "$CREATED_WITH_CREATE_DMG" != "true" ]]; then
    echo "Packaging drag-to-Applications DMG with hdiutil..."
    ln -sfn /Applications "$STAGING_DIR/Applications"
    hdiutil create \
        -volname "MacGameBar ${VERSION}" \
        -srcfolder "$STAGING_DIR" \
        -ov \
        -format UDZO \
        "$DMG_PATH"
fi

echo "Verifying DMG integrity..."
hdiutil verify "$DMG_PATH"

if [[ "$ADHOC" != "true" && "$SKIP_NOTARIZE" != "true" ]]; then
    echo "Submitting DMG to Apple notary service..."
    if [[ -n "$NOTARY_PROFILE" ]]; then
        xcrun notarytool submit "$DMG_PATH" \
            --keychain-profile "$NOTARY_PROFILE" \
            --wait
    elif [[ -n "${APPLE_ID:-}" && -n "${APPLE_TEAM_ID:-}" && -n "${APPLE_APP_PASSWORD:-}" ]]; then
        xcrun notarytool submit "$DMG_PATH" \
            --apple-id "$APPLE_ID" \
            --team-id "$APPLE_TEAM_ID" \
            --password "$APPLE_APP_PASSWORD" \
            --wait
    else
        echo "Error: Notarization requested, but neither --notary-profile nor APPLE_ID/APPLE_TEAM_ID/APPLE_APP_PASSWORD are set." >&2
        echo "Pass --skip-notarize to skip notarization." >&2
        exit 1
    fi

    echo "Stapling notarization ticket to DMG..."
    xcrun stapler staple "$DMG_PATH"
    xcrun stapler validate "$DMG_PATH"
else
    echo "Skipping notarization (--adhoc=${ADHOC}, --skip-notarize=${SKIP_NOTARIZE})."
fi

echo "Generating SHA256SUMS.txt..."
(
    cd "$DIST_DIR"
    shasum -a 256 "$DMG_NAME" > SHA256SUMS.txt
)

DMG_LENGTH="$(stat -f%z "$DMG_PATH")"
PUB_DATE="$(LC_ALL=C date -u "+%a, %d %b %Y %H:%M:%S +0000")"
MIN_SYS_VERSION="$(/usr/libexec/PlistBuddy -c "Print :LSMinimumSystemVersion" "$APP_BUNDLE/Contents/Info.plist")"
DOWNLOAD_URL="https://github.com/${GITHUB_REPO}/releases/download/v${VERSION}/${DMG_NAME}"
RELEASE_PAGE_URL="https://github.com/${GITHUB_REPO}/releases/tag/v${VERSION}"
APPCAST_PATH="$DIST_DIR/appcast.xml"

ED_SIGNATURE=""
SIGN_UPDATE_BIN="${SPARKLE_SIGN_UPDATE_BIN:-}"
if [[ -z "$SIGN_UPDATE_BIN" ]] && command -v sign_update >/dev/null 2>&1; then
    SIGN_UPDATE_BIN="$(command -v sign_update)"
fi

if [[ -n "$SIGN_UPDATE_BIN" && -x "$SIGN_UPDATE_BIN" ]]; then
    KEY_ARG_FILE=""
    if [[ -n "$SPARKLE_ED_KEY_FILE" ]]; then
        if [[ ! -r "$SPARKLE_ED_KEY_FILE" ]]; then
            echo "Error: Sparkle EdDSA key file is not readable at '$SPARKLE_ED_KEY_FILE'." >&2
            exit 1
        fi
        KEY_ARG_FILE="$SPARKLE_ED_KEY_FILE"
    elif [[ -n "${SPARKLE_ED_KEY:-}" ]]; then
        TMP_KEY_FILE="$(mktemp /tmp/macgamebar-sparkle-key.XXXXXX)"
        chmod 600 "$TMP_KEY_FILE"
        printf '%s' "$SPARKLE_ED_KEY" > "$TMP_KEY_FILE"
        KEY_ARG_FILE="$TMP_KEY_FILE"
    fi

    if [[ -n "$KEY_ARG_FILE" ]]; then
        echo "Signing DMG with Sparkle sign_update..."
        ED_SIGNATURE="$("$SIGN_UPDATE_BIN" -f "$KEY_ARG_FILE" -p "$DMG_PATH" | tr -d '\r\n')"
    fi
fi

if [[ -z "$ED_SIGNATURE" ]]; then
    echo "WARNING: Sparkle EdDSA signature not generated (sign_update binary or key unavailable)." >&2
    echo "WARNING: Emitting unsigned appcast.xml template. Sign with Sparkle sign_update before publishing a production Sparkle feed." >&2
fi

echo "Generating Sparkle appcast at '$APPCAST_PATH'..."
if [[ -n "$ED_SIGNATURE" ]]; then
    ENCLOSURE_ATTRS="sparkle:edSignature=\"${ED_SIGNATURE}\" "
else
    ENCLOSURE_ATTRS=""
fi

cat > "$APPCAST_PATH" << EOF
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" xmlns:dc="http://purl.org/dc/elements/1.1/">
  <channel>
    <title>MacGameBar Releases</title>
    <link>https://github.com/${GITHUB_REPO}/releases</link>
    <description>Most recent updates to MacGameBar for Apple Silicon Macs.</description>
    <language>en</language>
    <item>
      <title>MacGameBar ${VERSION}</title>
      <link>${RELEASE_PAGE_URL}</link>
      <pubDate>${PUB_DATE}</pubDate>
      <sparkle:version>${BUILD_NUMBER}</sparkle:version>
      <sparkle:shortVersionString>${VERSION}</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>${MIN_SYS_VERSION}</sparkle:minimumSystemVersion>
      <enclosure
        url="${DOWNLOAD_URL}"
        sparkle:version="${BUILD_NUMBER}"
        sparkle:shortVersionString="${VERSION}"
        ${ENCLOSURE_ATTRS}length="${DMG_LENGTH}"
        type="application/octet-stream"
      />
    </item>
  </channel>
</rss>
EOF

if command -v xmllint >/dev/null 2>&1; then
    xmllint --noout "$APPCAST_PATH"
fi

echo ""
echo "Release packaging complete:"
echo "  App bundle: $APP_BUNDLE"
echo "  DMG:        $DMG_PATH (${DMG_LENGTH} bytes)"
echo "  Checksums:  $DIST_DIR/SHA256SUMS.txt"
echo "  Appcast:    $APPCAST_PATH"
