#!/usr/bin/env bash
# Live check against a local gm48 game relay: a host and a peer connect from one GameMaker
# run, the peer sends a byte to the host, and the run passes on "GM48RELAY PASS".
#
# usage: tools/relay-test.sh <path to a gm48-game-relay checkout with node_modules>
set -u
RELAY="${1:?usage: tools/relay-test.sh <gm48-game-relay checkout>}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PORT=8787

(cd "$RELAY" && GM48_CALLBACK_URL= LOG_LEVEL=warn PORT=$PORT exec node src/server.js > "${TMPDIR:-/tmp}/gm48-relay.log" 2>&1) &
RELAY_PID=$!
trap 'kill $RELAY_PID 2>/dev/null' EXIT
for _ in $(seq 1 50); do
  curl -sf "http://127.0.0.1:$PORT/healthz" > /dev/null && break
  sleep 0.2
done
curl -sf "http://127.0.0.1:$PORT/healthz" > /dev/null || { echo "The relay did not start. Log: ${TMPDIR:-/tmp}/gm48-relay.log" >&2; exit 2; }

SID="gm48-$(date +%s)"
HOST_TICKET="$(cd "$RELAY" && node scripts/mint-ticket.js --sid "$SID" --slot 0 --max 4 --ttl 600)"
PEER_TICKET="$(cd "$RELAY" && node scripts/mint-ticket.js --sid "$SID" --slot 1 --sub 2 --max 4 --ttl 600)"

export GM48_TEST_PREPARE="cat > scripts/gm48_relay_test_tickets/gm48_relay_test_tickets.gml <<GML
function gm48_relay_test_tickets() {
    return { url: \"ws://127.0.0.1:$PORT\", host: \"$HOST_TICKET\", peer: \"$PEER_TICKET\" };
}
GML"
"$ROOT/tools/test.sh" --room rm_relay_test --marker GM48RELAY --attempts 3
