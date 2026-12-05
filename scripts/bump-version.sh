#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

INFO_PLIST="$REPO_ROOT/App/Info.plist"
PROJECT_YML="$REPO_ROOT/project.yml"
CASK_FILE="$REPO_ROOT/packaging/homebrew/macgamebar.rb"
README_FILE="$REPO_ROOT/README.md"

MODE=""
BUMP_KIND=""
TARGET_VERSION=""
TARGET_BUILD=""
DRY_RUN=false

usage() {
    cat << EOF
Usage: $(basename "$0") [OPTIONS]

Check or bump MacGameBar semantic version and build number consistently across:
  - App/Info.plist (CFBundleShortVersionString, CFBundleVersion)
  - project.yml (MARKETING_VERSION, CURRENT_PROJECT_VERSION)
  - packaging/homebrew/macgamebar.rb (version)
  - README.md (release-dmg.sh example commands)

Options:
  --check                  Verify all files agree on version & build number (exit 1 on drift)
  --bump patch|minor|major Increment current semantic version and build number
  --version X.Y.Z          Set explicit semantic version (auto-increments build number unless --build-number given)
  --build-number N         Set explicit integer build number
  --dry-run                Print computed version/build without modifying files
  -h, --help               Show this help message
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
        --check)
            MODE="check"
            shift
            ;;
        --bump)
            require_arg "$1" "${2:-}"
            MODE="bump"
            BUMP_KIND="$2"
            shift 2
            ;;
        --version)
            require_arg "$1" "${2:-}"
            MODE="set"
            TARGET_VERSION="$2"
            shift 2
            ;;
        --build-number)
            require_arg "$1" "${2:-}"
            TARGET_BUILD="$2"
            shift 2
            ;;
        --dry-run)
            DRY_RUN=true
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

if [[ -z "$MODE" ]]; then
    echo "Error: Specify --check, --bump patch|minor|major, or --version X.Y.Z." >&2
    usage >&2
    exit 1
fi

read_plist_key() {
    local key="$1"
    if [[ -x /usr/libexec/PlistBuddy ]]; then
        /usr/libexec/PlistBuddy -c "Print :${key}" "$INFO_PLIST"
    else
        python3 - "$INFO_PLIST" "$key" << 'PY'
import plistlib, sys
with open(sys.argv[1], "rb") as f:
    data = plistlib.load(f)
print(data[sys.argv[2]])
PY
    fi
}

read_project_yml_key() {
    local key="$1"
    awk -v k="$key" '$1 == k ":" { gsub(/["\r]/, "", $2); print $2; exit }' "$PROJECT_YML"
}

read_cask_version() {
    awk '$1 == "version" { gsub(/["\r]/, "", $2); print $2; exit }' "$CASK_FILE"
}

CURRENT_PLIST_VERSION="$(read_plist_key CFBundleShortVersionString)"
CURRENT_PLIST_BUILD="$(read_plist_key CFBundleVersion)"
CURRENT_YML_VERSION="$(read_project_yml_key MARKETING_VERSION)"
CURRENT_YML_BUILD="$(read_project_yml_key CURRENT_PROJECT_VERSION)"
CURRENT_CASK_VERSION="$(read_cask_version)"

if [[ "$MODE" == "check" ]]; then
    STATUS=0
    if [[ ! "$CURRENT_PLIST_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        echo "ERROR: Invalid semver in App/Info.plist: '$CURRENT_PLIST_VERSION'" >&2
        STATUS=1
    fi
    if [[ ! "$CURRENT_PLIST_BUILD" =~ ^[0-9]+$ ]]; then
        echo "ERROR: Invalid integer build number in App/Info.plist: '$CURRENT_PLIST_BUILD'" >&2
        STATUS=1
    fi
    if [[ "$CURRENT_PLIST_VERSION" != "$CURRENT_YML_VERSION" ]]; then
        echo "ERROR: Version drift — App/Info.plist=$CURRENT_PLIST_VERSION vs project.yml=$CURRENT_YML_VERSION" >&2
        STATUS=1
    fi
    if [[ "$CURRENT_PLIST_BUILD" != "$CURRENT_YML_BUILD" ]]; then
        echo "ERROR: Build number drift — App/Info.plist=$CURRENT_PLIST_BUILD vs project.yml=$CURRENT_YML_BUILD" >&2
        STATUS=1
    fi
    if [[ "$CURRENT_PLIST_VERSION" != "$CURRENT_CASK_VERSION" ]]; then
        echo "ERROR: Version drift — App/Info.plist=$CURRENT_PLIST_VERSION vs packaging/homebrew/macgamebar.rb=$CURRENT_CASK_VERSION" >&2
        STATUS=1
    fi

    if [[ "$STATUS" -ne 0 ]]; then
        exit "$STATUS"
    fi

    echo "VERSION_CHECK_OK version=${CURRENT_PLIST_VERSION} build=${CURRENT_PLIST_BUILD}"
    exit 0
fi

if [[ ! "$CURRENT_PLIST_VERSION" =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
    echo "Error: Current App/Info.plist version '$CURRENT_PLIST_VERSION' is not X.Y.Z semver." >&2
    exit 1
fi

MAJOR="${BASH_REMATCH[1]}"
MINOR="${BASH_REMATCH[2]}"
PATCH="${BASH_REMATCH[3]}"

if [[ "$MODE" == "bump" ]]; then
    case "$BUMP_KIND" in
        major)
            TARGET_VERSION="$((MAJOR + 1)).0.0"
            ;;
        minor)
            TARGET_VERSION="${MAJOR}.$((MINOR + 1)).0"
            ;;
        patch)
            TARGET_VERSION="${MAJOR}.${MINOR}.$((PATCH + 1))"
            ;;
        *)
            echo "Error: Invalid --bump value '$BUMP_KIND'. Expected patch, minor, or major." >&2
            exit 1
            ;;
    esac
fi

if [[ ! "$TARGET_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "Error: Invalid target version '$TARGET_VERSION'. Expected X.Y.Z semver." >&2
    exit 1
fi

if [[ -z "$TARGET_BUILD" ]]; then
    if [[ ! "$CURRENT_PLIST_BUILD" =~ ^[0-9]+$ ]]; then
        echo "Error: Current CFBundleVersion '$CURRENT_PLIST_BUILD' is not an integer." >&2
        exit 1
    fi
    TARGET_BUILD="$((CURRENT_PLIST_BUILD + 1))"
fi

if [[ ! "$TARGET_BUILD" =~ ^[0-9]+$ ]]; then
    echo "Error: Invalid --build-number '$TARGET_BUILD'. Expected positive integer." >&2
    exit 1
fi

echo "Current: version=${CURRENT_PLIST_VERSION} build=${CURRENT_PLIST_BUILD}"
echo "Target:  version=${TARGET_VERSION} build=${TARGET_BUILD}"

if [[ "$DRY_RUN" == "true" ]]; then
    echo "DRY_RUN=true — no files modified."
    exit 0
fi

# 1. Update App/Info.plist
if [[ -x /usr/libexec/PlistBuddy ]]; then
    /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString ${TARGET_VERSION}" "$INFO_PLIST"
    /usr/libexec/PlistBuddy -c "Set :CFBundleVersion ${TARGET_BUILD}" "$INFO_PLIST"
else
    python3 - "$INFO_PLIST" "$TARGET_VERSION" "$TARGET_BUILD" << 'PY'
import re, sys
path, version, build = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(path, "r", encoding="utf-8").read()
text = re.sub(r"(<key>CFBundleShortVersionString</key>\s*<string>)[^<]+(</string>)", rf"\g<1>{version}\g<2>", text, count=1)
text = re.sub(r"(<key>CFBundleVersion</key>\s*<string>)[^<]+(</string>)", rf"\g<1>{build}\g<2>", text, count=1)
open(path, "w", encoding="utf-8", newline="\n").write(text)
PY
fi

# 2. Update project.yml
python3 - "$PROJECT_YML" "$TARGET_VERSION" "$TARGET_BUILD" << 'PY'
import re, sys
path, version, build = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(path, "r", encoding="utf-8").read()
text, n1 = re.subn(r'(MARKETING_VERSION:\s*)"[^"]+"', rf'\1"{version}"', text, count=1)
text, n2 = re.subn(r'(CURRENT_PROJECT_VERSION:\s*)"[^"]+"', rf'\1"{build}"', text, count=1)
if n1 != 1 or n2 != 1:
    raise SystemExit(f"Failed to update project.yml (n1={n1}, n2={n2})")
open(path, "w", encoding="utf-8", newline="\n").write(text)
PY

# 3. Update packaging/homebrew/macgamebar.rb
python3 - "$CASK_FILE" "$TARGET_VERSION" << 'PY'
import re, sys
path, version = sys.argv[1], sys.argv[2]
text = open(path, "r", encoding="utf-8").read()
text, n = re.subn(r'(^\s*version\s+)"[^"]+"', rf'\1"{version}"', text, count=1, flags=re.MULTILINE)
if n != 1:
    raise SystemExit(f"Failed to update {path} (n={n})")
open(path, "w", encoding="utf-8", newline="\n").write(text)
PY

# 4. Update README.md release-dmg.sh example flags
if [[ -f "$README_FILE" ]]; then
    python3 - "$README_FILE" "$TARGET_VERSION" << 'PY'
import re, sys
path, version = sys.argv[1], sys.argv[2]
text = open(path, "r", encoding="utf-8").read()
text = re.sub(r'(release-dmg\.sh --version )[0-9]+\.[0-9]+\.[0-9]+', rf'\g<1>{version}', text)
open(path, "w", encoding="utf-8", newline="\n").write(text)
PY
fi

echo "Updated version to ${TARGET_VERSION} (build ${TARGET_BUILD})."
