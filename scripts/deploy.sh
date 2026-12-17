#!/usr/bin/env bash
# Deploys the packages built by build-namespace.sh, dependencies first.
#
# Usage: scripts/deploy.sh <namespace> <gnokey key name>
#
# Defaults target the Onyx testnet (onyx-1). Override with:
#   CHAIN_ID=gnoland-1 REMOTE=https://rpc.gno.land:443 scripts/deploy.sh ...
#
# New packages start inert and go live once the approval oracle enables
# them, usually within seconds to hours. A package that imports one still
# waiting is held until its import is live. Check progress at
# https://gpas.onyx.testnets.gno.land/ (mainnet: https://gpas.gno.land/).
set -euo pipefail

NS="${1:?usage: scripts/deploy.sh <namespace> <key>}"
KEY="${2:?usage: scripts/deploy.sh <namespace> <key>}"
CHAIN_ID="${CHAIN_ID:-onyx-1}"
REMOTE="${REMOTE:-https://rpc.onyx.testnets.gno.land:443}"
GAS_WANTED="${GAS_WANTED:-800000000}"
GAS_FEE="${GAS_FEE:-1000000ugnot}"
MAX_DEPOSIT="${MAX_DEPOSIT:-100000000ugnot}"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="${BUILD_DIR:-$ROOT/build}"
BUILT="$BUILD_DIR/$NS/gno.land"
[ -d "$BUILT" ] || { echo "run scripts/build-namespace.sh $NS first" >&2; exit 1; }

# Deploy without test files: they are not needed on chain and cost storage.
SRC="$BUILD_DIR/$NS-deploy/gno.land"
rm -rf "$BUILD_DIR/$NS-deploy"
mkdir -p "$BUILD_DIR/$NS-deploy"
cp -R "$BUILT" "$BUILD_DIR/$NS-deploy/"
find "$SRC" \( -name '*_test.gno' -o -name '*_filetest.gno' \) -delete
find "$SRC" -type d -name filetests -prune -exec rm -rf {} +

PKGS=(
  "p/$NS/forkclub/policy/v0"
  "p/$NS/forkclub/examples/nolinks/v0"
  "r/$NS/forkclub/commons/v1"
  "r/$NS/forkclub/v1"
  "r/$NS/forkclub/examples/nolinks/v0"
  "r/$NS/forkclub/examples/tavern/v0"
)

GNOKEY="${GNOKEY:-gnokey}"
EXTRA=()
[ -n "${GNOKEY_HOME:-}" ] && EXTRA+=(-home "$GNOKEY_HOME")
[ -n "${INSECURE_PASSWORD_STDIN:-}" ] && EXTRA+=(-insecure-password-stdin)

# run_gnokey feeds an empty password on stdin when INSECURE_PASSWORD_STDIN is
# set (local test keys only); otherwise gnokey asks for the passphrase.
run_gnokey() {
  if [ -n "${INSECURE_PASSWORD_STDIN:-}" ]; then
    echo "" | "$GNOKEY" "$@"
  else
    "$GNOKEY" "$@"
  fi
}

for rel in "${PKGS[@]}"; do
  echo "== gno.land/$rel"
  # Skip packages the chain already has (live, or inert and waiting for approval),
  # so the script can be rerun after a failure.
  meta="$("$GNOKEY" query vm/qpkgmeta_json --data "gno.land/$rel" -remote "$REMOTE" 2>/dev/null || true)"
  if echo "$meta" | grep -q '"status":"\(live\|inert\)"'; then
    echo "   already on chain: $(echo "$meta" | grep -o '"status":"[a-z]*"')"
    continue
  fi
  # ${EXTRA[@]+...} keeps bash 3.2 (macOS) from treating an empty array as unset.
  run_gnokey maketx addpkg ${EXTRA[@]+"${EXTRA[@]}"} \
    -pkgpath "gno.land/$rel" \
    -pkgdir "$SRC/$rel" \
    -gas-fee "$GAS_FEE" \
    -gas-wanted "$GAS_WANTED" \
    -max-deposit "$MAX_DEPOSIT" \
    -broadcast \
    -chainid "$CHAIN_ID" \
    -remote "$REMOTE" \
    "$KEY"
done

echo
echo "Submitted. Once live, register the example policy:"
echo "  gnokey maketx call -pkgpath gno.land/r/$NS/forkclub/examples/nolinks/v0 -func Register \\"
echo "    -gas-fee $GAS_FEE -gas-wanted 50000000 -broadcast -chainid $CHAIN_ID -remote $REMOTE $KEY"
