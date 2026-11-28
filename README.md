# gm48.net for GameMaker

Give your GameMaker game gm48.net achievements and leaderboards with one line each, and online multiplayer when you want it. You make the achievements and leaderboards on gm48.net, and the package draws the achievement pop-ups, the leaderboard and the sign-in screen for you, in GM48's style. Players sign in by approving a short code on gm48.net, so your build carries no passwords or secrets, and it works the same in desktop and browser builds.

![A leaderboard drawn by the package: the top eight players, with the player's own row highlighted](docs/screenshots/06-leaderboard.png)

## Download

- `gm48.yymps`: the package to import into your game.
- `gm48-for-gamemaker-example.yyz`: the example project, with a room for each feature.

Both are on the [releases page](https://github.com/tehwave/gm48-for-gamemaker/releases). You need GameMaker LTS 2026.

## Your First Achievement

Your game's page on gm48.net is made when you submit your game to the game jam. You can submit early, while the game jam runs, and keep uploading new builds until submissions close. Add an achievement there first: open **Dashboard**, your game, then **gm48.net API**, and add one on the **Achievements** tab.

1. **Import the package.** In GameMaker, choose **Tools > Import Local Package**, pick `gm48.yymps` and import everything. A `gm48` folder of scripts and objects appears in your Asset Browser.

2. **Paste your game's setup code.** In your game's dashboard on gm48.net, open **gm48.net API**. The setup code is on the **Get started** tab: press its **Copy GML** button. In GameMaker's Asset Browser, right-click, choose **Create > Script**, name it `gm48_game`, select everything in it, delete it, and paste. Keep the `function gm48_game()` line as pasted. The setup code holds your game's Game ID and Client ID, the two values that tell gm48.net which game this is, so you never type them. You do this once.

   ![The Get started tab under gm48.net API on gm48.net: the setup code with its Copy GML button, then a choice of achievements, leaderboards or multiplayer](docs/screenshots/gm48net-setup-block.png)

3. **Paste the achievement's line.** On the **Achievements** tab of the same page, press **Copy GML** on the achievement's row and paste the line into the event where your game decides the player earned it, for example inside an `if` in your player object's Step event, or in a Collision event:

   ```gml
   gm48_award("First Flight");
   ```

   Run your game and earn it. It is safe to call every Step while the condition is true: it sends once.

That's all the setup. The package adds its own screens to your game by itself: you place no object and change no room.

![An achievement pop-up in the top-right corner, with a strip under it: Sign in to GM48 to keep it, and an F1 Sign in button](docs/screenshots/05-toast-sign-in.png)

Not signed in? The pop-up offers sign-in. The achievement waits while the game runs and lands on their gm48.net profile when they sign in.

Added another achievement on gm48.net? Copy its line. `gm48_game` stays as it is.

## Leaderboards

Add a leaderboard on the **Leaderboards** tab of your game's dashboard, under **gm48.net API**. Its row has its own **Copy GML** button, which copies both of these lines with the leaderboard's name. In the event where a run ends (for example when your player's health reaches 0), send the score and show the board:

```gml
gm48_submit_score("High Score", score);
gm48_show_leaderboard("High Score");
```

`score` is your own score variable: use whatever your game keeps its points in.

Both are safe to call every Step: the same score on the same board is sent once while the calls keep coming, and a board that is already open stays as it is. Once the player closes the board, the same call opens it again only after a Step without it.

The board ranks one best score per player, the way you set it up on gm48.net: higher or lower is better, numbers or times.

The board opens on the player's page, eight players at a time, with their row highlighted. When they are further down, their own row stays pinned at the bottom with their real place. Left and right change pages.

![A leaderboard where the player is 23rd: the top seven, a gap, and the player's row at the bottom](docs/screenshots/07-leaderboard-your-place.png)

Signed out, the board still shows, and the player's best score waits until they sign in.

![A signed-out leaderboard with a bar: You scored 12400. Sign in to GM48 to put it on this board.](docs/screenshots/08-leaderboard-signed-out.png)

The board's two prompts are **Play again** and **Menu**. This part is optional: without it, the board closes and your game carries on. To act on them, listen for the board closing, once, for example in your game-over object's Create event (`rm_menu` stands for your own menu room):

```gml
closed = gm48_on(GM48_EVENT_CLOSED, function(_event) {
    if (_event.panel != "leaderboard") return;
    if (_event.choice == "play_again") room_restart();
    if (_event.choice == "menu") room_goto(rm_menu);
});
```

In that object's Clean Up event (**Add Event > Clean Up**), stop listening with `gm48_off(closed);`.

Scores can be numbers or times like `"01:23"`. A struct (GML's `{ name: value }`) as a third argument is saved with the score: `gm48_submit_score("High Score", score, { level: 3 })`.

### Turning a Module On Later

A module is a feature you switch on in `gm48_game`: achievements, leaderboards or multiplayer. The setup code turns achievements and leaderboards on, and leaves multiplayer off. To change that, edit `modules` in `gm48_game`:

```gml
modules: {
    achievements: true,
    leaderboards: true,
    multiplayer: false, // true to play online
},
```

Players who signed in before are asked once to sign in again, and nothing they earn is lost.

## A Sign-in Item in Your Menu

This is optional. The pop-up and the board already offer sign-in when something needs it. An item in your own menu lets players sign in before they play, and sign out on a shared computer. The package gives you its text and does the rest:

```gml
// Draw GUI: "Sign in to GM48", or "Sign out Ada" once signed in
draw_text(x, y, gm48_account_label());

// When the player chooses the item
gm48_account_pressed();
```

Choosing it opens the sign-in screen. The player presses Enter (or clicks **Open in browser**) to open gm48.net with the code already filled in, or opens the address on another device and types the code. The screen closes by itself once they approve it.

![The sign-in screen over a game's menu, showing the address and a code to enter](docs/screenshots/02-sign-in-waiting.png)

While one of the package's screens is open, it uses the keyboard, mouse and gamepad. In objects that read keys or buttons while one of the package's screens can be open (for example your menu), put this at the top of the Step event, so a key isn't used twice:

```gml
if (gm48_wants_input()) exit;
```

## When Something Goes Wrong

When something in your setup or a call needs fixing, the package writes one line to GameMaker's Output window, starting with `[gm48]`, saying what to do. Each cause is said once, so a call in a Step event writes a single line. Nothing crashes: your game keeps running, and a call that can't do its job returns `false`.

In runs started from GameMaker, the same sentence also shows in a small panel in the corner, labelled "For you, not your players". Built games never show it.

![A small panel in the bottom-left corner, labelled For you, not your players: gm48_game has no Game ID or Client ID. Copy the setup code again from your game's dashboard on gm48.net, under gm48.net API.](docs/screenshots/19-notice.png)

| The line says | What to do |
| --- | --- |
| Create a script named gm48_game and paste into it the setup code from your game's dashboard on gm48.net, under gm48.net API. | Do step 2 of Your First Achievement. The script's name must be exactly `gm48_game`. |
| gm48_game has no Game ID or Client ID. Copy the setup code again from your game's dashboard on gm48.net, under gm48.net API. | Press **Copy GML** on the **Get started** tab and replace everything in `gm48_game`. |
| base_url in gm48_game must start with https://. | Copy the setup code again. |
| Game ID 1234 isn't on gm48.net. Copy the setup code again from your game's dashboard on gm48.net, under gm48.net API. | The code came from another game, or was edited. Copy it again from this game's dashboard. |
| Could not reach https://gm48.net. Your game keeps working, and gm48 tries again when the player signs in. | Check the internet connection. Achievements and scores wait meanwhile. |
| gm48.net could not load this game (500). It tries again when the player signs in. | gm48.net had a problem. Try again in a moment. |
| gm48_award: there's no achievement called "First Fligt". This game's achievements are: First Flight, Night Owl. | Use one of the names it lists, or copy the line again with **Copy GML**. Case and extra spaces don't matter. |
| gm48_submit_score: there's no leaderboard called "Hi Score". This game's leaderboards are: High Score. | The same for leaderboards. `gm48_show_leaderboard` says it the same way. |
| gm48_award needs achievements: set modules.achievements to true in gm48_game. | Turn the module on in `gm48_game`. A similar line comes for leaderboards and multiplayer. |
| gm48_show_leaderboard draws the package's screens, which are off (ui.enabled in gm48_config). | Set `ui.enabled` back to `true` in `gm48_config`, or draw the board yourself (Going Further). |
| gm48_on: there's no event called "earnd". Use one of the GM48_EVENT_ macros. | Pass a macro such as `GM48_EVENT_EARNED`, not text. |

A few things players see are not mistakes:

- "This game now has multiplayer. Sign in again to play online." on the sign-in screen: you turned a module on (usually multiplayer), and players who signed in before sign in once more.
- "The score is outside this leaderboard's limits." on the board: the leaderboard's cheat checks on gm48.net refused it.

## Going Further

Everything below is optional. The basics above are all a game jam entry needs.

### Events

`gm48_on(type, function)` calls your function when something happens, with a struct of fields. It returns a handle, and `gm48_off(handle)` stops it. Several listeners can listen to the same event. Remove a listener made by an object in that object's Clean Up event.

```gml
earned = gm48_on(GM48_EVENT_EARNED, function(_event) {
    show_debug_message("Earned " + _event.name);
});
```

| Event | Fields |
| --- | --- |
| `GM48_EVENT_EARNED` | `uuid`, `name`, `held`: an achievement was earned. `held` is `true` while it waits for the player to sign in; it is said again with `held: false` when it lands. |
| `GM48_EVENT_SCORED` | `id`, `name`, `value`, `held`: a score was stored, or kept while signed out. |
| `GM48_EVENT_FAILED` | `feature`, `id`, `reason`: something didn't work, and `reason` says what in one sentence. `feature` is `"achievements"` when gm48.net refused an award (`id` is its UUID), `"leaderboards"` when a score or a page failed (`id` is the board's ID), `"multiplayer"` when a multiplayer call failed (`id` says which), or `"setup"` for a mistake in your setup or your calls (the same sentence as the `[gm48]` line in Output). A `"setup"` reason is written for you, not your players. The others are written for players, so you can show them as they are. When gm48.net refuses an award or a multiplayer call because of the setup, you get both: a `"setup"` event saying what to fix in `gm48_game`, and the feature's event with a sentence for the player. |
| `GM48_EVENT_SIGNED_IN` | `user`: the player signed in. |
| `GM48_EVENT_SIGNED_OUT` | none |
| `GM48_EVENT_CATALOG` | `loaded`, `failed`: the game's achievements and leaderboards arrived from gm48.net, or could not. |
| `GM48_EVENT_OPENED` | `panel`: `"sign_in"` or `"leaderboard"` opened. |
| `GM48_EVENT_CLOSED` | `panel`, `choice`: `choice` is `"back"`, `"signed_in"`, `"play_again"` or `"menu"`. |

The multiplayer events are under Multiplayer.

### The Player

- `gm48_player()` is `{ id, name, avatar }` for the signed-in player, or `undefined`. Use it to greet them by name.
- `gm48_signed_in()` is `true` while a player is signed in.
- `gm48_sign_in()` opens the sign-in screen, and `gm48_sign_out()` signs them out.

Desktop builds remember the player between launches. Browser builds ask again each visit, because every hosted game shares one web address and the package keeps sign-ins out of shared browser storage. Achievements and scores kept for a signed-out player last while the game runs; closing the game before signing in lets them go.

### The Screens' Options

The script `gm48_config` holds the screens' options. Importing a newer package replaces it, so set yours again after an update.

- `ui.scale`: `1.25` makes the screens a quarter bigger, for players who want larger text. The screens size themselves from the window whatever GUI size your game uses, a 320x180 pixel-art GUI included.
- `ui.reduced_motion`: `true` replaces slides and pops with plain fades. Tie it to your game's own accessibility setting.
- `ui.leaderboard_heading` renames the board ("Leaderboards" by default), and `ui.prompts` renames its two prompts.
- `ui.sound`: your own sound assets for a pop-up appearing, a prompt chosen and a screen closing.
- `ui.toast_corner`: the corner the pop-ups appear in, `"top_right"` (the default), `"top_left"`, `"bottom_right"` or `"bottom_left"`.
- `ui.sign_in_key`: the key on the pop-up's sign-in strip, F1 by default, or F2 in browser builds, where F1 opens the browser's help.
- `ui.gui_maximised`: `true` if your game calls `display_set_gui_maximise()`, `false` if not. Left as `undefined`, the package guesses.

### Drawing Your Own Screens

Set `ui.draw` to `false` in `gm48_config`. The pop-ups, the board and the sign-in screen keep working, keys and clicks included, and only the drawing is left to you. Copy `gm48_ui_draw` and `gm48_ui_theme` into your game under new names, change what you like, and call your copy with `global.gm48.ui` from a Draw GUI End event. Each drawing function says what it draws.

What to draw is all in `global.gm48.ui`:

- `panel` is `"none"`, `"sign_in"` or `"leaderboard"`, and `board_id` is the board on screen.
- `toasts` are the pop-ups: `title`, `description`, `icon_url`, `strip` (the sign-in strip) and `state`. Load an achievement's icon with `gm48_ui_icon(global.gm48.ui, toast.icon_url)`, which returns a sprite, or `-1` until it loads or when it can't.
- `global.gm48.leaderboards.board(global.gm48.ui.board_id)` is the board: `rows`, `page`, `pages`, `rank`, `you`, `loading` and `note`.

For clicks, call `ui.clear_hits()` at the start of each draw and `ui.hit(action, x, y, w, h)` for each button, where `action` is `"sign_in"`, `"back"`, `"confirm"`, `"page_prev"` or `"page_next"`. A copy of `gm48_ui_draw` draws in the window's pixels, not your game's GUI units, and `ui.pointer()` gives the mouse in those same pixels, so give `hit()` the rectangle you drew.

Set `ui.enabled` to `false` instead to turn the screens off altogether.

### Pausing

The package never pauses your game. To pause while a screen is open, listen for `GM48_EVENT_OPENED` and `GM48_EVENT_CLOSED`. If you pause with `instance_deactivate_all()`, reactivate the package's object, `obj_gm48` (it creates itself on the first `gm48_` call), straight after it, so its screens can still be used and closed:

```gml
instance_deactivate_all(true);
instance_activate_object(obj_gm48);
```

### `global.gm48` for Experts

The `gm48_` functions call the client in `global.gm48`, which you can use directly. Members that start with an underscore are internal.

- `global.gm48.catalog`: the game's `achievements` and `leaderboards` from gm48.net, loaded at start without a sign-in, with `loaded` and `failed`.
- `global.gm48.achievements.items`: every achievement with `uuid`, `name`, `description` and `earned`.
- `global.gm48.achievements.retry()`: sends again the awards gm48.net couldn't take, for a Retry button. `global.gm48.last_error` says why they failed.
- `global.gm48.clear_held()`: forgets what a signed-out player earned, when your game resets their progress.
- An achievement's UUID or a leaderboard's number works wherever a name does.

## Multiplayer

Multiplayer is the hardest feature; most game jam entries don't need it. Turn it on with `multiplayer: true` in `gm48_game`. The example's multiplayer room is a small, complete match to copy from.

### Host or Join

One player hosts and shares a six-character code. The others join with it. Signed out, both open the sign-in screen and carry on by themselves once the player signs in. Both are safe to call every Step. After a join or host that failed, or a match that ended without the player leaving (a kick, say), the same call is sent again only after a Step without it.

```gml
gm48_host({ max_players: 4 });  // open a match and take the host seat
gm48_join("K7PQ2M");            // join with the code the host shares
```

Show the code once the match is open:

```gml
var _match = gm48_match();
if (_match != undefined && _match.code != "") draw_text(x, y, "Join code: " + _match.code);
```

`gm48_host` also takes `topology` (`GM48_TOPOLOGY_HOST`, the default, or `GM48_TOPOLOGY_MESH`), `public: true` to list the match, and `metadata`, a struct. `gm48_find_matches()` asks for the public matches; it needs a signed-in player, and they arrive as `GM48_EVENT_MATCHES`. Pass one to `gm48_join` to join it.

### Send and Receive

Send a struct, array, string or number of up to 2047 bytes once written as JSON. It arrives at the others as `GM48_EVENT_MESSAGE`, with the data as you sent it:

```gml
gm48_send({ dx: 1, dy: 0 });

gm48_on(GM48_EVENT_MESSAGE, function(_event) {
    // _event.from is the sender's slot, _event.player is the sender, _event.data is what they sent
    var _dx = _event.data.dx;
});
```

The host is always slot 0. In a host match, a player's send goes to the host and the host's goes to everyone. In a mesh match, everyone's goes to everyone. `gm48_send(data, slot)` sends to one player, except that in a host match players send to the host only. Until you are in the match's room, `gm48_send` returns `false` and sends nothing.

### Start, Leave and Results

- `gm48_start_match()`: the host moves the match from the lobby to playing, and everyone hears `GM48_EVENT_MATCH_STARTED`. Players can already send in the lobby.
- `gm48_leave()`: leaves the match. When the host leaves, the match ends for everyone.
- `gm48_kick(slot)`: the host removes a player.
- `gm48_match_results(placements)`: the host stores how the match ended on gm48.net, as `[{ user_id, placement, stats }]`.

### Multiplayer Events

| Event | Fields |
| --- | --- |
| `GM48_EVENT_MATCH_JOINED` | `match`: you're in, as host or player. |
| `GM48_EVENT_PLAYER_JOINED` | `player` |
| `GM48_EVENT_PLAYER_LEFT` | `player`, `reason`: `GM48_REASON_LEFT`, `GM48_REASON_TIMED_OUT`, `GM48_REASON_KICKED` or `GM48_REASON_REPLACED`. |
| `GM48_EVENT_MATCH_STARTED` | `match` |
| `GM48_EVENT_MATCH_ENDED` | `reason`, `message`: `reason` is `GM48_REASON_LEFT`, `GM48_REASON_CLOSED`, `GM48_REASON_KICKED` or `GM48_REASON_LOST`, and `message` is a sentence to show the player. |
| `GM48_EVENT_MESSAGE` | `from`, `player`, `data` |
| `GM48_EVENT_MATCHES` | `matches`: each `{ id, host_name, player_count, max_players, metadata }`. |

`gm48_match()` is the match you're in, or `undefined`:

- `id`, `code`, `topology`, `max_players` and `public`.
- `state`: `GM48_MATCH_JOINING`, `GM48_MATCH_LOBBY` or `GM48_MATCH_PLAYING`.
- `host`: `true` when you host. `slot`: your slot.
- `players`: each `{ slot, user_id, name, avatar, host, you }`.

A mistake in a multiplayer call is a `[gm48]` line too, such as "gm48_host: you're already in a match. Call gm48_leave first." or "gm48_start_match is for the host only."

### For Experts

`gm48_send_bytes(buffer, size, slot)` sends a buffer's first `size` bytes instead of data: more than 0, no more than the buffer holds, and up to 2047. They arrive as `GM48_EVENT_BYTES` with `from`, `player`, `buffer` and `size`. The buffer lives only for that call, so copy what you need.

## Security

Your build holds only your Game ID and Client ID, and neither is a secret. A player's sign-in can only act as that player, in your game, with the permissions they approved.

Before anyone signs in, the package loads your game's achievements and leaderboards from gm48.net. That only reads what your game's page on gm48.net already shows.

A player can still send a score through their own sign-in, as with any client-side game. On your leaderboard's settings page, the optional cheat checks refuse scores outside a range you set and limit how often a player can submit, and the scores page can disqualify a player.

Running the package's own checks and building it are covered in `CONTRIBUTING.md`.

## Licences

Code: MIT, see `LICENSE`. The Montserrat font the screens use: SIL Open Font License, see `datafiles/OFL-Montserrat.txt`.
