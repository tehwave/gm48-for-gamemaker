# gm48.net for GameMaker

Add gm48.net sign-in, achievements and leaderboards to your GameMaker game, with online multiplayer when you want it. Make your achievements and leaderboards on gm48.net, write a few lines, and the package draws the sign-in screen, the achievement pop-ups and the leaderboard for you, in gm48's style.

Players sign in by approving a short code on gm48.net, so your build carries no passwords or secrets. It works the same in desktop and browser builds, and anything a player earns before signing in is kept until they do.

![A leaderboard drawn by the package: the top eight players, with the player's own row highlighted](docs/screenshots/06-leaderboard.png)

## Download

- `gm48.yymps`: the package to import into your game.
- `gm48-for-gamemaker-example.yyz`: the example project, with a room for each feature.

Both are on the [releases page](https://github.com/tehwave/gm48-for-gamemaker/releases). You need GameMaker LTS 2026.

## Add It to Your Game

1. In GameMaker, choose **Tools > Import Local Package**, pick `gm48.yymps` and import everything.
2. Put `obj_gm48` in your first room, first in the room's Instance Creation Order. It is persistent, so place it once. It also draws the package's screens.
3. Your game needs its page on gm48.net, which is created when you submit your game to the gm(48). Open **Dashboard**, your game, then **Leaderboards** or **Achievements** and choose **Set up sign-in**. Copy the **Game ID** and **Client ID** into `gm48_config`.
4. Open the script `gm48_config`, paste your two IDs and set the modules your game uses to `true`. Leave the rest as it is.

```gml
base_url: "https://gm48.net",
game_id: 1234,               // your Game ID
client_id: "your-client-id", // your Client ID
modules: { leaderboards: true, achievements: true, multiplayer: false },
```

5. Add the sign-in item to your menu (next section), run your game and choose it. The sign-in screen opens with a code to approve on gm48.net.

Everything is reached through `global.gm48`. Every call returns at once and gm48.net answers in the background, so your game keeps running.

## Your Menu

Add one item to your own main menu, in your own style. The package gives you its text and handles the rest:

Put these in your menu object's events:

```gml
// Draw GUI: the item's text is "Sign in to gm48", or "Sign out Ada" once signed in
draw_text(x, y, global.gm48.ui.account_label());

// When the player chooses it
global.gm48.ui.account_pressed();
```

Choosing it opens the sign-in screen. The player presses Enter (or clicks **Open in browser**) to open gm48.net with the code already filled in, or opens the address on another device and types the code. The screen closes by itself once they approve it.

![The sign-in screen over a game's menu, showing the address and a code to enter](docs/screenshots/02-sign-in-waiting.png)

While one of the package's screens is open it uses the keyboard and gamepad, so put this at the top of each Step event that reads input:

```gml
if (global.gm48.ui.wants_input()) exit;
```

Desktop builds remember the player between launches. Browser builds ask again each visit, because every hosted game shares one web address and tokens stay out of shared browser storage.

## Achievements

Create achievements on your game's dashboard. Each one has a **Copy code** button that copies the exact line to paste where the player earns it:

```gml
global.gm48.achievements.award("aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee"); // First Flight
```

It is safe to call every Step while the condition is true: it sends once. A pop-up shows the achievement's name, description and icon from gm48.net.

![An achievement pop-up in the top-right corner](docs/screenshots/04-toast.png)

When the player isn't signed in yet, the achievement is kept and the first pop-up offers to sign in with F1 (F2 in browser builds, where F1 opens the browser's help). Once they sign in, it is sent to gm48.net.

![The same pop-up with a strip under it: Sign in to gm48 to keep it, and an F1 Sign in button](docs/screenshots/05-toast-sign-in.png)

## Leaderboards

Create a leaderboard on your game's dashboard and copy its line with **Copy code**. Submit the run's score at game over, then show the board:

```gml
global.gm48.leaderboards.submit(3, score); // 3 is the leaderboard ID that Copy code gives you
global.gm48.ui.show_leaderboard(3);
```

The board opens on the player's page, eight players at a time, with their row highlighted. When they are further down, their own row stays pinned at the bottom with their real place. Left and right change pages.

![A leaderboard where the player is 23rd: the top seven, a gap, and the player's row at the bottom](docs/screenshots/07-leaderboard-your-place.png)

Signed out, the board still shows, and the player's score waits until they sign in. Only their best score per board is kept until then.

![A signed-out leaderboard with a bar: You scored 12400. Sign in to gm48 to put it on this board.](docs/screenshots/08-leaderboard-signed-out.png)

To hear which prompt closed a screen, listen for the closed event:

```gml
global.gm48.on(GM48_EVENT_CLOSED, function(_event) {
    // _event.panel is "sign_in" or "leaderboard"; _event.choice is "play_again", "menu", "back" or "signed_in"
    if (_event.panel == "leaderboard" && _event.choice == "play_again") room_restart();
    if (_event.panel == "leaderboard" && _event.choice == "menu") room_goto(rm_menu);
});
```

`on` returns a handle, and `global.gm48.off(handle)` stops listening. A listener from an object should be removed in that object's Clean Up event.

Scores can be numbers or times like `"01:23"`, and you can pass a struct as a third argument to save with the score.

## Make It Your Own

The screens fit any game: they draw in the window's real pixels whatever GUI size your game uses (a 320x180 pixel-art GUI included), size themselves from the window, and stay inside the game's area. Set `ui.scale` to make them bigger or smaller, for example `1.25` for players who want larger text.

Turn on `ui.reduced_motion` to replace slides and pops with plain fades; tie it to your game's own accessibility setting. Set `ui.leaderboard_heading` to rename the leaderboard screen ("Leaderboards" by default), and `ui.prompts` to rename its two prompts. Set `ui.sound` to your own sound assets to play one when a pop-up appears, a prompt is chosen or a screen closes.

To draw everything yourself, set `ui.enabled` to `false`, copy `gm48_ui_draw` and `gm48_ui_theme` into your game under new names, and change what you like. Each drawing function says what it draws. The state to draw from is all public:

- `global.gm48.leaderboards.board(id)`: `rows`, `page`, `pages`, `rank`, `you`, `loading`, `note`.
- `global.gm48.achievements.items`: every achievement, with `earned`.
- `global.gm48.catalog`: the game's achievements and leaderboards, loaded at start without a sign-in.
- `global.gm48.on(type, fn)`: hear `GM48_EVENT_EARNED`, `GM48_EVENT_SCORED`, `GM48_EVENT_SIGNED_IN`, `GM48_EVENT_SIGNED_OUT`, `GM48_EVENT_CATALOG`, `GM48_EVENT_OPENED` and `GM48_EVENT_CLOSED` as they happen.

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

Before anyone signs in, the package loads your game's achievements and leaderboards from gm48.net. That only reads what your game's page on gm48.net already shows.

A player can still send a score through their own sign-in, as with any client-side game. On your leaderboard's settings page, the optional cheat checks refuse scores outside a range you set and limit how often a player can submit, and the scores page can disqualify a player.

## Troubleshooting

| What you see | What to check |
| --- | --- |
| "Fill in your Game ID and Client ID" | Copy both from your dashboard into `gm48_config`. |
| "This build is not set up for gm48.net sign-in" | The Client ID is wrong, or sign-in was not set up for this game. |
| `global.gm48` is undefined | Put `obj_gm48` first in your first room's Instance Creation Order. |
| No pop-ups or screens appear | Check that `obj_gm48` is in your first room and `ui.enabled` is `true`. |
| "Could not load this game from gm48.net." | Check the Game ID, then call `global.gm48.load_catalog()` to try again. |
| An achievement isn't kept while signed out | Its UUID must be on your dashboard; copy it with **Copy code**. |
| A module is `undefined` | Turn it on in `gm48_config.modules`, then sign in again. |
| Leaderboard notes say the score is outside the limits | Check the cheat checks on the leaderboard's settings page. |
| "Could not join the match." | The join code was wrong, or the host left. Host or join again. |

Running the package's own checks and building it are covered in `CONTRIBUTING.md`.

## Licences

Code: MIT, see `LICENSE`. The Montserrat font the screens use: SIL Open Font License, see `datafiles/OFL-Montserrat.txt`.
