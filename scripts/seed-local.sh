#!/usr/bin/env bash
# Seeds a local gnodev chain with a small Fork Club demo: a club, threads,
# a reply, a moderator label, a fork that shows the hidden thread again,
# and a GovDAO proposal discussion.
#
# Usage: GNOKEY_HOME=<dir with keys "test1" and "bob"> scripts/seed-local.sh
# Both keys must have empty passwords and funds on the local chain.
set -euo pipefail

HOME_DIR="${GNOKEY_HOME:?set GNOKEY_HOME to a gnokey home with keys test1 and bob}"
REMOTE="${REMOTE:-tcp://127.0.0.1:26657}"
CHAIN_ID="${CHAIN_ID:-dev}"
NS="${NS:-gno.land/r/forkclub}"
LENS="$NS/v1"
COMMONS="$NS/commons/v1"

call() { # key pkgpath func args...
  local key="$1" pkg="$2" fn="$3"; shift 3
  local args=()
  for a in "$@"; do args+=(-args "$a"); done
  echo "" | gnokey maketx call -pkgpath "$pkg" -func "$fn" "${args[@]}" \
    -gas-fee 1000000ugnot -gas-wanted 80000000 -broadcast \
    -chainid "$CHAIN_ID" -remote "$REMOTE" -insecure-password-stdin \
    -home "$HOME_DIR" "$key" >/dev/null
  echo "ok: $key $fn $*"
}

call test1 "$LENS" NewClub builders "Gno builders" open
call test1 "$COMMONS" Append club:builders builders "" 0 "Welcome to the builders club

Introduce yourself and what you are shipping on Gno.land this month."
call test1 "$COMMONS" Append club:builders builders "" 0 "GNOT price predictions thread"
call bob "$COMMONS" Append club:builders builders "" 1 "Hi! Building a realm that renders chess boards as SVG."
call test1 "$LENS" Label builders 2 hide "Price talk belongs elsewhere"
call bob "$LENS" Fork builders builders-unfiltered "Builders, unfiltered" false
call bob "$COMMONS" Append club:builders builders-unfiltered "" 2 "Forked so price talk stays visible here; the thread is untouched in the original."
call bob "$COMMONS" Append "anchor:gno.land/r/gov/dao:21" "" "gno.land/r/gov/dao:21" 0 "Proposal 21 adds ten validators. Who has checked their uptime history?"
echo "Seeded. Open http://127.0.0.1:8888/r/forkclub/v1"
