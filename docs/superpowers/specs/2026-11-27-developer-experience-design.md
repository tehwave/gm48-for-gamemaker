# gm48.net for GameMaker: Developer Experience

Date: 2026-11-27, revised 2026-11-28 with Peter's answers
Yardstick: [docs/GOALS.md](../../GOALS.md)

## Why

The engine works: 391 unit checks and the 12-step live check pass. The experience around it fails GOALS' main measure. A first-time developer can paste the IDs, call `award()` and see nothing, with nothing telling them why. The review on 2026-11-27 found five causes:

1. Failures are silent: an award or score made before the catalog loads is dropped, a wrong ID or Game ID prints nothing, missing IDs are only caught at sign-in, and a module that is off crashes with GameMaker's generic error.
2. Setup is about 12 steps: 2+N values copied from two dashboard pages, modules edited by hand, `obj_gm48` placed first in the Instance Creation Order, and an update import overwrites the IDs.
3. `show_leaderboard` and `submit` are not safe to call every Step, though the README teaches that pattern with `award`.
4. The README puts the optional menu, `wants_input` and `on_close` before achievements.
5. On gm48.net the public leaderboard sorts every score high to low whatever the board's settings and lists every submission. The dashboard spreads the setup over three pages and needless buttons.

## The developer's path after this work

1. Import `gm48.yymps`.
2. Create a script named `gm48_game` and paste the setup block from the game's GameMaker page on gm48.net. This happens once.
3. Copy an achievement's line from the same page and paste it where the player earns it: `gm48_award("First Flight");`. Run.

Then, for a leaderboard, at game over:

```gml
gm48_submit_score("High Score", score);
gm48_show_leaderboard("High Score");
```

Adding an achievement or a leaderboard later needs nothing in the game but its line. The package loads the game's achievements and leaderboards from gm48.net when it starts.

## Decisions

### Setup

- **The setup block is pasted once.** It is a whole script named `gm48_game` holding the address, the Game ID, the Client ID and the modules:

  ```gml
  /// gm48.net for GameMaker: Lantern Drift. Your game's settings, pasted once.
  /// Turn a module on or off here whenever you like; nothing else needs copying again.
  function gm48_game() {
      return {
          base_url: "https://gm48.net",
          game_id: 2166,
          client_id: "01a21eac-3022-7357-953e-78f238ade516",
          modules: {
              achievements: true,
              leaderboards: true,
              multiplayer: false, // true to play online
          },
      };
  }
  ```

- **Modules come from the game's content when the block is copied.**
  - achievements are on when the game has any achievement, and leaderboards when it has any leaderboard;
  - multiplayer is always off in the copy;
  - the team switches modules by hand afterwards.
- **`gm48_game` is the team's script, not the package's.** The package never ships it, so an update import can't overwrite it. `gm48_config` keeps only the screens' options.
- **`obj_gm48` creates itself** on the first `gm48_` call. Placing it by hand still works and is no longer needed.
- **Turning a module on after players have signed in:** a saved sign-in that lacks the new module's permission is not used. The player is asked to sign in again, on the sign-in screen until they do: "This game now has leaderboards. Sign in again to keep your scores." Everything they earn meanwhile is held, as when signed out.

### Calls

- **Calls are prefixed `gm48_`.** The beginner path is plain functions. `global.gm48.*` stays as the expert API, documented after the basics.
- **Achievements and leaderboards are called by their name on gm48.net.**
  - Matching ignores case and runs of spaces: `"first  flight"` finds "First Flight".
  - A UUID (achievements) or a numeric ID (leaderboards) works too, for experts.
  - Names are unique per game for each kind; gm48.net refuses a second "First Flight".
- **Names that aren't found are said**, with the game's real names: "gm48_award: there's no achievement called "First Fligt". This game's achievements are: First Flight, Night Owl."
- **Repeated calls are safe.** `gm48_award` sends once. `gm48_show_leaderboard` does nothing when that board is already open. `gm48_submit_score` ignores the same value on the same board within 2 seconds.
- **Early calls wait.** Awards and scores made before the catalog arrives are kept and checked when it does.
- **Every value a developer passes or compares is a package macro**, so a typo is a compile error and the editor autocompletes:
  - events: `GM48_EVENT_*`;
  - match states: `GM48_MATCH_*`;
  - reasons: `GM48_REASON_*`;
  - topologies: `GM48_TOPOLOGY_*`.
  An unknown event passed to `gm48_on` is said once.

### Sign-in

Players sign in for their awards and scores to count. The developer builds nothing for it:
- the achievement pop-up and the leaderboard screen offer sign-in;
- what was earned before signing in lands afterwards;
- signed-out players still see boards.

`gm48_sign_in`, `gm48_player` and the account menu item are for teams who want more.

### Nothing is silent

- Every problem a developer can cause prints one `[gm48] …` line in GameMaker's Output, once per cause, saying what to do.
- In runs started from the IDE (`GM_build_type == "run"`), the same sentence also shows on screen in a small panel labelled "For you, not your players".
- Built games never show the panel.

### Events

`gm48_on(GM48_EVENT_…, fn)` returns a handle, and `gm48_off(handle)` removes it. Several listeners can coexist. `on_event`, `on_close` and `poll()` go away; nothing is released yet.

| Macro | Value | Fields |
| --- | --- | --- |
| `GM48_EVENT_EARNED` | `"earned"` | `{ uuid, name, held }` |
| `GM48_EVENT_SCORED` | `"scored"` | `{ id, name, value, held }` |
| `GM48_EVENT_FAILED` | `"failed"` | `{ feature, id, reason }`: feature is `"achievements"`, `"leaderboards"`, `"multiplayer"` or `"setup"` |
| `GM48_EVENT_SIGNED_IN` | `"signed_in"` | `{ user }` |
| `GM48_EVENT_SIGNED_OUT` | `"signed_out"` | `{}` |
| `GM48_EVENT_CATALOG` | `"catalog"` | `{ loaded, failed }` |
| `GM48_EVENT_OPENED` | `"opened"` | `{ panel }` |
| `GM48_EVENT_CLOSED` | `"closed"` | `{ panel, choice }` |

The multiplayer events are listed under Multiplayer.

### Screens

- **The package never pauses the game.** It reports `GM48_EVENT_OPENED` and `GM48_EVENT_CLOSED`, so a game that wants to pause can.
- **Custom screens keep their state.** `ui.draw: false` keeps the toasts, panels and input and skips only the drawing. Hit areas are added through the public `ui.hit(action, x, y, w, h)`.

### gm48.net

- **One GameMaker page per game.** It replaces the Achievements, Leaderboards and Multiplayer sidebar entries.
  - It leads with the setup block and one "Copy GML" button.
  - Below are three tabs: Achievements, Leaderboards and Multiplayer.
  - Each item's row has "Copy GML" for its line.
  - Editing an item stays a page of its own.
  - The old pages' addresses redirect to the matching tab.
- **The public leaderboard is a board of players.**
  - Each player has one row with their best qualified score, ranked by the board's own setting (higher or lower is better, numbers or times), exactly as the game draws it.
  - This holds whatever "keep one score per player" says. That setting only decides what gm48.net stores.
  - The podium is the same top three.
- **Plain words** on the dashboard, with no "API", "persist", "UUID" or "unlock conditions".

## Multiplayer

Multiplayer isn't released, so its final shape is set now: names, events, messages and match state. A lobby screen comes later as an addition only, `gm48_show_lobby()`, drawn from the same functions and events. No later change renames, removes or reshapes anything below.

gm48.net already has everything the lobby needs: lobby and playing statuses, a public list of open matches, joining by code or by ID, player names and avatars, and results with placements. The relay passes bytes and needs no change.

**Functions:**

| Call | What it does |
| --- | --- |
| `gm48_host(options = {})` | Opens a match and takes the host seat. Options: `max_players` (2–16, default 4), `topology` (`GM48_TOPOLOGY_HOST` or `GM48_TOPOLOGY_MESH`, default host), `public` (default `false`: friends join by code), `metadata` (a struct). |
| `gm48_join(code_or_match)` | Joins by the six-character code, or by a match struct from the matches event. |
| `gm48_find_matches()` | Asks for the game's public matches. They arrive as `GM48_EVENT_MATCHES`. |
| `gm48_leave()` | Leaves. When the host leaves, the match ends for everyone. |
| `gm48_start_match()` | Host only. Moves the match from lobby to playing and tells everyone. |
| `gm48_kick(slot)` | Host only. |
| `gm48_send(data, to = undefined)` | Sends a struct, array, string or number. |
| `gm48_send_bytes(buffer, size, to = undefined)` | The same for a buffer, for experts. |
| `gm48_match()` | The match you're in, or `undefined`. |
| `gm48_match_results(placements, metadata = undefined)` | Host only. Placements are `[{ user_id, placement, stats }]`. |

`to` is `undefined` for the usual direction, or a player's slot:
- In a host match, a player's send goes to the host and the host's goes to everyone.
- In a mesh match, everyone's goes to everyone.

Every function returns at once. Answers and failures arrive as events.

**Signed out:** `gm48_host` and `gm48_join` open the sign-in screen and carry on by themselves once the player signs in. If the player closes the screen instead, `GM48_EVENT_FAILED` says "Sign in to play online."

**`gm48_match()`:** returns `{ id, code, state, topology, max_players, public, host, slot, players }`.
- `state` is `GM48_MATCH_JOINING`, `GM48_MATCH_LOBBY` or `GM48_MATCH_PLAYING`.
- `host` is true when you host.
- `players` is a list of `{ slot, user_id, name, avatar, host, you }`. The host is always slot 0.

**Events:**

| Macro | Value | Fields |
| --- | --- | --- |
| `GM48_EVENT_MATCH_JOINED` | `"match_joined"` | `{ match }`: you're in, host or player |
| `GM48_EVENT_PLAYER_JOINED` | `"player_joined"` | `{ player }` |
| `GM48_EVENT_PLAYER_LEFT` | `"player_left"` | `{ player, reason }`, where reason is `GM48_REASON_LEFT`, `_TIMED_OUT`, `_KICKED` or `_REPLACED` |
| `GM48_EVENT_MATCH_STARTED` | `"match_started"` | `{ match }` |
| `GM48_EVENT_MATCH_ENDED` | `"match_ended"` | `{ reason, message }`, where reason is `GM48_REASON_LEFT`, `_CLOSED`, `_KICKED` or `_LOST`, and message is a sentence to show |
| `GM48_EVENT_MESSAGE` | `"message"` | `{ from, player, data }` |
| `GM48_EVENT_BYTES` | `"bytes"` | `{ from, player, buffer, size }`: the buffer lives only for that call |
| `GM48_EVENT_MATCHES` | `"matches"` | `{ matches }`: each `{ id, host_name, player_count, max_players, metadata }` |

The reason macros' values are `"left"`, `"timed_out"`, `"kicked"`, `"replaced"`, `"closed"` and `"lost"`. The state macros' values are `"joining"`, `"lobby"` and `"playing"`. The topology macros' values are `"host"` and `"mesh"`.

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
