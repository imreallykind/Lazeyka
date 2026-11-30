#!/usr/bin/env bash
# Builds the Xray core for Apple (iOS device + simulator, macOS) as
# LibXray.xcframework (static C library, libXray's "apple go" mode) and drops
# it into app/apple/, shared by the iOS and macOS targets.
#
# Needs full Xcode (iphoneos/iphonesimulator SDKs), not just Command Line Tools.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/core/out"
# Pinned: the same libXray as core/build-android.sh and core/windows/go.mod.
LIBXRAY_REF="${LIBXRAY_REF:-v1.261031.0}"

xcrun --sdk iphoneos --show-sdk-path >/dev/null 2>&1 || {
  echo "full Xcode is required: install it and run 'sudo xcode-select -s /Applications/Xcode.app'" >&2
  exit 1
}

mkdir -p "$OUT"
if [ ! -d "$OUT/libXray" ]; then
  git clone --depth 1 --branch "$LIBXRAY_REF" https://github.com/XTLS/libXray.git "$OUT/libXray"
fi

# AmneziaWG: patched xray-core and amneziawg-go in place of wireguard-go (core/awg).
bash "$ROOT/core/awg/prepare.sh" "$OUT/libXray"
# libXray's build drops any xray-core replace unless told "local"; then it
# uses ../Xray-core, which is the patched copy.
ln -sfn awg/xray-core "$OUT/Xray-core"

cd "$OUT/libXray"
python3 build/main.py apple go local

FW="$(find "$OUT/libXray" -maxdepth 3 -type d -name 'LibXray.xcframework' | head -1)"
[ -n "$FW" ] || { echo "no LibXray.xcframework produced" >&2; exit 1; }
mkdir -p "$ROOT/app/apple"
rm -rf "$ROOT/app/apple/LibXray.xcframework"
cp -R "$FW" "$ROOT/app/apple/LibXray.xcframework"
du -sh "$ROOT/app/apple/LibXray.xcframework"
