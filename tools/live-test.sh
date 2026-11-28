#!/usr/bin/env bash
# Live check against a local gm48.net and relay. The catalog loads without a sign-in, an award
# and a score made signed out are held, then two real clients sign in with the device
# flow (the held award and score land), submit scores (one over the leaderboard's limit), award an achievement, play a match
# through the relay (the player leaves, rejoins and is kicked), and restore a saved desktop sign-in. The run passes on
# "GM48LIVE PASS 13 checks".
#
# usage: tools/live-test.sh <gm48.net checkout> <gm48-game-relay checkout> <records.json>
#
# The local site must be served over https: the package refuses a base_url without it.
#
# records.json holds the local test records:
#   {"base_url":"https://gm48.test","game_id":1,"client_id":"…","leaderboard_id":1,
#    "achievement_uuid":"…","held_uuid":"…","host_id":1,"peer_id":2,"host_name":"Live Check Host"}
#
# Each sign-in code is approved directly in the local database for the matching test user,
# the same change gm48.net's approval page makes, so no password is typed anywhere.
set -u
SITE="${1:?usage: tools/live-test.sh <gm48.net checkout> <relay checkout> <records.json>}"
RELAY="${2:?relay checkout}"
RECORDS="${3:?records.json}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PORT=8787
field() { python3 -c "import json,sys; print(json.load(open(sys.argv[1]))[sys.argv[2]])" "$RECORDS" "$1"; }

# Another relay already on the port would answer instead of this checkout's, and this one
# would fail to start without a word: stop instead.
if curl -sf "http://127.0.0.1:$PORT/healthz" > /dev/null 2>&1; then
  echo "Port $PORT already has a relay (lsof -nP -iTCP:$PORT -sTCP:LISTEN shows which). Stop it, then run this again." >&2
  exit 2
fi

(cd "$RELAY" && GM48_CALLBACK_URL= LOG_LEVEL=warn PORT=$PORT exec node src/server.js > "${TMPDIR:-/tmp}/gm48-relay.log" 2>&1) &
RELAY_PID=$!
trap 'kill $RELAY_PID $RUN_PID 2>/dev/null' EXIT
for _ in $(seq 1 50); do curl -sf "http://127.0.0.1:$PORT/healthz" > /dev/null && break; sleep 0.2; done

export GM48_TEST_PREPARE="cat > scripts/gm48_live_config/gm48_live_config.gml <<GML
function gm48_live_config() {
    return { base_url: \"$(field base_url)\", game_id: $(field game_id), client_id: \"$(field client_id)\", leaderboard_id: $(field leaderboard_id), achievement_uuid: \"$(field achievement_uuid)\", held_uuid: \"$(field held_uuid)\", host_name: \"$(field host_name)\" };
}
GML"
export GM48_TEST_LOG="$(mktemp "${TMPDIR:-/tmp}/gm48-live.XXXXXX")"
ATTEMPT_SECONDS="${ATTEMPT_SECONDS:-420}" "$ROOT/tools/test.sh" --room rm_live_test --marker GM48LIVE --attempts 1 > "$GM48_TEST_LOG.result" 2>&1 &
RUN_PID=$!

approve() { # $1 role, $2 user id
  local code=""
  for _ in $(seq 1 240); do
    code="$(grep -a -o "\[GM48LIVE\] code $1 [A-Z0-9-]*" "$GM48_TEST_LOG" 2>/dev/null | tail -1 | awk '{print $4}' | tr -d '-')"
    [ -n "$code" ] && break
    kill -0 $RUN_PID 2>/dev/null || return 1
    sleep 1
  done
  [ -n "$code" ] || return 1
  (cd "$SITE" && valet php artisan tinker --execute "echo DB::table('oauth_device_codes')->where('user_code', '$code')->update(['user_id' => $2, 'user_approved_at' => now()]);" 2>/dev/null | tail -1 | sed "s/^/approved $1: /")
}
approve host "$(field host_id)"
approve peer "$(field peer_id)"

wait $RUN_PID
cat "$GM48_TEST_LOG.result"
grep -a "\[GM48LIVE\] ok" "$GM48_TEST_LOG" | sed 's/^.*\[GM48LIVE\] /  /'
grep -q "GM48LIVE PASS" "$GM48_TEST_LOG.result"
