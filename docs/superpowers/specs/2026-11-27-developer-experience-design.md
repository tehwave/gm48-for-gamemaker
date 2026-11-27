# gm48.net for GameMaker: Developer Experience

Date: 2026-11-27
Yardstick: [docs/GOALS.md](../../GOALS.md)

## Why

The engine works: 391 unit checks and the 12-step live check pass. The experience around it fails GOALS' main measure. A first-time developer can paste the IDs, call `award()` and see nothing, with nothing telling them why. The review on 2026-11-27 found five causes:

1. Failures are silent: an award or score made before the catalog loads is dropped, a wrong ID or Game ID prints nothing, missing IDs are only caught at sign-in, and a module that is off crashes with GameMaker's generic error.
2. Setup is about 12 steps: 2+N values copied from two dashboard pages, modules edited by hand, `obj_gm48` placed first in the Instance Creation Order, and an update import overwrites the IDs.
3. `show_leaderboard` and `submit` are not safe to call every Step, though the README teaches that pattern with `award`.
4. The README puts the optional menu, `wants_input` and `on_close` before achievements.
5. On gm48.net the public leaderboard sorts every score high to low whatever the board's order and lists every submission, and the dashboard spreads the values over several panels and needless buttons.

## Decisions

- **Calls are prefixed `gm48_`.** The beginner path is plain functions: `gm48_award`, `gm48_submit_score`, `gm48_show_leaderboard`, `gm48_wants_input`. `global.gm48.*` stays as the expert API, documented after the basics.
- **The dashboard gives one block to paste**, a whole script named `gm48_game`. It holds the address, Game ID, Client ID, modules (achievements and leaderboards on when the game has any, multiplayer off with a comment) and one macro per achievement and leaderboard.
- **Names are macros, not a struct**: `GM48_AWARD_FIRST_FLIGHT` (a UUID string) and `GM48_BOARD_HIGH_SCORE` (a number). Macros exist before any code runs, so a struct's script-initialisation order can never bite, and the code editor still lists them all after typing `GM48_`. The prefixes `GM48_AWARD_` and `GM48_BOARD_` are reserved for the block and never used by the package's own macros.
- **`gm48_game` is the team's script, not the package's.** The package never ships it, so an update import can't overwrite it. The team creates it once and pastes over it whenever they add an achievement or leaderboard. `gm48_config` keeps only the screens' options.
- **`obj_gm48` creates itself** on the first `gm48_` call. Placing it by hand still works and is no longer needed.
- **Nothing is dropped silently.** Every problem a developer can cause prints one `[gm48] …` line in GameMaker's Output, once per cause, saying what to do. In runs started from the IDE (`GM_build_type == "run"`) the same sentence also shows on screen in a small panel. Players never see these panels.
- **Early calls wait.** Awards and scores made before the catalog arrives are kept and checked when it does.
- **Repeated calls are safe.** `gm48_show_leaderboard` does nothing when that board is already open. `gm48_submit_score` ignores the same value on the same board within 2 seconds.
- **One event hub.** `gm48_on(type, fn)` returns a handle and `gm48_off(handle)` removes it. Several listeners can coexist. Types: `earned`, `scored`, `failed`, `signed_in`, `signed_out`, `catalog`, `opened`, `closed`. `on_event` and `on_close` go away (nothing is released yet).
- **The package does not pause the game.** It reports `opened` and `closed`, so a game that wants to pause can.
- **Custom screens keep their state.** `ui.draw: false` keeps the toasts, panels and input and skips only the drawing. Hit areas are added through the public `ui.hit(action, x, y, w, h)`.

## Multiplayer

Multiplayer isn't released, so its final shape is set now: names, events, messages and match state. A lobby screen comes later as an addition only, `gm48_show_lobby()`, drawn from the same functions and events. No later change renames, removes or reshapes anything below.

gm48.net already has everything the lobby needs: lobby and playing statuses, a public list of open matches, joining by code or by ID, player names and avatars, and results with placements. The relay passes bytes and needs no change.

**Functions:**

| Call | What it does |
| --- | --- |
| `gm48_host(options = {})` | Opens a match and takes the host seat. Options: `max_players` (2–16, default 4), `topology` (`"host"` or `"mesh"`, default `"host"`), `public` (default `false`: friends join by code), `metadata` (a struct). |
| `gm48_join(code_or_match)` | Joins by the six-character code, or by a match struct from the `matches` event. |
| `gm48_find_matches()` | Asks for the game's public matches. They arrive as the `matches` event. |
| `gm48_leave()` | Leaves. When the host leaves, the match ends for everyone. |
| `gm48_start_match()` | Host only. Moves the match from lobby to playing and tells everyone. |
| `gm48_kick(slot)` | Host only. |
| `gm48_send(data, to = undefined)` | Sends a struct, array, string or number. |
| `gm48_send_bytes(buffer, size, to = undefined)` | The same for a buffer, for experts. |
| `gm48_match()` | The match you're in, or `undefined`. |
| `gm48_match_results(placements, metadata = undefined)` | Host only. Placements are `[{ user_id, placement, stats }]`. |

`to` is `undefined` for the usual direction, or a player's slot:
- In a `"host"` match, a player's send goes to the host and the host's goes to everyone.
- In a `"mesh"` match, everyone's goes to everyone.

Every function returns at once. Answers and failures arrive as events.

**Signed out:** `gm48_host` and `gm48_join` open the sign-in screen and carry on by themselves once the player signs in. If the player closes the screen instead, `failed` says "Sign in to play online."

**`gm48_match()`:** returns `{ id, code, state, topology, max_players, public, host, slot, players }`.
- `state` is `"joining"`, `"lobby"` or `"playing"`.
- `host` is true when you host.
- `players` is a list of `{ slot, user_id, name, avatar, host, you }`. The host is always slot 0.

**Events** through `gm48_on`. Nothing needs `poll()`:

| Event | Fields |
| --- | --- |
| `match_joined` | `{ match }`: you're in, host or player |
| `player_joined` | `{ player }` |
| `player_left` | `{ player, reason }`, where reason is `"left"`, `"timed_out"`, `"kicked"` or `"replaced"` |
| `match_started` | `{ match }` |
| `match_ended` | `{ reason, message }`, where reason is `"left"`, `"closed"`, `"kicked"` or `"lost"`, and message is a sentence to show |
| `message` | `{ from, player, data }` |
| `bytes` | `{ from, player, buffer, size }`: the buffer lives only for that call |
| `matches` | `{ matches }`: each `{ id, host_name, players, max_players, metadata }` |
| `failed` | `{ feature: "multiplayer", id, reason }`, where id names the call |

**On the wire:** each relay payload starts with one byte the package owns:
- `0`: bytes;
- `1`: JSON data;
- `2`: a control message, JSON `{ kind }`. `kind: "start"` is the first.

A payload is at most 2048 bytes, so data is at most 2047. Bigger data fails with a sentence saying its size and the limit. Unknown tags and kinds are ignored. That lets the lobby add control messages (ready flags, say) without breaking a game built today.

`global.gm48.multiplayer` stays the struct behind these functions. Its `poll()` and `relay` are internal from now on.

## Out of scope

- The lobby screen (`gm48_show_lobby`). It is built later on the foundation above.
- Keeping held progress across launches.
- One error field instead of `message`, `note` and `last_error`.

## The beginner's path after this work

1. Import `gm48.yymps`.
2. Create a script named `gm48_game` and paste the block from the game's dashboard into it.
3. Write `gm48_award(GM48_AWARD_FIRST_FLIGHT);` where the player earns it, and run.

Then, for a leaderboard, at game over:

```gml
gm48_submit_score(GM48_BOARD_HIGH_SCORE, score);
gm48_show_leaderboard(GM48_BOARD_HIGH_SCORE);
```

## The paste block

```gml
/// gm48.net: Lantern Drift. Paste over this whole script whenever you add
/// an achievement or a leaderboard on your game's dashboard.
function gm48_game() {
    return {
        base_url: "https://gm48.net",
        game_id: 2166,
        client_id: "01a21eac-3022-7357-953e-78f238ade516",
        modules: {
            achievements: true,
            leaderboards: true,
            multiplayer: false, // true to play online; see your game's Multiplayer page
        },
    };
}

// Achievements: gm48_award(GM48_AWARD_FIRST_FLIGHT);
#macro GM48_AWARD_FIRST_FLIGHT "2a2a172a-40d8-4b3f-9301-5a36f93c5f9d" // First Flight

// Leaderboards: gm48_submit_score(GM48_BOARD_HIGH_SCORE, score);
#macro GM48_BOARD_HIGH_SCORE 44 // High Score
```

Names: the item's name in ASCII (`Str::ascii`), upper case, every run of other characters becomes one `_`, trimmed of `_`. An empty result becomes `ACHIEVEMENT_<n>` or `BOARD_<n>`, where n counts from 1 in creation order. A second item with the same name gets `_2`, a third `_3`. A name that starts with a digit is fine, because the prefix comes first.

Renaming an achievement renames its macro. Pasting the new block then makes GameMaker name the old macro the code still uses, which is loud and easy to fix.
