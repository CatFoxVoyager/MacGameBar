#!/usr/bin/env bash
set -euo pipefail

CERT_NAME="${MACGAMEBAR_SIGN_IDENTITY:-MacGameBarDev}"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"

if security find-identity -v -p codesigning 2>/dev/null | grep -Fq "\"${CERT_NAME}\""; then
    echo "Trusted code-signing identity '${CERT_NAME}' already exists in Keychain."
    exit 0
fi

TMP_DIR="$(mktemp -d /tmp/macgamebar-cert.XXXXXX)"
trap 'rm -rf "$TMP_DIR"' EXIT

P12_PASS="$(openssl rand -hex 16)"

cat > "$TMP_DIR/cert.cnf" << EOF
[ req ]
default_bits       = 2048
distinguished_name = req_dn
x509_extensions    = v3_codesign
prompt             = no

[ req_dn ]
CN = ${CERT_NAME}

[ v3_codesign ]
basicConstraints = critical,CA:FALSE
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
EOF

openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
    -config "$TMP_DIR/cert.cnf" \
    -keyout "$TMP_DIR/dev.key" \
    -out "$TMP_DIR/dev.crt"

openssl pkcs12 -export \
    -in "$TMP_DIR/dev.crt" \
    -inkey "$TMP_DIR/dev.key" \
    -out "$TMP_DIR/dev.p12" \
    -passout "pass:${P12_PASS}"

security import "$TMP_DIR/dev.p12" \
    -k "$KEYCHAIN" \
    -P "$P12_PASS" \
    -T /usr/bin/codesign

echo ""
echo "Imported '${CERT_NAME}' into ${KEYCHAIN}."
echo "ONE-TIME ACTION REQUIRED (prevents TCC Input Monitoring resets on rebuild):"
echo "  1. Open Keychain Access -> login -> My Certificates -> double-click '${CERT_NAME}'"
echo "  2. Expand 'Trust' -> set 'Code Signing' to 'Always Trust'"
echo "  3. Close the window and confirm with your Mac password/Touch ID"
echo "  4. Verify with: security find-identity -v -p codesigning"
