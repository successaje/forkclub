#!/usr/bin/env bash
# Copies the packages into build/<ns>/ with every path moved under your
# namespace, e.g. gno.land/r/forkclub/v1 -> gno.land/r/<ns>/forkclub/v1.
#
# A namespace is either your address (g1...) or a registered name
# (nym-alice123). The vanity name "forkclub" needs a GovDAO proposal, so
# deploy under your own namespace.
#
# Usage: scripts/build-namespace.sh <namespace>
set -euo pipefail

NS="${1:?usage: scripts/build-namespace.sh <namespace>}"
if ! [[ "$NS" =~ ^(g1[a-z0-9]{38}|[a-z][a-z0-9_-]{2,63})$ ]]; then
  echo "invalid namespace: $NS" >&2
  exit 1
fi

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="${BUILD_DIR:-$ROOT/build}"
OUT="$BUILD_DIR/$NS"
rm -rf "$OUT"
mkdir -p "$OUT"
cp -R "$ROOT/gno.land" "$OUT/"
touch "$OUT/gnowork.toml"

# Every package path and gnoweb URL contains /r/forkclub or /p/forkclub.
find "$OUT" -type f \( -name '*.gno' -o -name 'gnomod.toml' \) -print0 |
  xargs -0 sed -i.bak -e "s#/r/forkclub#/r/$NS/forkclub#g" -e "s#/p/forkclub#/p/$NS/forkclub#g"
find "$OUT" -name '*.bak' -delete

# Move the directories to match the new paths.
for kind in p r; do
  mkdir -p "$OUT/gno.land/$kind/$NS"
  mv "$OUT/gno.land/$kind/forkclub" "$OUT/gno.land/$kind/$NS/forkclub"
done

echo "Built $OUT"
echo "Test it with: (cd \"$OUT\" && gno test ./gno.land/...)"
