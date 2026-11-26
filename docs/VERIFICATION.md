# Verification

What has actually been run, and where. GameMaker LTS 2026 (IDE 2026.0.0.16, runtime 2026.0.0.23) on macOS, through `gm-cli run` (2.3.0), VM.

## Unit checks

`tools/test.sh` builds a copy of the project with `rm_tests` first and runs every suite headless. It passes only on a `GM48TESTS PASS` line.

| Suite | Covers |
| --- | --- |
| `gm48_test_util` | URL and form encoding, JSON, UUIDs, Unix time |
| `gm48_test_core` | device sign-in (pending, slow_down, expiry, denial), tokens, refresh and replay, sign-out, stored sessions, HTTP status handling, storage rules |
| `gm48_test_leaderboards` | submit, load, kept better scores, refusals with the server's message |
| `gm48_test_achievements` | catalog, awards, 409, failures held for retry, 429 cooldown |
| `gm48_test_relay_protocol` | frame encoding and decoding against byte fixtures from the relay's protocol |
| `gm48_test_relay` | connect, HELLO, WELCOME, messages, joins and leaves, send rules, keepalive, timeouts |

## Live relay check

`tools/relay-test.sh <gm48-game-relay checkout>` starts the relay locally, mints two tickets, and runs `rm_relay_test`: a host and a peer connect from one runner, and the peer's byte reaches the host.

- Result on macOS: `GM48RELAY PASS host 0 heard peer 1`.
- GameMaker's Async Networking event reports a relay disconnect without the WebSocket close code, as Dry Fire found too. The client reports code 0 with "The connection to the match was lost."
- `network_destroy()` sends no WebSocket close frame, so the relay sees code 1006 when a game closes its socket. Multiplayer leaves the session through gm48.net before closing.
