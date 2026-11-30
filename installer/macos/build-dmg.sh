#!/usr/bin/env bash
# Packages Lazeyka.app + bundled lazeyka-core into a drag-and-drop .dmg image.
# Usage: bash installer/macos/build-dmg.sh <path/to/Lazeyka.app> <path/to/lazeyka-core> <version> [arch]
set -euo pipefail

APP_BUNDLE="${1:?usage: build-dmg.sh <Lazeyka.app> <lazeyka-core> <version> [arch]}"
CORE_BIN="${2:?missing lazeyka-core binary path}"
VERSION="${3:?missing version}"
ARCH="${4:-arm64}"

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT_DIR="$ROOT/installer/macos/Output"
STAGING="$(mktemp -d)"
trap 'rm -rf "$STAGING"' EXIT

APP_NAME="Lazeyka.app"
cp -R "$APP_BUNDLE" "$STAGING/$APP_NAME"
cp "$CORE_BIN" "$STAGING/$APP_NAME/Contents/MacOS/lazeyka-core"
chmod +x "$STAGING/$APP_NAME/Contents/MacOS/lazeyka-core"

# Sign the bundle: use Hardened Runtime only with a real Developer ID certificate.
# Ad-hoc signing ("-") with `--options runtime` breaks dyld library validation on FlutterMacOS.framework.
IDENTITY="${APPLE_SIGN_IDENTITY:--}"
if [ "$IDENTITY" = "-" ]; then
  codesign --force --deep --sign - "$STAGING/$APP_NAME"
else
  codesign --force --deep --options runtime --sign "$IDENTITY" "$STAGING/$APP_NAME"
fi

ln -s /Applications "$STAGING/Applications"

mkdir -p "$OUT_DIR"
DMG_PATH="$OUT_DIR/Lazeyka-${VERSION}-macos-${ARCH}.dmg"
rm -f "$DMG_PATH"

hdiutil create \
  -volname "Lazeyka $VERSION" \
  -srcfolder "$STAGING" \
  -ov \
  -format UDZO \
  "$DMG_PATH"

ls -lh "$DMG_PATH"
