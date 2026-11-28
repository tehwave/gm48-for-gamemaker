# Developer Experience (package) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A first-time developer gets from import to their first achievement toast in three steps, and every mistake they can make tells them what to do.

**Architecture:**
- The team's values move into a script they paste from gm48.net (`gm48_game`), which the package never ships.
- Plain `gm48_` functions wrap `global.gm48`. They create `obj_gm48` on first use and turn every misuse into one `[gm48]` sentence.
- The core gains an event hub, a problem log and a wait for the catalog. The screens gain an on-screen notice for IDE runs and a draw-only switch.

- Multiplayer gets its final shape too: `gm48_` functions, events instead of `poll()`, struct messages behind a one-byte tag the package owns, and a match state a lobby screen can later draw from without any change.

**Tech Stack:** GameMaker LTS 2026, GML. The tests are headless GML suites run by `tools/test.sh`. Packaging is `tools/package.py`.

**Spec:** `docs/superpowers/specs/2026-11-27-developer-experience-design.md`. Read `docs/GOALS.md` too.

## Global Constraints

- **No backward compatibility.** Nothing is released: `on_event`, `on_close`, `example_config` and the game fields in `gm48_config` are removed, not deprecated. Update every caller in the same task.
- **Log format.** Every log line is `show_debug_message("[gm48] " + sentence)`. Sentences are plain English with no jargon, and each says what to do.
- **Notice panel.** It shows only when `GM_build_type == "run"`. Players of a built game never see it.
- **Names, not IDs.** `gm48_award`, `gm48_submit_score` and `gm48_show_leaderboard` take the item's name as it is on gm48.net. An achievement's UUID and a leaderboard's numeric ID work too. Names match through `gm48_name_key` (Task 4).
- **Macros for every value a developer passes or compares.** Use these exact names and values, from the spec:
  - `GM48_EVENT_*`;
  - `GM48_MATCH_JOINING`, `GM48_MATCH_LOBBY`, `GM48_MATCH_PLAYING`;
  - `GM48_REASON_LEFT`, `_TIMED_OUT`, `_KICKED`, `_REPLACED`, `_CLOSED`, `_LOST`;
  - `GM48_TOPOLOGY_HOST`, `GM48_TOPOLOGY_MESH`.
  Tests and examples use the macros, never the raw strings.
- **`gm48_game`.** Package code never calls it directly. It looks it up with `asset_get_index("gm48_game")`, so a project without the script still compiles.
- **Resources.** Add new scripts with `tools/gmres.py script <name> --folder gm48` (tests: `--folder Tests`). New test suites are added to `objects/obj_test_runner/Create_0.gml`.
- **Tests.** Run `tools/test.sh` and expect `GM48TESTS PASS <n>`, with n above the previous count. Never commit with a failing run.
- **Local values.** Never commit filled-in IDs. The working tree's `gm48_config` and `example_config` hold local test values now. Move them into the local `gm48_game` and keep it out of commits.
- **Commits.** Every message ends with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. **An award in the first room's Create, signed out, before anything has loaded.** The toast must appear once the catalog arrives, exactly once. Task 4 test `held award made before the catalog shows its toast once`.
2. **The catalog fails offline, then loads later through `retry()` or sign-in.** Early awards and scores must replay then, not be lost. Task 4 test `early calls survive a failed catalog`.
3. **A project with no `gm48_game` script.** It must compile, run, and say once what to do. Task 1 verification (compile without the script), Task 3 test `missing gm48_game is one problem`.
4. **`game_restart()` or a destroyed `obj_gm48`.** The next `gm48_` call makes exactly one new client. Task 5 test `a destroyed obj_gm48 comes back on the next call`.
5. **The same mistake every Step**, such as a wrong UUID in Step. It must log once and show one notice. Task 3 test `a problem repeated every Step logs once`.

---

### Task 1: `gm48_game` holds the team's values

**Files:**
- Create: `scripts/gm48_game/gm48_game.gml` (the repo's committed placeholder; not packaged)
- Create: `scripts/gm48_settings/gm48_settings.gml` (packaged)
- Modify: `scripts/gm48_config/gm48_config.gml` (only the `ui` struct remains, with comments)
- Modify: `objects/obj_gm48/Create_0.gml:10`, `objects/obj_example_shots/Create_0.gml:8`, `objects/obj_live_test/Create_0.gml:19`, `scripts/gm48_test_core/gm48_test_core.gml:18`, `scripts/gm48_test_ui/gm48_test_ui.gml:50`: `gm48_config()` → `gm48_settings()`
- Remove: `scripts/example_config` (`tools/gmres.py remove example_config`). The example rooms need no IDs of their own. `obj_example_achievements` and `obj_example_leaderboard` use the first achievement and the first leaderboard in `global.gm48.catalog`, by name, once it has loaded. Until then each room shows "Add an achievement on your game's GameMaker page on gm48.net." (or "a leaderboard").
- Modify: `tools/package.py`
- Test: `scripts/gm48_test_settings/gm48_test_settings.gml` (new suite)

**Interfaces:**
- Produces: `gm48_settings() -> Struct`, holding `{ base_url, game_id, client_id, modules: { achievements, leaderboards, multiplayer }, ui, has_game_script }`.
- Produces: `gm48_settings_merge(_game, _config) -> Struct`, the pure merge the tests call. `_game` is a struct or `undefined`.

- [ ] **Step 1: Write the failing test**

```gml
function gm48_test_settings() {
    var _merged = gm48_settings_merge({ base_url: "https://gm48.test", game_id: 7, client_id: "c", modules: { achievements: true, leaderboards: false, multiplayer: false } }, gm48_config());
    gm48_check(_merged.game_id == 7 && _merged.client_id == "c" && _merged.modules.achievements && !_merged.modules.leaderboards, "the game's values come from gm48_game");
    gm48_check(_merged.ui.leaderboard_heading == "Leaderboards" && _merged.has_game_script, "the screens' options come from gm48_config");
    var _none = gm48_settings_merge(undefined, gm48_config());
    gm48_check(!_none.has_game_script && _none.game_id == 0 && _none.client_id == "" && _none.base_url == "https://gm48.net", "no gm48_game gives empty IDs");
    gm48_check(!_none.modules.achievements && !_none.modules.leaderboards && !_none.modules.multiplayer, "no gm48_game turns every module off");
    var _partial = gm48_settings_merge({ game_id: 7, client_id: "c" }, gm48_config());
    gm48_check(_partial.base_url == "https://gm48.net" && !_partial.modules.multiplayer, "missing fields fall back to defaults");
    gm48_check(!variable_struct_exists(gm48_config(), "game_id"), "gm48_config holds no game values");
}
```

- [ ] **Step 2: Run `tools/test.sh` and expect a compile error** naming `gm48_settings_merge`.

- [ ] **Step 3: Implement `gm48_settings_merge` and `gm48_settings` in `scripts/gm48_settings/gm48_settings.gml`.**
  - `gm48_settings` finds the team's script with `var _script = asset_get_index("gm48_game");` and `script_exists(_script) ? script_execute(_script) : undefined`.
  - Missing fields default to `https://gm48.net`, `0`, `""` and modules `false`.
  - Copy the `ui` struct from `gm48_config()`.

- [ ] **Step 4: Write `scripts/gm48_game/gm48_game.gml`** in the setup-block format from the spec, with `game_id: 0`, `client_id: ""`, `base_url: "https://gm48.net"` and all three modules `true`.
  - Its header says: "The example's own copy. In your game, create a script named gm48_game and paste the setup block from your game's GameMaker page on gm48.net. You paste it once."
  - Put your local test values in the working tree only, under a `// LOCAL TEST: do not commit` comment: `https://gm48.test`, 2166 and the Lantern Drift client.

- [ ] **Step 5: Strip `gm48_config` to `{ ui: { … } }`.** Keep every ui field. The header comment says it holds only the screens' options, and the game's values live in `gm48_game`. Change every caller listed under Files.

- [ ] **Step 6: Update `tools/package.py`.**
  - Add `gm48_settings` and `gm48_api` (from Task 5) to `PACKAGE_RESOURCES`.
  - Add `'gm48_game'` to `NOT_IN_PACKAGE`.
  - `check_clean_config` parses `scripts/gm48_game/gm48_game.gml` and refuses unless `game_id: 0`, `client_id: ""` and `base_url: "https://gm48.net"` all hold.
  - `build_example` includes `gm48_game`.

- [ ] **Step 7: Run `tools/test.sh` and expect `GM48TESTS PASS`.** Then run `python3 tools/package.py "<ProjectTool>"`. Expect it to refuse while the local values are in the working tree, and to pass after `git stash`.

- [ ] **Step 8: Check that a project without `gm48_game` compiles.**
  - In a temp copy, run `tools/gmres.py remove gm48_game`.
  - Run `gm-cli compile --target mac`. Expect no `AssetCompiler` errors.

- [ ] **Step 9: Commit** with `git add -p`, and leave the local values out.
  Message: `feat: the team's values live in gm48_game, pasted from gm48.net`

### Task 2: One event hub

**Files:**
- Modify: `scripts/gm48_core/gm48_core.gml`:
  - lines 30-32: remove `on_event`, add `_listeners = []` and `_next_handle = 1`
  - `_emit` at line 497
  - `_received_profile` emits `signed_in`
  - `sign_out` emits `signed_out`
  - `_received_catalog` emits `catalog`
- Modify: `scripts/gm48_ui/gm48_ui.gml`:
  - remove `on_close` (line 22)
  - `_open` emits `opened`
  - `close` emits `closed`
- Modify: `scripts/gm48_test_held/gm48_test_held.gml:17`, `scripts/gm48_test_polish/gm48_test_polish.gml:30`, `scripts/gm48_test_ui/gm48_test_ui.gml:98,272`, `objects/obj_example_leaderboard/Create_0.gml:8`, `objects/obj_example_start/Create_0.gml:6`
- Test: `scripts/gm48_test_events/gm48_test_events.gml` (new suite)

**Interfaces:**
- Produces: `GM48.on(_type: String, _fn: Function) -> Real` (a handle, starting at 1).
- Produces: `GM48.off(_handle: Real) -> Bool`.
- Produces: `GM48._emit(_event: Struct)`. It passes the event to `ui._on_event` first, then to every listener whose type equals `_event.type`, in the order they were added.
- Produces: the `GM48_EVENT_*` macros at the top of `gm48_core.gml`, with the values from the spec's Events tables: the eight here and the eight multiplayer events used by Task 9.
- Event shapes (later tasks rely on these):
  - `earned { uuid, name, held }`
  - `scored { id, name, value, held }`
  - `failed { feature: "achievements"|"leaderboards"|"setup", id, reason }`
  - `signed_in { user }`
  - `signed_out {}`
  - `catalog { loaded, failed }`
  - `opened { panel }`
  - `closed { panel, choice }`
  - `from_hold` stays on `earned` and `scored`, for the screens only, and is not documented.

- [ ] **Step 1: Write the failing test**

```gml
function gm48_test_events() {
    var _client = gm48_test_ui_client();
    var _seen = [];
    var _a = _client.on(GM48_EVENT_EARNED, method({ seen: _seen }, function(_e) { array_push(seen, "a:" + _e.name); }));
    var _b = _client.on(GM48_EVENT_EARNED, method({ seen: _seen }, function(_e) { array_push(seen, "b:" + _e.name); }));
    _client.achievements.award("aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee");
    gm48_check(array_length(_seen) == 2 && _seen[0] == "a:First Flight", "two listeners both hear an award, in order, with its name");
    gm48_check(_a != _b && _client.off(_a) && !_client.off(_a), "off removes a listener once");
    var _kinds = [];
    var _all = [GM48_EVENT_SIGNED_IN, GM48_EVENT_SIGNED_OUT, GM48_EVENT_CATALOG, GM48_EVENT_OPENED, GM48_EVENT_CLOSED];
    for (var _i = 0; _i < array_length(_all); ++_i) _client.on(_all[_i], method({ kinds: _kinds }, function(_e) { array_push(kinds, _e.type); }));
    _client.ui.show_leaderboard(3);
    _client.ui.close("menu");
    gm48_test_sign_in(_client);
    _client.sign_out();
    _client.load_catalog();
    gm48_test_reply(_client, 200, gm48_test_catalog_reply());
    gm48_check(array_equals(_kinds, [GM48_EVENT_OPENED, GM48_EVENT_CLOSED, GM48_EVENT_SIGNED_IN, GM48_EVENT_SIGNED_OUT, GM48_EVENT_CATALOG]), "panels, sign-in, sign-out and the catalog are events");
}
```

In this test the signed-in profile reply happens inside `gm48_test_sign_in`. If modules queue further requests after sign-in, answer them before `sign_out`, as `gm48_test_held` does.

- [ ] **Step 2: Run `tools/test.sh` and expect FAIL** with `on` not set.
- [ ] **Step 3: Implement `on`, `off`, the new `_emit` and the five new emits.** Replace every `on_event` and `on_close` caller listed under Files with `on(...)`. Make the example's leaderboard room listen for `closed` and turn its listener off in its Clean Up event.
- [ ] **Step 4: Run `tools/test.sh` and expect PASS.**
- [ ] **Step 5: Commit** with `feat: gm48_on events replace on_event and on_close`.

### Task 3: Problems are said once, in plain words

**Files:**
- Modify: `scripts/gm48_core/gm48_core.gml`. Add a `problems = []` field, the `_log` seam and `_problem`. `start()` validates the settings and loads the catalog only when `game_id > 0`. `_received_catalog` says why the catalog failed.
- Modify: `scripts/gm48_achievements/gm48_achievements.gml:157` (the 403 reason) and `scripts/gm48_core/gm48_core.gml:126,130` (the sign-in sentences). Both name `gm48_game` instead of `gm48_config`.
- Test: `scripts/gm48_test_problems/gm48_test_problems.gml` (new suite)

**Interfaces:**
- Produces:
  - `GM48._problem(_key: String, _text: String) -> Bool`. It is true the first time a key is seen. It pushes `{ key, text, at }` to `problems`, calls `_log("[gm48] " + _text)`, calls `ui._notice(_text)` when `ui` exists, and emits `failed { feature: "setup", id: _key, reason: _text }`. A key seen before does nothing and returns false.
  - `GM48._log` is a seam, `show_debug_message` by default.
  - `GM48.problems: Array<Struct>`.
- Consumes: `_emit` from Task 2, `has_game_script` from Task 1.
- Also in this task:
  - **Unknown events.** `on(_type, _fn)` checks `_type` against the `GM48_EVENT_*` values. An unknown one calls `_problem("event:" + _type, "gm48_on: there's no event called \"" + _type + "\". Use one of the GM48_EVENT_ macros.")` and returns -1.
  - **Saved scopes.** `_save_tokens` writes `scopes = _scopes()` to the auth file, and `_load_tokens` reads it. In `start()`, a saved sign-in whose scopes lack a module that is now on is not restored. The tokens are deleted, the client stays signed out, and `message` becomes "This game now has <leaderboards|achievements|multiplayer>. Sign in again to keep your <scores|achievements|place>." The first such module in that order is named. What the player earns meanwhile is held as usual.
- Sentences and keys (exact copy):
  - `game_script`: "Create a script named gm48_game and paste the setup block from your game's GameMaker page on gm48.net into it."
  - `ids`: "gm48_game has no Game ID or Client ID. Copy the setup block from your game's GameMaker page on gm48.net again."
  - `base_url`: "base_url in gm48_game must start with https://."
  - `catalog_404`: "Game ID <n> isn't on gm48.net. Copy the setup block from your game's GameMaker page again."
  - `catalog_offline`: "Could not reach <base_url>. Your game keeps working, and gm48 tries again when the player signs in."
  - `catalog_other`: "gm48.net could not load this game (<status>). It tries again when the player signs in."

- [ ] **Step 1: Write the failing test**

```gml
function gm48_test_problems() {
    var _client = gm48_test_client({ leaderboards: true, achievements: true, multiplayer: false });
    global.gm48_test_log = [];
    _client._log = function(_line) { array_push(global.gm48_test_log, _line); };
    var _heard = [];
    _client.on(GM48_EVENT_FAILED, method({ heard: _heard }, function(_e) { array_push(heard, _e.id); }));
    _client.start();
    gm48_test_reply(_client, 404, "{}");
    gm48_check(array_length(global.gm48_test_log) == 1 && global.gm48_test_log[0] == "[gm48] Game ID 12 isn't on gm48.net. Copy the setup block from your game's GameMaker page again.", "a missing game says which Game ID and what to do");
    gm48_check(array_equals(_heard, ["catalog_404"]), "a problem is a failed event");
    gm48_check(_client.on("earnd", function(_e) {}) == -1 && string_pos("no event called \"earnd\"", global.gm48_test_log[array_length(global.gm48_test_log) - 1]) > 0, "an unknown event is said");
    global.gm48_test_log = [global.gm48_test_log[0]];
    _client.problems = [_client.problems[0]];
    repeat (60) _client._problem("award:x", "gm48_award: no achievement with that ID.");
    gm48_check(array_length(global.gm48_test_log) == 2 && array_length(_client.problems) == 2, "a problem repeated every Step logs once");

    var _empty = gm48_test_client();
    _empty.config.game_id = 0;
    _empty.config.has_game_script = false;
    global.gm48_test_log = [];
    _empty._log = function(_line) { array_push(global.gm48_test_log, _line); };
    var _sent = array_length(global.gm48_sent);
    _empty.start();
    gm48_check(array_length(global.gm48_test_log) == 1 && string_pos("Create a script named gm48_game", global.gm48_test_log[0]) > 0, "missing gm48_game is one problem");
    gm48_check(array_length(global.gm48_sent) == _sent, "no catalog request without a Game ID");

    // A saved sign-in from before leaderboards were turned on is not used.
    var _later = gm48_test_client({ leaderboards: true, achievements: true, multiplayer: false });
    _later._is_browser = function() { return false; };
    _later._load_tokens = function() { return { access_token: "a", refresh_token: "r", expires_at: 0, user_id: 7, name: "Ada", scopes: "me achievements" }; };
    _later._delete_tokens = function() { global.gm48_test_deleted = true; };
    global.gm48_test_deleted = false;
    _later.start();
    gm48_check(!_later.ready && _later.phase == "signed_out" && global.gm48_test_deleted, "a sign-in without a new module's permission is not restored");
    gm48_check(_later.message == "This game now has leaderboards. Sign in again to keep your scores.", "the player is told why");
}
```

The test replaces `_load_tokens` and `_delete_tokens`. Make both seams, as `_send_http` is, if they aren't already replaceable.

- [ ] **Step 2: Run `tools/test.sh` and expect FAIL.**
- [ ] **Step 3: Implement it.** Validation order in `start()`:
  - No game script: say `game_script` only.
  - Otherwise: say `ids` and `base_url`, each when it applies.
  - Load the catalog only when `game_id > 0`.
- [ ] **Step 4: Run `tools/test.sh` and expect PASS.**
- [ ] **Step 5: Commit** with `feat: setup problems are said once; a sign-in missing a new module asks again`.

### Task 4: Names, early calls that wait, and unknown names said

**Files:**
- Modify: `scripts/gm48_util/gm48_util.gml`. Add `gm48_name_key(_text) -> String`: lower case, trimmed, every run of whitespace becomes one space.
- Modify: `scripts/gm48_core/gm48_core.gml`. `find_achievement(_key)` and `find_leaderboard(_key)` accept a name, a UUID, or an ID (a number, or digits in a string), and return the catalog struct or undefined. Add `achievement_names() -> Array<String>` and `leaderboard_names() -> Array<String>`, in catalog order.
- Modify: `scripts/gm48_achievements/gm48_achievements.gml`:
  - `award` at lines 67-99
  - add `_early = []`
  - `_on_catalog` at line 102 replays `_early`
- Modify: `scripts/gm48_leaderboards/gm48_leaderboards.gml`:
  - `submit` at line 55
  - add `_early = []`
  - add `_on_catalog()`, which replays `_early`
- Modify: `scripts/gm48_core/gm48_core.gml:488`. Call `leaderboards._on_catalog()` too.
- Test: add to `scripts/gm48_test_held/gm48_test_held.gml`

**Interfaces:**
- `award(_achievement) -> Bool`. `_achievement` is a name, or a UUID.
  - It returns true while it waits for the catalog.
  - Once the catalog is in, it resolves through `find_achievement` and works with the UUID from then on, so `earned`, `held` and events carry the UUID and the name.
  - A key that isn't found calls `_client._problem("award:" + gm48_name_key(key), "gm48_award: there's no achievement called \"" + key + "\". This game's achievements are: " + <names joined by ", "> + ".")`. With none on gm48.net, the sentence after the first is "This game has no achievements on gm48.net yet." It returns false, whether signed in or signed out.
- `submit(_board, _value, _meta) -> Bool`. `_board` is a name, or an ID. It waits and resolves the same way.
  - Not found: `_problem("board:" + gm48_name_key(key), "gm48_submit_score: there's no leaderboard called \"" + key + "\". This game's leaderboards are: " + <names> + ".")`.
  - For a signed-in submit, this check replaces the round trip to the server's 404.
- `GM48UI.show_leaderboard(_board)` resolves the same way. Not found, it says the same sentence with `gm48_show_leaderboard` and doesn't open.
- Waiting entries are unique per key. Per board, the latest value is kept.

- [ ] **Step 1: Write the failing tests**

```gml
// in gm48_test_held()
var _early = gm48_test_client({ leaderboards: true, achievements: true, multiplayer: false }); // no catalog yet
_early.ui._now = function() { return global.gm48_fake_time; };
_early.start(); // queues the catalog request; nothing answers it yet
gm48_check(_early.achievements.award("First Flight"), "an award by name before the catalog waits");
gm48_check(_early.leaderboards.submit("fastest  RUN", 1200), "a score by name before the catalog waits, any case and spacing");
_early.achievements.award("first flight");
gm48_test_reply(_early, 200, gm48_test_catalog_reply());
gm48_check(array_length(_early.achievements.held()) == 1 && array_length(_early.ui.toasts) == 1, "held award made before the catalog shows its toast once");
gm48_check(array_length(_early.leaderboards.held()) == 1 && _early.leaderboards.held()[0].value == 1200 && _early.leaderboards.held()[0].id == 3, "the waiting score is held under the board's ID once the catalog lands");
gm48_check(_early.achievements.held()[0] == "aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee", "a name resolves to its UUID");

var _offline = gm48_test_client({ leaderboards: true, achievements: true, multiplayer: false });
_offline.start();
_offline.achievements.award("aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee");
gm48_test_reply(_offline, 0, "");
_offline.retry();
gm48_test_reply(_offline, 200, gm48_test_catalog_reply());
gm48_check(array_length(_offline.achievements.held()) == 1, "early calls survive a failed catalog");

var _wrong = gm48_test_client_with_catalog({ leaderboards: true, achievements: true, multiplayer: false });
global.gm48_test_log = [];
_wrong._log = function(_line) { array_push(global.gm48_test_log, _line); };
gm48_check(!_wrong.achievements.award("First Fligt") && global.gm48_test_log[0] == "[gm48] gm48_award: there's no achievement called \"First Fligt\". This game's achievements are: First Flight, Night Owl.", "an unknown name lists the real ones");
gm48_check(!_wrong.leaderboards.submit(99, 5) && array_length(_wrong.problems) == 2, "an unknown board is said");
gm48_check(_wrong.leaderboards.submit("3", 5) && _wrong.leaderboards.submit(3, 6), "a board's ID works as a number or digits");
gm48_check(gm48_name_key("  First \t Flight ") == "first flight", "names match ignoring case and runs of spaces");
```

- [ ] **Step 2: Run `tools/test.sh` and expect FAIL.** The current test `nothing is awarded before the catalog loads` (`gm48_test_achievements.gml:7`) now fails. Change it to `gm48_check(_achievements.award(_uuid) && !_achievements.earned(_uuid), "an award before the catalog waits, unearned")`.
- [ ] **Step 3: Implement it.**
- [ ] **Step 4: Run `tools/test.sh` and expect PASS.**
- [ ] **Step 5: Commit** with `feat: achievements and leaderboards by name; early calls wait for the catalog`.

### Task 5: The `gm48_` functions

**Files:**
- Create: `scripts/gm48_api/gm48_api.gml` (packaged)
- Test: `scripts/gm48_test_api/gm48_test_api.gml` (new suite)

**Interfaces** (all in `gm48_api.gml`, each with a `///` doc comment written for a beginner):
- `gm48_client() -> Struct.GM48`. When `global.gm48` isn't a struct, it calls `instance_create_depth(0, 0, -16000, obj_gm48)`. Returns `global.gm48`.
- `gm48_award(_achievement: String) -> Bool`: a name, or a UUID
- `gm48_submit_score(_board: String|Real, _value: Real|String, _meta: Struct = undefined) -> Bool`: a name, or an ID
- `gm48_show_leaderboard(_board: String|Real) -> Bool`
- `gm48_wants_input() -> Bool`. Never creates the client; false when there is none or no `ui`.
- `gm48_sign_in() -> Bool`. Calls `ui.open_sign_in()`, or `sign_in()` without screens.
- `gm48_sign_out()`
- `gm48_signed_in() -> Bool`
- `gm48_player() -> Struct|Undefined`, holding `{ id, name, avatar }` while signed in.
- `gm48_account_label() -> String`
- `gm48_account_pressed()`
- `gm48_on(_type: String, _fn: Function) -> Real`, `gm48_off(_handle: Real) -> Bool`
- A module that is off says, through `_problem("module:<name>", …)`, "gm48_award needs achievements: set modules.achievements to true in gm48_game." It returns false. Use the matching function name and module in each.
- `gm48_show_leaderboard` without screens says "gm48_show_leaderboard draws the package's screens, which are off (ui.enabled in gm48_config)."
- `gm48_account_label` without screens returns the same text as with them. Move the label into the core as `GM48.account_label()`, and `ui.account_label` calls it.

- [ ] **Step 1: Write the failing test**

```gml
function gm48_test_api() {
    var _saved = variable_global_exists("gm48") ? global.gm48 : undefined;
    global.gm48 = gm48_test_client_with_catalog({ leaderboards: false, achievements: true, multiplayer: false });
    global.gm48._log = function(_line) {};
    gm48_check(gm48_award("First Flight") && array_length(global.gm48.achievements.held()) == 1, "gm48_award awards by name");
    gm48_check(!gm48_submit_score("Fastest run", 10) && global.gm48.problems[array_length(global.gm48.problems) - 1].key == "module:leaderboards", "a module that is off is said, not a crash");
    gm48_check(!gm48_signed_in() && is_undefined(gm48_player()) && gm48_account_label() == "Sign in to gm48", "signed-out state");
    gm48_check(!gm48_wants_input(), "no panel, no input wanted");
    gm48_check(gm48_show_leaderboard("Fastest run") == false, "a leaderboard needs the leaderboards module");
    global.gm48 = undefined;
    gm48_check(!gm48_wants_input() && !instance_exists(obj_gm48), "gm48_wants_input never creates the client");
    var _first = gm48_client();
    gm48_check(instance_number(obj_gm48) == 1 && is_struct(_first), "the first call creates obj_gm48");
    with (obj_gm48) instance_destroy();
    gm48_check(is_undefined(global.gm48), "destroying obj_gm48 ends the client");
    gm48_client();
    gm48_check(instance_number(obj_gm48) == 1 && is_struct(global.gm48), "a destroyed obj_gm48 comes back on the next call");
    with (obj_gm48) instance_destroy();
    global.gm48 = _saved;
}
```

- [ ] **Step 2: Run `tools/test.sh` and expect a compile error** for `gm48_award`.
- [ ] **Step 3: Implement `gm48_api.gml` and `GM48.account_label()`.** Add the resource with `tools/gmres.py script gm48_api --folder gm48`.
- [ ] **Step 4: Run `tools/test.sh` and expect PASS.**
- [ ] **Step 5: Commit** with `feat: gm48_ functions that create the client and never crash`.

### Task 6: Calls that are safe every Step

**Files:**
- Modify: `scripts/gm48_ui/gm48_ui.gml:77` (`show_leaderboard`)
- Modify: `scripts/gm48_leaderboards/gm48_leaderboards.gml:55` (`submit`). Add `last_value` and `last_at` to the board struct from `board()` at line 20.
- Test: add to `scripts/gm48_test_leaderboards/gm48_test_leaderboards.gml` and `scripts/gm48_test_ui/gm48_test_ui.gml`

**Interfaces:**
- `show_leaderboard(_board)`: resolves the name or ID first (Task 4). It returns at once when `panel == "leaderboard"` and `board_id` is that board's ID: no reload, no `opened` event, no animation restart.
- `submit(_id, _value, _meta)`: when `string(_value) == board.last_value` and `_client._now() - board.last_at < 2000`, it returns true and sends nothing. This applies signed in and signed out. A submit from `_send_held` is exempt.

- [ ] **Step 1: Write the failing tests**

```gml
// gm48_test_leaderboards
var _c = gm48_test_client_with_catalog({ leaderboards: true, achievements: false, multiplayer: false });
gm48_test_sign_in(_c);
var _submits = function(_client) {
    var _n = 0;
    for (var _i = 0; _i < array_length(global.gm48_sent); ++_i) if (string_pos("/scores", global.gm48_sent[_i].url) > 0) _n += 1;
    for (var _i = 0; _i < array_length(_client._queue); ++_i) if (_client._queue[_i].kind == "leaderboard_submit") _n += 1;
    return _n;
};
repeat (60) _c.leaderboards.submit(3, 1500);
gm48_check(_submits(_c) == 1, "the same score every Step is sent once");
gm48_test_reply(_c, 200, { data: { id: 1 } });
global.gm48_fake_time += 2500;
_c.leaderboards.submit(3, 1500);
gm48_check(_submits(_c) == 2, "the same score after two seconds is a new run");

// gm48_test_ui
var _u = gm48_test_ui_client();
global.gm48_test_opens = 0;
_u.on(GM48_EVENT_OPENED, function(_e) { global.gm48_test_opens += 1; });
repeat (60) _u.ui.show_leaderboard("Fastest run");
gm48_check(global.gm48_test_opens == 1, "showing the open board every Step opens it once");
```

- [ ] **Step 2: Run `tools/test.sh` and expect FAIL.**
- [ ] **Step 3: Implement it.**
- [ ] **Step 4: Run `tools/test.sh` and expect PASS.**
- [ ] **Step 5: Commit** with `feat: submit and show_leaderboard are safe to call every Step`.

### Task 7: The notice panel in IDE runs

**Files:**
- Modify: `scripts/gm48_ui/gm48_ui.gml`:
  - add `notice = undefined` (shape `{ text, born }`)
  - add the `_dev_run` seam, `GM_build_type == "run"` by default
  - add `_notice(_text)`
  - `step` retires the notice after 8000 ms
- Modify: `scripts/gm48_ui_draw/gm48_ui_draw.gml`. Add `gm48_ui_draw_notice(_ui, _rect, _s)`, called from `gm48_ui_draw` after the toasts.
- Modify: `objects/obj_example_shots/Create_0.gml`. Add a shot `19-notice.png`.
- Test: add to `scripts/gm48_test_ui/gm48_test_ui.gml`

**Interfaces:**
- `_notice(_text)`: when `_dev_run()` is true, sets `notice = { text: _text, born: _now() }`, replacing any earlier notice. Otherwise it does nothing.
- Drawing:
  - A panel on its own, with padding and the gm48 logo, and the label "For you, not your players" above the sentence.
  - It sits in the bottom-left corner, or bottom-right when `toast_corner == "bottom_left"`, so it never overlaps a toast.
  - It shows one notice at a time.

- [ ] **Step 1: Write the failing test**

```gml
var _n = gm48_test_ui_client();
_n.ui._dev_run = function() { return true; };
_n._log = function(_line) {};
_n._problem("x", "First.");
_n._problem("y", "Second.");
gm48_check(_n.ui.notice.text == "Second.", "the newest notice shows, one at a time");
gm48_test_ui_wait(_n, 8100);
gm48_check(is_undefined(_n.ui.notice), "a notice leaves after eight seconds");
var _p = gm48_test_ui_client();
_p.ui._dev_run = function() { return false; };
_p._log = function(_line) {};
_p._problem("x", "First.");
gm48_check(is_undefined(_p.ui.notice), "a built game never shows notices");
```

- [ ] **Step 2: Run `tools/test.sh` and expect FAIL.**
- [ ] **Step 3: Implement it, then run `tools/shots.sh`** and look at `19-notice.png`. Check these at 1280x720 and at a 320x180 GUI:
  - nothing overlaps;
  - the text sits on its own panel;
  - the first thing to read is the sentence.
- [ ] **Step 4: Run `tools/test.sh` and expect PASS.**
- [ ] **Step 5: Commit** with `feat: setup problems show on screen in runs from the IDE`.

### Task 8: Custom screens keep their state

**Files:**
- Modify: `scripts/gm48_config/gm48_config.gml`. Add `draw: true` under `ui`, with the comment "false keeps the screens working and skips only the drawing; draw them yourself from global.gm48.ui".
- Modify: `objects/obj_gm48/Draw_75.gml`. Draw only when `global.gm48.ui.config.draw`.
- Modify: `scripts/gm48_ui/gm48_ui.gml`. Add public `hit(_action, _x, _y, _w, _h)` and `clear_hits()`, and use them in place of `_hits` writes.
- Modify: `scripts/gm48_ui_draw/gm48_ui_draw.gml:17,121`. Use `_ui.clear_hits()` and `_ui.hit(...)`.
- Test: add to `scripts/gm48_test_ui/gm48_test_ui.gml`

**Interfaces:**
- `hit(_action: String, _x, _y, _w, _h)`. `_action` is one of `"sign_in"`, `"back"`, `"confirm"`, `"page_prev"` or `"page_next"`. The coordinates are in the same pixels as `pointer()`.
- `clear_hits()` is called once at the start of each custom draw.

- [ ] **Step 1: Write the failing test**

```gml
var _d = gm48_test_ui_client();
_d.ui.show_leaderboard(3);
_d.ui.clear_hits();
_d.ui.hit("back", 10, 10, 50, 20);
_d.ui._input.mouse = [20, 15];
_d.ui._input.click = true;
_d.ui.step();
gm48_check(_d.ui.panel == "none", "a custom hit area closes the board");
```

- [ ] **Step 2: Run `tools/test.sh` and expect FAIL.**
- [ ] **Step 3: Implement it.**
- [ ] **Step 4: Run `tools/test.sh` and expect PASS.** Then run `tools/shots.sh` and expect no change in the shots.
- [ ] **Step 5: Commit** with `feat: ui.draw false keeps the screens' state for custom drawing`.

### Task 9: Multiplayer reports through events and holds its state

**Files:**
- Modify: `scripts/gm48_multiplayer/gm48_multiplayer.gml`:
  - `_step` drains `relay.poll()` itself and turns relay events into hub events;
  - the logic of the public `poll()` moves into `_take_relay_events()`, and `poll()` is removed;
  - add `match()` and `_player(_peer)`;
  - add the payload tags.
- Modify: `objects/obj_live_test/Step_0.gml:8,14,153-168`. Listen with `host.on(...)` and `peer.on(...)` instead of `poll()`, and send through `send`.
- Leave `objects/obj_relay_test` and `scripts/gm48_test_relay` as they are. They drive `GM48Relay` directly, which stays the transport.
- Test: `scripts/gm48_test_multiplayer/gm48_test_multiplayer.gml`. Update every `poll()` use, and add the checks below.

**Interfaces:**
- Consumes: `_emit` and `on` (Task 2), `_problem` (Task 3).
- Produces, in `gm48_multiplayer.gml`: the public macros `GM48_MATCH_*`, `GM48_REASON_*` and `GM48_TOPOLOGY_*`, with the spec's values. Also the internal macros `GM48_MP_BYTES 0`, `GM48_MP_DATA 1`, `GM48_MP_CONTROL 2` and `GM48_MP_MAX_DATA 2047`.
- Produces:
  - `GM48Multiplayer.match() -> Struct|Undefined`, holding `{ id, code, state: GM48_MATCH_JOINING|GM48_MATCH_LOBBY|GM48_MATCH_PLAYING, topology, max_players, public, host, slot, players: [{ slot, user_id, name, avatar, host, you }] }`. It is `GM48_MATCH_JOINING` from the seat request until WELCOME, `GM48_MATCH_LOBBY` after it, and `GM48_MATCH_PLAYING` after the start control message, or after the host's `start()` succeeds.
  - `GM48Multiplayer.send(_data, _to = undefined) -> Bool`
  - `GM48Multiplayer.send_bytes(_buffer, _size, _to = undefined) -> Bool`
  - `GM48Multiplayer.start() -> Bool`. It PATCHes `{ status: "playing" }` and sends control `{ kind: "start" }` to everyone.
  - `GM48Multiplayer.find() -> Bool`. It is the old `list()`, and emits `matches`.
- Emitted events (exact fields, from the spec's Multiplayer section): `match_joined`, `player_joined`, `player_left`, `match_started`, `match_ended`, `message`, `bytes`, `matches`, and `failed` with `feature: "multiplayer"`.
- The `match_ended` reason comes from the relay's close: a deliberate `leave()` is `GM48_REASON_LEFT`, a `leave` event about you with reason `kicked` is `GM48_REASON_KICKED`, the host's leave is `GM48_REASON_CLOSED`, and anything else is `GM48_REASON_LOST`. The message is the relay's sentence, or "You left the match." for `GM48_REASON_LEFT`. `player_left` reasons map the relay's `closed`, `timed_out`, `kicked` and `replaced` to `GM48_REASON_LEFT`, `_TIMED_OUT`, `_KICKED` and `_REPLACED`.
- `send`:
  - encodes `json_stringify(_data)` behind tag 1;
  - when the UTF-8 length is over `GM48_MP_MAX_DATA`, calls `_problem("send_size", "gm48_send: that message is <n> bytes; the most is 2047. Send less at a time.")` and returns false;
  - with `_to` undefined, a host-topology peer sends to the host, and everyone else sends to all;
  - a peer in a host match sending to a slot that isn't 0 says "gm48_send: in a host match, players send to the host only." and returns false.
- Receiving: tag 1 → `message` with `data = json_parse(...)`. Tag 0 → `bytes`, whose buffer is freed after the event's listeners return. Tag 2 → handled inside. Any other tag, or a kind it doesn't know, is ignored.

- [ ] **Step 1: Write the failing tests** in `gm48_test_multiplayer`. Use a real `GM48Relay` from `gm48_test_relay_client()` assigned to `_client.multiplayer.relay`, and reuse `gm48_test_relay_welcome` and `gm48_test_relay_event`.

```gml
var _c = gm48_test_multiplayer_client();
var _relay = gm48_test_relay_client();
_c.multiplayer.relay = _relay;
var _got = [];
var _kinds = [GM48_EVENT_MATCH_JOINED, GM48_EVENT_PLAYER_JOINED, GM48_EVENT_MESSAGE, GM48_EVENT_BYTES, GM48_EVENT_MATCH_STARTED, GM48_EVENT_MATCH_ENDED];
for (var _i = 0; _i < array_length(_kinds); ++_i) _c.on(_kinds[_i], method({ got: _got }, function(_e) { array_push(got, _e); }));
_c.multiplayer.join_code("K7PQ2M");
gm48_check(_c.multiplayer.match().state == GM48_MATCH_JOINING, "a seat request is a joining match");
gm48_test_reply(_c, 200, gm48_test_session_reply(1));
gm48_test_relay_welcome(_relay, 1, 0);
_c.step();
gm48_check(_got[0].type == GM48_EVENT_MATCH_JOINED && _c.multiplayer.match().state == GM48_MATCH_LOBBY && _c.multiplayer.match().code == "K7PQ2M", "WELCOME is match_joined, in the lobby");
var _you = _c.multiplayer.match().players;
gm48_check(array_length(_you) >= 1, "players come from the relay");

var _json = json_stringify({ x: 3 });
var _frame = gm48_test_bytes([0x20, 0x00, 0x01, _json]);
gm48_test_relay_event(_relay, network_type_data, _frame, buffer_tell(_frame));
buffer_delete(_frame);
_c.step();
var _last = _got[array_length(_got) - 1];
gm48_check(_last.type == GM48_EVENT_MESSAGE && _last.from == 0 && _last.data.x == 3 && _last.player.host, "tag 1 is a message with its data, from the host");

_frame = gm48_test_bytes([0x20, 0x00, 0x09, 0x01]);
gm48_test_relay_event(_relay, network_type_data, _frame, buffer_tell(_frame));
buffer_delete(_frame);
var _count = array_length(_got);
_c.step();
gm48_check(array_length(_got) == _count, "an unknown tag is ignored");

_frame = gm48_test_bytes([0x20, 0x00, 0x02, json_stringify({ kind: "start" })]);
gm48_test_relay_event(_relay, network_type_data, _frame, buffer_tell(_frame));
buffer_delete(_frame);
_c.step();
gm48_check(_got[array_length(_got) - 1].type == GM48_EVENT_MATCH_STARTED && _c.multiplayer.match().state == GM48_MATCH_PLAYING, "the start control message starts the match");

global.gm48_relay_sent = [];
gm48_check(_c.multiplayer.send({ dx: 1 }), "a player sends data");
var _sent = global.gm48_relay_sent[0];
gm48_check(_sent[0] == 0x10 && _sent[2] == 0x01, "a host-match player's data goes to the host, tagged as data");
_c._log = function(_line) {};
var _big = string_repeat("a", 2100);
gm48_check(!_c.multiplayer.send({ text: _big }) && _c.problems[array_length(_c.problems) - 1].key == "send_size", "too big is said, not sent");
gm48_check(!_c.multiplayer.send({ a: 1 }, 2), "a host-match player can't send to another player");

_c.multiplayer.leave();
_c.step();
gm48_check(_got[array_length(_got) - 1].type == GM48_EVENT_MATCH_ENDED && _got[array_length(_got) - 1].reason == GM48_REASON_LEFT && is_undefined(_c.multiplayer.match()), "leaving ends the match as left");
```

`gm48_test_bytes` already writes strings as their bytes, as `gm48_test_relay_welcome` does with "Ada".

- [ ] **Step 2: Run `tools/test.sh` and expect FAIL.**
- [ ] **Step 3: Implement it.**
  - Keep the one quiet ticket retry from the old `poll()` inside `_take_relay_events()`.
  - The `bytes` event's buffer is the relay's delivered copy, freed on the next drain as now.
  - The host's `start()` emits `match_started` locally once the PATCH succeeds.
- [ ] **Step 4: Run `tools/test.sh` and expect PASS.** Then run `tools/relay-test.sh <relay checkout>` and expect `GM48RELAY PASS`.
- [ ] **Step 5: Commit** with `feat: multiplayer events, match state and struct messages`.

### Task 10: The `gm48_` multiplayer functions

**Files:**
- Modify: `scripts/gm48_api/gm48_api.gml` (from Task 5)
- Modify: `scripts/gm48_multiplayer/gm48_multiplayer.gml`. Add `_after_sign_in` (a pending `{ action, argument }`), run when `signed_in` arrives, dropped with a `failed` when the sign-in panel closes signed out.
- Modify: `objects/obj_example_multiplayer/*`. Rewrite the example match on the `gm48_` functions with struct messages: the host sends `{ players: [{ slot, x, y }] }` and players send `{ dx, dy }`. Keep the H, J and L keys and the typed code.
- Test: `scripts/gm48_test_api/gm48_test_api.gml`

**Interfaces:** the functions and signatures in the spec's Multiplayer table, exactly:
- `gm48_host(_options = {}) -> Bool`
- `gm48_join(_code_or_match) -> Bool`
- `gm48_find_matches() -> Bool`
- `gm48_leave() -> Bool`
- `gm48_start_match() -> Bool`
- `gm48_kick(_slot) -> Bool`
- `gm48_send(_data, _to = undefined) -> Bool`
- `gm48_send_bytes(_buffer, _size, _to = undefined) -> Bool`
- `gm48_match() -> Struct|Undefined`
- `gm48_match_results(_placements, _metadata = undefined) -> Bool`

Behaviour:
- `gm48_host` maps `public: true` to `visibility: "public"`, and anything else to `"private"`.
- `gm48_join` takes a six-character string (a code) or a struct with `id` (from `matches`). Anything else says "gm48_join takes the six-character code or a match from gm48_find_matches."
- Host-only calls from a player say "<name> is for the host only." and return false.
- A module that is off says "gm48_host needs multiplayer: set modules.multiplayer to true in gm48_game.", with the matching function name.
- Signed out with screens: `gm48_host` and `gm48_join` open sign-in, return true, and carry on after sign-in. Without screens they say "Sign the player in first (gm48_sign_in)." and return false.

- [ ] **Step 1: Write the failing tests**

```gml
var _saved = global.gm48;
global.gm48 = gm48_test_ui_client(); // signed out, multiplayer off
global.gm48._log = function(_line) {};
gm48_check(!gm48_host() && global.gm48.problems[array_length(global.gm48.problems) - 1].key == "module:multiplayer", "multiplayer off is said");
global.gm48 = gm48_test_client({ leaderboards: false, achievements: false, multiplayer: true });
global.gm48._log = function(_line) {};
gm48_check(gm48_host({ max_players: 2 }) && global.gm48.ui.panel == "sign_in", "hosting signed out opens sign-in");
gm48_test_reply(global.gm48, 200, gm48_test_code_reply());
gm48_test_reply_after_poll(global.gm48, 5000, { token_type: "Bearer", access_token: "a", refresh_token: "r", expires_in: 3600 });
gm48_test_reply(global.gm48, 200, { data: { id: 7, name: "Ada", avatar_asset: "" } });
var _body = json_parse(gm48_test_last_sent().body);
gm48_check(string_pos("/sessions", gm48_test_last_sent().url) > 0 && _body.max_players == 2 && _body.visibility == "private", "it hosts once signed in, private by default");
gm48_check(!gm48_join(42), "gm48_join refuses what isn't a code or a match");
gm48_check(!gm48_start_match(), "start needs a match you host");
global.gm48 = _saved;
```

- [ ] **Step 2: Run `tools/test.sh` and expect FAIL.**
- [ ] **Step 3: Implement it, and rewrite the example match.**
- [ ] **Step 4: Run `tools/test.sh` and expect PASS.** Then run `tools/live-test.sh` and expect `GM48LIVE PASS 12 checks`. Then play the example's multiplayer room with two copies (`GM48_PROFILE=a` and `GM48_PROFILE=b`) against gm48.test and the local relay: host, join by code, move, leave.
- [ ] **Step 5: Commit** with `feat: gm48_host, gm48_join, gm48_send and the rest of multiplayer`.

### Task 11: The examples and the docs follow the goals

**Files:**
- Modify: every `objects/obj_example_*` event that calls `global.gm48.*`, so it uses the `gm48_` functions. `obj_example_multiplayer` was done in Task 10. `obj_example_shots` stays on internals.
- Modify: `README.md`, `CONTRIBUTING.md`, `docs/VERIFICATION.md`, and the header comments of `gm48_core`, `gm48_ui`, `gm48_ui_draw`, `gm48_config` and `gm48_achievements`.
- Regenerate: `docs/screenshots` with `tools/shots.sh docs/screenshots`

**README order** (one heading each, in this order):
1. One paragraph on what it does, and the leaderboard screenshot.
2. **Download**
3. **Your First Achievement**, three numbered steps:
   - import;
   - create the script `gm48_game` and paste the setup block from the game's GameMaker page (with a screenshot of the block on gm48.net, taken after the website plan's Task 3), with "You do this once.";
   - press **Copy GML** on the achievement's row and paste `gm48_award("First Flight");` where the player earns it, then run.
   End with the toast screenshot and two lines:
   - "Not signed in? The pop-up offers it, and the achievement is kept until they do."
   - "Added another achievement on gm48.net? Copy its line. gm48_game stays as it is."
4. **Leaderboards**: `gm48_submit_score("High Score", score)` and `gm48_show_leaderboard("High Score")` at game over, "safe to call every Step", then the board screenshots. Add one line: "The board ranks one best score per player, the way you set it up on gm48.net: higher or lower is better, numbers or times."
   Add a short **Turning a Module On Later** note: edit `modules` in `gm48_game`. Players who signed in before are asked once to sign in again, and nothing they earn is lost.
5. **A Sign-in Item in Your Menu** (optional): `gm48_account_label`, `gm48_account_pressed`, `gm48_wants_input`, and why.
6. **When Something Goes Wrong**: the `[gm48]` lines and the notice panel (screenshot `19-notice.png`), plus a table of the sentences from Task 3 and Task 4 and their fixes.
7. **Going Further**, one step away, with plain sub-headings:
   - events (`gm48_on(GM48_EVENT_…)` with each event's fields, as a table);
   - the player (`gm48_player`);
   - the screens' options;
   - drawing your own (`ui.draw: false`, `hit`);
   - pausing with `instance_deactivate_all()` (reactivate `obj_gm48` with `instance_activate_object(obj_gm48)`);
   - `global.gm48` for experts.
8. **Multiplayer**: "the hardest feature; most jam games don't need it". Then three short parts:
   - host or join (`gm48_host`, `gm48_join`, showing `gm48_match().code`);
   - send and receive (`gm48_send`, and `gm48_on("message")` with the struct);
   - start, leave and results.
   Then the events table and `gm48_match()`'s fields from the spec. `gm48_send_bytes` sits under "For experts".
9. **Security** and **Licences**, as now.

Remove all of these: "Put `obj_gm48` in your first room", `on_close`, `on_event` and `example_config`.

- [ ] **Step 1: Update the example objects.**
- [ ] **Step 2: Run `tools/test.sh` and expect PASS.** Then run `tools/shots.sh docs/screenshots` and look at every shot.
- [ ] **Step 3: Run the live check.** Use `tools/live-test.sh /Volumes/External/webdev/gm48.net <relay checkout> <records.json>`, with fresh records made as in memory `live-check-setup`. Expect `GM48LIVE PASS 12 checks`. If `obj_live_test` used `on_event`, `gm48_config` or a removed field, update it to the new calls first.
- [ ] **Step 4: Write the README in the order above.** Then hand the text to a separate reviewer agent with GOALS.md and no other context. Ask: "As someone making their first GameMaker game, follow this to a toast. Where do you get stuck?" Fix what it finds.
- [ ] **Step 5: Update `CONTRIBUTING.md`** for `gm48_game` and the new suites, and `docs/VERIFICATION.md` with this run's results.
- [ ] **Step 6: Run `python3 tools/package.py "<ProjectTool>"`** from a clean stash, and expect its checks to pass.
- [ ] **Step 7: Commit** with `docs: the README leads with the first achievement`.
