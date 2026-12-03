#!/usr/bin/env bash
set -euo pipefail

BUNDLE_ID="com.macgamebar.MacGameBar"

tccutil reset ListenEvent "$BUNDLE_ID"
echo "Reset macOS TCC Input Monitoring (ListenEvent) permission for '${BUNDLE_ID}'."
