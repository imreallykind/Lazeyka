#!/usr/bin/env bash
# Builds the Xray core for Android as an .aar (gomobile) via XTLS/libXray
# and drops it into app/android/app/libs/.
#
# TUN: Xray's own `tun` inbound; the VpnService fd is passed through the
# config's root "env": {"xray.tun.fd": "<fd>"} (libXray has no SetTunFd).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/core/out"
# Pinned: the same libXray as core/windows/go.mod, so builds are reproducible.
LIBXRAY_REF="${LIBXRAY_REF:-v1.261031.0}"

mkdir -p "$OUT"
if [ ! -d "$OUT/libXray" ]; then
  git clone --depth 1 --branch "$LIBXRAY_REF" https://github.com/XTLS/libXray.git "$OUT/libXray"
fi

# AmneziaWG: patched xray-core and amneziawg-go in place of wireguard-go (core/awg).
bash "$ROOT/core/awg/prepare.sh" "$OUT/libXray"
# libXray's build drops any xray-core replace and fetches upstream unless told
# "local": then it uses ../Xray-core, which is the patched copy.
ln -sfn awg/xray-core "$OUT/Xray-core"

# Concurrent warm HTTP ping stream exported via gomobile (core/android/ping_stream.go).
cp "$ROOT/core/android/ping_stream.go" "$OUT/libXray/ping_stream.go"

cd "$OUT/libXray"
python3 build/main.py android local

AAR="$(find "$OUT/libXray" -maxdepth 2 -name '*.aar' | head -1)"
[ -n "$AAR" ] || { echo "no .aar produced" >&2; exit 1; }
mkdir -p "$ROOT/app/android/app/libs"
cp "$AAR" "$ROOT/app/android/app/libs/libXray.aar"
ls -la "$ROOT/app/android/app/libs/libXray.aar"
