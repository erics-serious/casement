#!/usr/bin/env bash
# Installs the latest Casement release into ~/Applications.
# No administrator password is needed: everything stays in your home folder.
#
#   curl -fsSL https://raw.githubusercontent.com/erics-serious/casement/main/scripts/install.sh | bash
set -euo pipefail

REPO="erics-serious/casement"
DEST="$HOME/Applications"
URL="https://github.com/$REPO/releases/latest/download/Casement.zip"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "Downloading Casement…"
curl -fL --progress-bar "$URL" -o "$TMP/Casement.zip"

echo "Installing into $DEST…"
mkdir -p "$DEST"
pkill -x Casement 2>/dev/null || true
rm -rf "$DEST/Casement.app"
ditto -x -k "$TMP/Casement.zip" "$DEST"
# Files fetched with curl are not quarantined, but clear the flag in case.
xattr -dr com.apple.quarantine "$DEST/Casement.app" 2>/dev/null || true

echo "Starting Casement…"
open "$DEST/Casement.app"
echo "Done. Allow Casement in System Settings › Privacy & Security › Accessibility when asked."
