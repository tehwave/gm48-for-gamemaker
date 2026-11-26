# gm48 for GameMaker

Give your game gm48.net sign-in, online leaderboards, achievements and online multiplayer with one GameMaker package, set up in four steps.

Players sign in by approving a short code on gm48.net, so your build carries no passwords or secrets. It works the same in desktop builds and the HTML5 export.

![The example's sign-in screen, showing a code to approve on gm48.net](docs/screenshots/02-start-waiting.png)

## Download

- `gm48.yymps`: the package to import into your game.
- `gm48-for-gamemaker-example.yyz`: the example project, with a room for each feature.

Both are on the [releases page](https://github.com/tehwave/gm48-for-gamemaker/releases). You need GameMaker LTS 2026.

## Add It to Your Game

1. In GameMaker, choose **Tools > Import Local Package**, pick `gm48.yymps` and import everything.
2. Put `obj_gm48` in your first room, first in the room's Instance Creation Order. It is persistent, so place it once.
3. Your game needs a page on gm48.net, which you get by submitting it to the game jam. Open **Dashboard**, your game, then **Leaderboards** or **Achievements** and choose **Set up sign-in**, or open **Multiplayer** and enable it. Copy the **Game ID** and **Client ID** into `gm48_config`. They tell gm48.net which game is asking.
4. In `gm48_config`, set the modules your game uses to `true`. Players are only asked for what is on.

```gml
function gm48_config() {
    return {
        base_url: "https://gm48.net",
        game_id: 1234,               // your Game ID
        client_id: "your-client-id", // your Client ID
        modules: { leaderboards: true, achievements: false, multiplayer: true },
    };
}
```

Everything is reached through `global.gm48`, from your own objects (not `obj_gm48`). Every call returns at once, and gm48.net's answers arrive in `obj_gm48`'s Async events, so your game keeps running.

## Sign-In

Start sign-in from a button, show the code while the player approves it, and open the page for them:

```gml
// Step
if (keyboard_check_pressed(vk_enter)) {
    if (global.gm48.phase == "signed_out") global.gm48.sign_in();
    else if (global.gm48.phase == "waiting") global.gm48.open_sign_in_page();
}

// Draw GUI
gm48_sign_in_panel(320, 200, 640);
```

`open_sign_in_page()` opens gm48.net with the code filled in, so a player who is already signed in approves with one click. The panel also shows the address and the code, for players whose browser blocks the new tab.

Read `global.gm48.ready` before anything that needs a player, and `global.gm48.user.name` to greet them. `global.gm48.message` always holds a sentence you can show. When `global.gm48.session_generation` changes, a different player signed in: reset their progress.

Desktop builds remember the player between launches. Browser builds ask again each visit, because every hosted game shares one web address and tokens are kept out of shared browser storage.

## Leaderboards

```gml
global.gm48.leaderboards.submit(3, score);       // 3 is the leaderboard ID from your dashboard; score is your game's
global.gm48.leaderboards.load(3);                // call when the leaderboard screen opens

var _board = global.gm48.leaderboards.board(3);
// _board.scores, _board.mine, _board.loading, _board.note
```

Scores can be numbers or times like `"01:23"`, and you can attach a struct as meta. When gm48.net keeps a better score or refuses one, `_board.note` says why in a sentence for the player.

## Achievements

```gml
// In your game's Step, while the condition is true:
if (chest_opened) global.gm48.achievements.award("aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee");

// In your interface:
if (global.gm48.achievements.earned("aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee")) draw_text(x, y, "Earned");
```

Copy each achievement's UUID from your dashboard. `award()` is safe to call every Step: it sends once, and a failed award waits until you call `retry()` from a button. Show "Earned" only when `earned()` says so, because that means gm48.net confirmed it.

## Multiplayer

Host or join once `global.gm48.ready` is true:

```gml
global.gm48.multiplayer.host({ topology: "host", max_players: 4 });   // or join_code("K7PQ2M")

// Step
var _events = global.gm48.multiplayer.poll();
var _relay = global.gm48.multiplayer.relay;
// handle "welcome", "join", "leave", "message" and "closed" events
// send with _relay.send_to_host(buffer, size) or _relay.send_to_all(buffer, size)
```

The host is always slot 0. In a `"host"` room, players send to the host and the host sends to everyone; in a `"mesh"` room, everyone sends to everyone. Share `global.gm48.multiplayer.session.join_code` so friends can join, and call `leave()` when a player quits. The example's multiplayer room is a small, complete match to copy from.

## Security

Your build holds only your Game ID and Client ID, and neither is a secret. A player's sign-in can only act as that player, in your game, with the permissions they approved.

A player can still send a score through their own sign-in, as with any client-side game. On your leaderboard's settings page, the optional cheat checks refuse scores outside a range you set and limit how often a player can submit, and the scores page can disqualify a player.

## Troubleshooting

| What you see | What to check |
| --- | --- |
| "Fill in your Game ID and Client ID" | Copy both from your dashboard into `gm48_config`. |
| "This build is not set up for gm48.net sign-in" | The Client ID is wrong, or sign-in was not set up for this game. |
| `global.gm48` is undefined | Put `obj_gm48` first in your first room's Instance Creation Order. |
| A module is `undefined` | Turn it on in `gm48_config.modules`, then sign in again. |
| Leaderboard notes say the score is outside the limits | Check the cheat checks on the leaderboard's settings page. |
| "Could not join the match." | The join code was wrong, or the host left. Host or join again. |

## Tests

- `tools/test.sh` runs every GML check headless and passes on `GM48TESTS PASS`.
- `tools/relay-test.sh <gm48-game-relay checkout>` runs a host and a player through a local relay.
- `tools/shots.sh` saves a screenshot of every example screen.

On Windows, run them from Git Bash on the desktop. If a run cannot start, open the project in GameMaker, move `rm_tests` to the top of the room order and press F5. `docs/VERIFICATION.md` lists what has been run.

## Packaging

`python3 tools/package.py <ProjectTool>` builds `dist/gm48.yymps` and the example `.yyz`. On macOS, ProjectTool is at `/Applications/GameMaker LTS 2026.app/Contents/MacOS/arm64/packages/project-tool-osx-arm64/ProjectTool`.

## Licences

Code: MIT, see `LICENSE`. The example's Montserrat font: SIL Open Font License, see `datafiles/OFL-Montserrat.txt`.
