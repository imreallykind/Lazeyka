#!/bin/bash
# AmneziaWG in the Xray core (1.x-TZ AWG): Xray's WireGuard runs on amneziawg-go and takes
# the obfuscation fields (jc, jmin, jmax, s1-s4, h1-h4, i1-i5) in its JSON config.
#
#   core/awg/prepare.sh <go module dir>
#
# Puts patched sources into core/out/awg/ and points <go module dir>/go.mod at them:
#   xray-core      the version that module requires, with xray-core.patch applied
#   amneziawg-go   AWG_REF, renamed to golang.zx2c4.com/wireguard (a drop-in for wireguard-go)
# Used by core/build-android.sh (libXray) and the Windows CI build (core/windows).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MOD="$(cd "$1" && pwd)"
OUT="$ROOT/core/out/awg"
AWG_REF="${AWG_REF:-v1.0.4}"

# Replaces from an earlier run point at OUT, which is rebuilt below: resolve the
# upstream version first, without them.
(cd "$MOD" && go mod edit -dropreplace github.com/xtls/xray-core -dropreplace golang.zx2c4.com/wireguard)
XRAY_VER="$(cd "$MOD" && go list -m -f '{{.Version}}' github.com/xtls/xray-core)"
XRAY_SRC="$(cd "$MOD" && go mod download -json "github.com/xtls/xray-core@$XRAY_VER" | sed -n 's/.*"Dir": "\(.*\)".*/\1/p')"
AWG_SRC="$(cd "$MOD" && go mod download -json "github.com/amnezia-vpn/amneziawg-go@$AWG_REF" | sed -n 's/.*"Dir": "\(.*\)".*/\1/p')"

rm -rf "$OUT"
mkdir -p "$OUT"
cp -R "$XRAY_SRC" "$OUT/xray-core"
cp -R "$AWG_SRC" "$OUT/amneziawg-go"
chmod -R u+w "$OUT"

(cd "$OUT/xray-core" && patch -p1 --no-backup-if-mismatch < "$ROOT/core/awg/xray-core.patch")

# amneziawg-go keeps wireguard-go's package layout; only its module path differs.
(cd "$OUT/amneziawg-go" &&
  sed -i.bak 's#^module github.com/amnezia-vpn/amneziawg-go#module golang.zx2c4.com/wireguard#' go.mod &&
  grep -rl --include='*.go' 'github.com/amnezia-vpn/amneziawg-go' . | while read -r f; do
    sed -i.bak 's#github.com/amnezia-vpn/amneziawg-go#golang.zx2c4.com/wireguard#g' "$f"
  done &&
  find . -name '*.bak' -delete)

PY="$(command -v python3 || command -v python)"
relpath() { "$PY" -c 'import os,sys; print(os.path.relpath(sys.argv[1], sys.argv[2]).replace(os.sep, "/"))' "$1" "$2"; }
REL_X="$(relpath "$OUT/xray-core" "$MOD")"
REL_A="$(relpath "$OUT/amneziawg-go" "$MOD")"
(cd "$MOD" &&
  go mod edit -replace "github.com/xtls/xray-core=$REL_X" -replace "golang.zx2c4.com/wireguard=$REL_A" &&
  go mod tidy)
echo "awg: xray-core $XRAY_VER + patch, amneziawg-go $AWG_REF -> $MOD/go.mod"
