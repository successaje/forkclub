#!/usr/bin/env bash
# Seeds a fresh Fork Club deployment with a small demo, in ONE transaction,
# so you type your key's password once.
#
# The demo:
#   - club "gno-builders" (open policy) with four threads and a follow-up reply
#   - the welcome thread pinned; a price-talk thread hidden by the moderator
#   - a fork "builders-strict" that keeps those labels and uses the custom
#     "no-links" policy (registered here first if it is not yet)
#   - one thread in the embed example's discussion (the tavern page)
#
# Post IDs are predicted from the commons being empty, so the script refuses
# to run on a commons that already has posts.
#
# Usage:
#   scripts/seed-demo.sh <namespace> <key name>     # Onyx deployment
#   NS= scripts/seed-demo.sh "" <key name>          # local paths (gno.land/r/forkclub/...)
# Env: CHAIN_ID (onyx-1), REMOTE (Onyx RPC), GNOKEY, GNOKEY_HOME,
#      INSECURE_PASSWORD_STDIN (local test keys only).
set -euo pipefail

NS="${1-}"
KEY="${2:?usage: scripts/seed-demo.sh <namespace> <key name>}"
CHAIN_ID="${CHAIN_ID:-onyx-1}"
REMOTE="${REMOTE:-https://rpc.onyx.testnets.gno.land:443}"
GNOKEY="${GNOKEY:-gnokey}"
HOME_ARGS=()
[ -n "${GNOKEY_HOME:-}" ] && HOME_ARGS+=(-home "$GNOKEY_HOME")
command -v jq >/dev/null || { echo "jq is required" >&2; exit 1; }

if [ -n "$NS" ]; then BASE="gno.land/r/$NS/forkclub"; else BASE="gno.land/r/forkclub"; fi
LENS="$BASE/v1"
COMMONS="$BASE/commons/v1"
NOLINKS="$BASE/examples/nolinks/v0"
TAVERN="$BASE/examples/tavern/v0"

query() { # path data -> everything after "data: ", which may span lines
  "$GNOKEY" query "$1" --data "$2" -remote "$REMOTE" 2>/dev/null | sed -n '/^data: /,$p' | sed '1s/^data: //'
}

ADDR="$("$GNOKEY" list ${HOME_ARGS[@]+"${HOME_ARGS[@]}"} | sed -n "s/^[0-9]*\. $KEY (.*) - addr: \(g1[a-z0-9]*\) .*/\1/p")"
[ -n "$ADDR" ] || { echo "key $KEY not found" >&2; exit 1; }

home="$(query vm/qrender "$LENS:api/home")"
[ -n "$home" ] || { echo "cannot read $LENS from $REMOTE" >&2; exit 1; }
if [ "$(echo "$home" | jq -r .posts)" != "0" ]; then
  echo "the commons already has posts; this seed only runs on a fresh deployment" >&2
  exit 1
fi
NEED_REGISTER=1
query vm/qrender "$LENS:api/policies" | grep -q '"name":"no-links"' && NEED_REGISTER=0

# Post IDs, in the order they are appended below.
WELCOME=1 SHOWTELL=2 PRICE=3 GASTIP=4

msgs='[]'
add() { # pkg func args...
  local pkg="$1" fn="$2"; shift 2
  msgs="$(jq -c --arg caller "$ADDR" --arg pkg "$pkg" --arg fn "$fn" \
    --args '. + [{"@type":"/vm.m_call","caller":$caller,"send":"","max_deposit":"","pkg_path":$pkg,"func":$fn,"args":$ARGS.positional}]' \
    "$@" <<<"$msgs")"
}
post() { add "$COMMONS" Append "$@"; }

[ "$NEED_REGISTER" = 1 ] && add "$NOLINKS" Register
add "$LENS" NewClub gno-builders "Gno Builders" open

post club:gno-builders gno-builders "" 0 "Welcome to Gno Builders

Introduce yourself and tell us what you are shipping on Gno.land this month.

This club is a Fork Club demo. Every post lives in the commons and is never deleted; this club only decides what to show. If you disagree with how it is moderated, fork it: your fork keeps every post and changes only the rules."

post club:gno-builders gno-builders "" 0 "Show and tell: what is the smallest useful realm you have written?

Post its path. Bonus points if its Render page draws something fun."

post club:gno-builders gno-builders "" 0 "GNOT price predictions thread

Where do you see GNOT a year after mainnet? Moon or bust?"

post club:gno-builders gno-builders "" 0 "Gas tip for realms with heavy Render pages

Building strings in interpreted Gno costs roughly 20,000 to 28,000 gas per byte in our measurements. The native helpers in chain/markdown (MatchCharsetN, PercentEncodeURL, StripBidiAndZeroWidth) run as Go code for a fraction of that.

Fork Club swapped its stored regexps and routers for them and cut its realm's storage from 558 KB to 144 KB. Docs: https://docs.gno.land"

post club:gno-builders gno-builders "" "$GASTIP" "Follow-up: those numbers come from a local gnodev chain on Gno v1.8.0. Measure your own pages with gnokey query vm/qrender before and after."

post "anchor:$TAVERN" "" "$TAVERN" 0 "First round is on the house.

What are you building for the Gnome Tavern hackathon? This thread is embedded in the tavern page with one call to forkclub.Embed."

add "$LENS" Label gno-builders "$WELCOME" pin ""
add "$LENS" Label gno-builders "$PRICE" hide "Price talk belongs elsewhere"
add "$LENS" Fork gno-builders builders-strict "Builders, strict links" true
add "$LENS" SetPolicy builders-strict no-links

WORK="$(mktemp -d)"
TX="$WORK/seed-tx.json"
jq -n --argjson msgs "$msgs" \
  '{msg:$msgs, fee:{gas_wanted:"600000000", gas_fee:"1000000ugnot"}, signatures:null, memo:"Fork Club demo seed"}' >"$TX"

echo "Seeding $LENS as $ADDR in one transaction:"
jq -r '.msg[] | "  \(.func)(\(.args // [] | map(split("\n")[0] | .[0:48]) | join(", ")))"' "$TX"
echo

acct="$(query "auth/accounts/$ADDR" "")"
NUM="$(echo "$acct" | jq -r '.BaseAccount.account_number')"
SEQ="$(echo "$acct" | jq -r '.BaseAccount.sequence')"

if [ -n "${INSECURE_PASSWORD_STDIN:-}" ]; then
  echo "" | "$GNOKEY" sign ${HOME_ARGS[@]+"${HOME_ARGS[@]}"} -insecure-password-stdin -quiet \
    -tx-path "$TX" -chainid "$CHAIN_ID" -account-number "$NUM" -account-sequence "$SEQ" "$KEY"
else
  "$GNOKEY" sign ${HOME_ARGS[@]+"${HOME_ARGS[@]}"} \
    -tx-path "$TX" -chainid "$CHAIN_ID" -account-number "$NUM" -account-sequence "$SEQ" "$KEY"
fi

echo
echo "Simulating first..."
"$GNOKEY" broadcast -dry-run -remote "$REMOTE" "$TX"
echo
echo "Broadcasting..."
"$GNOKEY" broadcast -remote "$REMOTE" "$TX"
rm -rf "$WORK"
echo
echo "Seeded. Open the club at $LENS:c/gno-builders"
