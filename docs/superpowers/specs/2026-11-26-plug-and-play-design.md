# gm48.net for GameMaker: Plug-and-Play Screens

Date: 2026-11-26
Design canvas: https://claude.ai/artifact/HffRputZEJoXkNzFY63Mco (private to Peter until shared)

## Why

Most people who add gm48 to a game do it with 48 hours on the clock and limited GameMaker experience. Today the package gives them working sign-in, leaderboards and achievements, but every screen is theirs to draw: the example rooms show how, and a beginner has to read and copy them. The goal is that a developer creates achievements and leaderboards on gm48.net, writes a handful of lines, and gets screens that look and feel finished. Advanced developers can still turn the screens off, or copy the drawing code and change it.

## Goals

- A player can sign in, see an achievement pop up, and browse a leaderboard without the developer drawing anything.
- The developer's code for the common case fits on one screen: config, one menu item, `award()`, `submit()`, `show()`.
- Everything the package draws follows gm48's look (DESIGN.md tokens, Montserrat, the real logo) and feels responsive: eased, brief, never in the way.
- Earning something while signed out is never lost in that session: the player is told once, clearly, how to keep it.
- Keyboard and gamepad work everywhere the package draws; the mouse works on buttons.
- Docs a beginner can follow top to bottom, with screenshots of the real screens, and inline docs on every public function.

## Non-goals

- Multiplayer screens (lobby, join code entry). Multiplayer stays code-only for now.
- Restyling to match each game. The screens are gm48's; a developer who wants their own look turns them off and copies the code.
- Pausing the game. The package cannot pause someone else's game; it tells the developer when its screens want input.
- Saving signed-out progress across launches.

## Anti-goals

- Screens that cover the play area during gameplay, or steal input the game needs, without the developer asking for it.
- Anything that suggests a player must sign in to play.
- A wall of options before the first thing works.
- Juice that outlasts its moment or fires on routine actions.

## What the player sees

Mockups are on the design canvas, drawn over a sample game.

1. **Main menu (developer's own).** The developer adds one plain item to their own menu, in their own style. Its label comes from the package: "Sign in to gm48" when signed out, "Sign out Peter" when signed in. The package does not style it.
2. **Sign-in code.** Choosing the item opens the package's sign-in panel, centred over a dimmed game: the gm48 logo, the heading "Keep your scores and achievements", one line ("Sign in with your gm48.net account. Your game stays open while you do."), two steps in green number circles (open `gm48.net/device`, enter this code), the code in large monospace, a waiting line with three pulsing dots, and Esc/B Back on the right. When approved, the panel shows a check mark and "Signed in as Peter", then closes by itself after about 1.5 s.
3. **Achievement toast.** Top-right corner, inside the safe area, 420 px wide at 1280×720: the achievement's small icon from gm48.net, "Achievement unlocked" label in secondary green with the small gm48 logo, the name, the description, and a thin timer bar. Shown for 4 s. At most two visible; more wait in a queue with a 0.5 s gap.
4. **Earned while signed out.** The same toast with one extra strip: "Sign in to gm48 to keep it" and a green "F1 Sign in" button. Shown for 8 s. F1 (or the gamepad's View/Select button) opens the sign-in panel. Only the first signed-out award or score in a session gets the strip; later ones show a plain toast with "Sign in to keep it" as the description line, so the player is not nagged.
5. **Leaderboard.** A panel centred over the dimmed game: logo, then "High scores", then one summary line ("Your best is 12,400, 4th on this board."). Under it, a bordered table with striped rows, a row highlight on hover, and trophies in gold, silver and bronze for places 1 to 3, next to the number (the number stays, so the colour is never the only cue). Your row has a green outline and a "You" pill. When you are outside the page shown, your row is pinned under a "···" gap with your real place. Footer: "< Page 1 of 6 >" on the left, Enter Play again and Esc Menu on the right. It opens on the page you are on. Signed out, the summary line becomes "You scored 12,400. Sign in to gm48 to put it on this board." with an F1 Sign in button, and there is no pinned row.

Copy follows the gm48 voice rules: "you", no em dashes, no "free", the button says what the player gets.

## What the developer writes

```gml
// gm48_config: as today, plus the screens
ui: { enabled: true, sign_in_key: vk_f1, toast_corner: "top_right" },

// Your main menu item
label = global.gm48.ui.account_label();        // "Sign in to gm48" or "Sign out Peter"
if (selected) global.gm48.ui.account_pressed(); // opens the sign-in panel, or signs out

// Gameplay
global.gm48.achievements.award("aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee");
global.gm48.leaderboards.submit(3, score);

// Game over
global.gm48.ui.show_leaderboard(3);            // opens the board on the player's page

// Your input code
if (global.gm48.ui.wants_input()) exit;        // the package's panel is open
```

`ui.on_close` (a callback) tells the developer when a panel closes and which prompt was chosen ("play_again" or "menu"), so the leaderboard's prompts can drive the game. The two prompt labels are config, because not every game has "Play again".

The gm48.net dashboard shows a "Copy code" button beside each achievement and leaderboard that copies the exact `award(...)` or `submit(...)` line with a comment naming it, so nobody types a UUID.

## How it is built

### Approaches

1. **Built into `obj_gm48` (chosen).** A new `GM48UI` module, drawn in `obj_gm48`'s Draw GUI and stepped in its Step. On by default, off with `ui.enabled: false`. One object to place, which is already the setup step, so a beginner gets the screens for nothing.
2. **A separate `obj_gm48_ui` the developer drops in.** Clearer separation, but one more setup step and a new way to get it wrong (forgetting it, or placing it twice).
3. **Drawing helpers only** (`gm48_draw_toast(x, y)` and so on, called by the developer). Most flexible, but it is today's situation with nicer functions, and a beginner still writes the screen code.

Chosen: 1, confirmed by Peter, because it removes work from the people this is for, while `ui.enabled: false` plus copyable drawing scripts covers approach 3's audience. The package is unreleased, so turning the screens on by default affects no existing game.

### Pieces

- `scripts/gm48_ui`: the `GM48UI` constructor: panel state, toast queue, input handling, timing.
- `scripts/gm48_ui_draw`: plain drawing functions, one per screen (`gm48_ui_draw_sign_in`, `gm48_ui_draw_toast`, `gm48_ui_draw_leaderboard`), each documented as "copy me" for developers who build their own.
- `scripts/gm48_ui_theme`: the colour tokens from DESIGN.md as constants, and the font assets.
- Fonts: Montserrat SemiBold (already in `datafiles`) and ExtraBold (to add from the official OFL release) as font assets. Body text also uses Montserrat, because GameMaker cannot use the system font stack.
- Logo: `gm48-logo-navbar.png` and `gm48-icon-256x256.png` from gm48.net's `public/img`, as sprites.
- Achievement icons: loaded from the `icons.small` URL in the achievements list with `sprite_add`, cached for the session, with a plain raised square as a stand-in until it arrives or if it fails (browser builds may refuse cross-origin images).
- Scaling: everything is laid out for a 1280×720 GUI and scaled to the actual GUI size, keeping a 40 px safe margin.

### Signed-out awards and scores

`award()` and `submit()` while signed out are kept in memory, in order, and sent after sign-in completes in the same session. The toast and leaderboard say "Sign in to keep it" only because of this. A best-score rule applies: only the player's best pending score per leaderboard is kept. An achievement the account already has is dropped quietly when gm48.net answers 409; a player who replays signed out sees the toast again, which is acceptable because they did earn it again in that run. (My call.) If a different player signs in (`session_generation` changes), the pending list is sent as theirs, since it was earned in their session; if the developer resets progress on a generation change, they can call `ui.clear_pending()`.

### Input

- Keyboard: arrows or WASD move, Enter confirms, Esc goes back, F1 opens sign-in from a strip, Left and Right change leaderboard pages.
- Gamepad: d-pad or left stick, A confirms, B goes back, View/Select opens sign-in, LB/RB page.
- Mouse: every drawn button can be clicked, rows highlight on hover.
- Prompts show the device used last (key caps or gamepad glyphs), never both.
- While a panel is open, `wants_input()` is true. Toasts never take input except their one F1 key, and only while visible.

### Feel

Feedback is brief, eased, returns to rest, and is scaled by importance. The package never shakes the camera or freezes the game: those belong to the game.

| Moment | Tier | Feedback |
| --- | --- | --- |
| Toast appears | medium | Slides down 16 px and fades in over 200 ms, ease-out. Icon pops from 0.6 to 1.12 to 1.0 over 350 ms (back ease, 100 ms delay). Optional sound hook. |
| Toast leaves | small | Fades out over 300 ms; the next one waits 500 ms. Timer bar shrinks linearly while shown. |
| Panel opens or closes | small | Dim fades to 70% and the panel scales from 0.96 to 1.0 over 180 ms, ease-out. |
| Sign-in approved | medium | Check mark draws in and pops (same back ease), "Signed in as Peter", panel closes after 1.5 s. |
| Waiting for approval | ambient | Three dots pulse in turn, 1.2 s loop. |
| Leaderboard opens on your row | small | Your row's highlight fades in 150 ms after the rows. |
| New personal best | medium | Your score counts up over 600 ms, ease-out, then the row pulses once. |
| Page change | small | Rows slide 12 px in the direction of travel and fade, 150 ms. |

- `ui.sound` is an optional struct of sounds (`toast`, `confirm`, `back`) the developer can fill in; the package ships none.
- `ui.reduced_motion: true` (and a `gm48_ui_reduced_motion` default the developer can tie to their own setting) replaces slides, pops and count-ups with plain 200 ms fades.
- Animations never delay input: a button works from the first frame it is drawn.

## Changes on gm48.net

- **Public reads (Peter's choice):** two read-only routes that need no sign-in, so a signed-out game can show achievement names and icons, check a UUID before holding an award, know a leaderboard's sort direction and show its table. Both return only what the game's public page on gm48.net already shows, respect the game's `is_viewable`, carry no personal data beyond player display names, and are rate limited per IP. Anything that writes or reads "me" stays on the signed-in routes.
  - **Catalog, once at boot:** `GET /api/v4/games/{game}` returns the game's name, every achievement (UUID, name, description, icon URLs) and every leaderboard's definition (ID, name, sort direction, value type). It changes only when the developer edits the dashboard, so it gets a long-lived response cache (Spatie Response Cache, already in the app), cleared when an achievement or leaderboard of that game is saved or deleted, plus `Cache-Control` and an `ETag` so browsers and proxies can keep it too. The package requests it in `obj_gm48`'s first Step and keeps it for the session.
  - **Scores, per page:** `GET /api/v4/leaderboards/{id}?page=` (paging below) also works without sign-in. Scores change on every run, so this gets a short cache, about 30 seconds, cleared when a score is stored on that board. A new personal best shows at once. Scores are deliberately not in the catalog, so the catalog's long cache never serves old scores.
- **Leaderboard paging:** `GET /api/v4/leaderboards/{id}` takes `page` and returns 8 scores per page plus `meta: { page, pages, total }`. With `page=me`, it returns the page holding the signed-in player's best, and the player's rank in `meta.rank`. Old games that read `data.scores` without a page keep getting the full list. That is behaviour live games rely on, so it stays.
- **Ranking is per player:** a place on the board is one player's best score (the existing `ScoreCollection::bestPerPlayer()`), so nobody appears twice and `meta.rank` is the player's place among players. The unpaged list old games read stays exactly as it is today. (My call.)
- **Player names in scores:** already there: `Score` appends a `player` attribute.
- **`/device` short address:** `gm48.net/device` redirects to `/oauth/device`, keeping the code if one is in the query.
- **Copy code buttons** on the dashboard's achievement and leaderboard pages.

## Docs

- README rewritten as a plug-and-play quick start: import, place `obj_gm48`, fill the config, add the menu item, `award` and `submit`, `show_leaderboard`. Each step is followed by a screenshot of the real screen it produces.
- Screenshots are captured from the running example with `tools/shots.sh`, not from the design canvas, and committed under `docs/screenshots`.
- A "Make it your own" section: turn the screens off, copy `gm48_ui_draw`, and what each function draws.
- Every public function gets a JSDoc block with `@param`, `@return` and a one-line example; comments explain why, not what.
- The example project's rooms use the built-in screens, so a beginner's first look is the finished experience.

## Testing

- Headless GML tests for `GM48UI`: toast queue limits and timing, pending awards and scores sent after sign-in, best-score rule, the signed-out strip shown once per session, `wants_input`, paging requests and `page=me`, reduced motion.
- `tools/shots.sh` captures every screen in both states, which doubles as the README screenshots and a visual check.
- The live check gains: award while signed out, sign in, and confirm the award lands; open the leaderboard on the player's page.
- gm48.net feature tests for paging, `page=me`, the unpaged response, and the `/device` redirect.

## Left to the builder

- Exact pixel sizes in GML, as long as they match the canvas at 1280×720.
- Gamepad glyph drawing (simple shapes are fine).
- How the toast queue and panels are stored inside `GM48UI`.

## Open for Peter

- Confirm `gm48.net/device` as the address shown to players.
