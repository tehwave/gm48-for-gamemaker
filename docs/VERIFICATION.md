# Verification

What has actually been run, and where. GameMaker LTS 2026 (IDE 2026.0.0.16, runtime 2026.0.0.23) on macOS, through `gm-cli run` (2.3.0), VM.

## Unit checks

`tools/test.sh` builds a copy of the project with `rm_tests` first and runs every suite headless. It passes only on a `GM48TESTS PASS` line. Latest run (2026-11-28): `GM48TESTS PASS 576`.

| Suite | Covers |
| --- | --- |
| `gm48_test_smoke` | the test runner itself |
| `gm48_test_util` | URL and form encoding, JSON, UUIDs, Unix time |
| `gm48_test_core` | device sign-in (pending, slow_down, expiry, denial), tokens, refresh and replay, sign-out, stored sessions, HTTP status handling, storage rules |
| `gm48_test_leaderboards` | paged loads without sign-in, page me and the pinned row, submit, kept better scores, refusals with the server's message |
| `gm48_test_leaderboards_every_step` | the same score every Step is sent once; a new run after two seconds is sent again |
| `gm48_test_achievements` | items from the catalog, awards, an award before the catalog loads, unknown achievements said with the real names, 409, failures held for retry, 429 cooldown |
| `gm48_test_catalog` | the public catalog at start, failures, surviving sign-out and session changes |
| `gm48_test_held` | awards and best scores kept while signed out, sent once after sign-in, 409 dropped quietly, awards by name before the catalog loads |
| `gm48_test_ui` | the menu label, toasts (timing, queue, the sign-in strip once), sign-in and leaderboard panels, input and mouse, sounds, reduced motion, layout at several GUI sizes and corners |
| `gm48_test_ui_draw` | icon fallbacks, ordinals, key and button labels, addresses and codes |
| `gm48_test_ui_every_step` | showing the open board every Step does nothing |
| `gm48_test_ui_review` | the closing key stays with the package; sign-in from the board returns to it |
| `gm48_test_ui_open_page` | opening the sign-in page from the panel |
| `gm48_test_ui_notice` | setup problems on screen in runs from the IDE, never in built games |
| `gm48_test_polish` | the heading setting, sign-out clearing loading, public requests after a cancelled sign-in, held awards across retries, restoring sign-ins, reduced-motion best scores, large icons, the leaderboard's safe margin, odd score text, font scales |
| `gm48_test_relay_protocol` | frame encoding and decoding against byte fixtures from the relay's protocol |
| `gm48_test_relay` | connect, HELLO, WELCOME, messages, joins and leaves, send rules, keepalive, timeouts |
| `gm48_test_multiplayer` | sessions on gm48.net, then the relay |
| `gm48_test_multiplayer_match` | match events, match state and struct messages through a real relay object |
| `gm48_test_settings` | the team's `gm48_game` merged with the screens' `gm48_config`, and a project without `gm48_game` |
| `gm48_test_events` | `gm48_on` and `gm48_off`, and the events the package emits |
| `gm48_test_problems` | each setup problem said once, in plain words |
| `gm48_test_api` | the `gm48_` functions, creating the client, and modules that are off |
| `gm48_test_api_multiplayer` | the `gm48_` multiplayer functions |
| `gm48_test_api_multiplayer_safe` | the multiplayer calls repeated every Step, as a game jam entry calls them |

## Screens

The screens draw in the window's real pixels through a scaled world matrix, whatever GUI size the game set, and the game's own GUI settings are never changed. A test project (see `reports/` in a local checkout) measured this first: at GUIs of 320x180, 480x270 and 1920x1080 and with a maximised GUI, text drawn this way was pixel-identical to a native GUI.

`tools/shots.sh` captured twenty-two screens in faked states on macOS (`GM48SHOTS PASS 22`, 2026-11-28), saved from the window's back buffer: the eight package states at 1280x720, the setup notice for runs from the IDE, the three multiplayer screens, seven sizes, and a failed sign-in under the "sign in again" note at 1280x720, a 480x270 GUI and 4:3:

- a 480x270 game GUI on a 1280x720 window (leaderboard, sign-in, pop-up);
- a 320x180 GUI on a 1920x1080 window;
- a 640x360 window, a 4:3 window, and a maximised GUI on a letterboxed window.

Each is sharp, inside the safe margin, and free of overlap. The same screenshot room ran as a GX.games build in Chromium: the generated SDF fonts render there, and the screens matched the desktop ones at the browser's canvas size. GX.games ignores `window_set_size`, and asking it for a 4:3 window made GameMaker report a game area taller than the canvas, so the package clips the area to the window.

## Live relay check

`tools/relay-test.sh <gm48-game-relay checkout>` starts the relay locally, mints two tickets, and runs `rm_relay_test`: a host and a peer connect from one runner, and the peer's byte reaches the host.

- Result on macOS: `GM48RELAY PASS host 0 heard peer 1` (latest run 2026-11-28).
- GameMaker's Async Networking event reports a relay disconnect without the WebSocket close code, as Dry Fire found too. The client reports code 0 with "The connection to the match was lost."
- `network_destroy()` sends no WebSocket close frame, so the relay sees code 1006 when a game closes its socket. Multiplayer leaves the session through gm48.net before closing.

## Relay closes and production TLS

- **GameMaker raises no Async Networking event when the relay closes a WebSocket.** (The live relay check's note above that a disconnect arrives without a close code is superseded by this.) Seen on macOS over `ws://` against a local relay: the relay logged `hello_failed` with code 4001 for a bad ticket, and the game got nothing. The client therefore treats silence as the signal. An open socket without WELCOME after 10 s could not join. After WELCOME, the relay answers every PING (sent every 5 quiet seconds), so 15 s without any frame means the room is gone. A failed send also closes. Multiplayer fetches one fresh ticket when a connection dies before WELCOME.
- **`wss://game-relay.gm48.net` connects natively.** On macOS, `network_socket_wss` reported a successful connect on port 443 to the production relay. With a deliberately invalid ticket the client then reported "Could not join the match." after 10 s, as designed. A real match over `wss://` needs a real ticket from gm48.net and is part of the live check below.

## Packages

`python3 tools/package.py <ProjectTool>` built `dist/gm48.yymps` (49 entries, including the screens' fonts, font licence and gm48 logo) and `dist/gm48-for-gamemaker-example.yyz` (98 entries) on 2026-11-28. Its checks passed: every package resource and included file is present, no example, test or `gm48_game` files are in the package, the example's `gm48_game` is the clean placeholder, and `PACKAGEVERSION` matches `GM48_VERSION`. A filled-in `gm48_game` was refused.

- A fresh LTS 2026 project with the package's files merged in compiled with `gm-cli compile` for `mac` and for `operagx` (the GX.games browser runtime).
- The example `.yyz` unpacked and compiled for `mac`.
- The IDE's own Tools > Import Local Package was not run here.

## Live check against a local gm48.net

`tools/live-test.sh <gm48.net checkout> <relay checkout> <records.json>` runs `rm_live_test` against a local gm48.net (served as `https://gm48.test`; the package refuses an address without https) and a local relay. The catalog loads without a sign-in, and an award and a score are made while signed out. Then two clients sign in with the device flow (the script approves each code in the local database for a test user), the held award and score land, and they submit scores, open the board on the player's page, award an achievement, host and join a match, leave it, rejoin it and get kicked from it, and restore a saved sign-in. A full run is `GM48LIVE PASS 13 checks`.

Desktop (macOS, VM), `GM48LIVE PASS 13 checks` (latest run 2026-11-28, with fresh records, against the relay with kicked players told why: tehwave/gm48-game-relay#1), and earlier the GX.games browser runtime (`gm-cli package --target operagx`, served from `http://localhost:8766` in Chromium), `GM48LIVE PASS 12 checks`, whose last check is that the browser build keeps no saved sign-in:

- The catalog loads without a token, and an award and a score made signed out are held.
- Device sign-in for two players, and the host's profile loads.
- The held award and score land after sign-in.
- A score is stored without a Game-Token, and one over the leaderboard's highest score is refused with "The score is outside this leaderboard's limits."
- The board opens on the player's page with their best and rank, and the achievement is awarded without a Game-Token.
- A session is hosted, a second player joins by code, the host receives the player's message through the relay, and the host sees the player leave.
- The player rejoins by code and the host kicks them with `gm48_kick`: the player's client ends the match with `GM48_REASON_KICKED`, and the host hears the player leave with `GM48_REASON_KICKED`. This needs a relay that tells the kicked player why (gm48-game-relay 2c84884 or later).
- A saved desktop sign-in restores after a restart (desktop), or no sign-in is kept (browser).

The live check does not draw the screens, so achievement icons loading from gm48.net (and falling back in a browser that refuses them) are covered by the unit checks only.

Earlier browser findings that still hold:

- **Error replies arrive with their HTTP status but an empty body.** The client keeps polling on a bodiless 400, reads a bodiless 401 on the code request as a wrong Client ID, treats a bodiless 400 on a token refresh as `invalid_grant`, and gives leaderboard refusals (403, 422, 429) the package's own sentences.
- **The runtime pauses the game when the page loses focus**, which stops polling until the player returns.

Not run: an HTML5 export from the IDE (gm-cli cannot build HTML5), Windows (the PC builds over SSH but needs its desktop session to run a game), Linux, YYC, and a full match over `wss://`.
