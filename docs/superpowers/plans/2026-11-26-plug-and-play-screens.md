# Plug-and-Play Screens Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** gm48.net for GameMaker draws its own sign-in, achievement toast and leaderboard screens, works for signed-out players, and needs only a handful of lines from the developer.

**Architecture:** gm48.net gains two public, cached read routes keyed by Game ID (a catalog loaded at boot, and paged scores) plus a `/device` redirect and dashboard copy buttons. The package gains a public request path, a catalog, a pending list for signed-out progress, paging, and a `GM48UI` module stepped and drawn by `obj_gm48`, with plain drawing functions developers can copy.

**Tech Stack:** Laravel 13, PHPUnit 12, Livewire 4 + Flux (dashboard); GML on GameMaker LTS 2026 (runtime 2026.0.0.23), headless tests through `tools/test.sh`.

**Spec:** `docs/superpowers/specs/2026-11-26-plug-and-play-design.md` (in this repo). Mockups: https://claude.ai/artifact/HffRputZEJoXkNzFY63Mco

## Global Constraints

- Two repos. Server: `/Volumes/External/webdev/gm48.net/.claude/worktrees/gamemaker-lts-plugin-consolidation-aee915` (branch `claude/gamemaker-lts-plugin-consolidation-aee915`). Package: `/Volumes/External/webdev/gm48-for-gamemaker` (branch `main`). Work locally only: no push, no GitHub repo, no deploy.
- Server: run PHP through `valet php`; never `php artisan serve`; never `npm run build`. Run `vendor/bin/pint --dirty --format agent` after PHP edits. Tests: `valet php artisan test --compact <file>`.
- Server: games already released keep working. The existing signed-in routes, including `GET leaderboards/{id}` returning every qualified score, stay unchanged.
- Package: unreleased, so no backward compatibility, deprecations or shims. Change shapes in place.
- Package tests: `tools/test.sh` must end in `GM48TESTS PASS`. New suites are registered in `objects/obj_test_runner/Create_0.gml`. New resources are added with `tools/gmres.py`.
- Layout is designed at 1280×720 GUI and scaled to the real GUI size, with a 40 px safe margin.
- Colours (DESIGN.md): canvas `#1c1c1c`, panel `#212121`, strip `#2a2a2a`, raised `#3a3a3a`, hairline `#444444`, row divider `#333333`, control edge `#777777`, text `#f3f3f3`, muted `#bdbdbd`, faint `#888888`, primary `#6ea639`, on-primary `#000000`, secondary `#8cd248`, your-row fill `#2f3a24`, gold `#d4af37`, silver `#acacac`, bronze `#cd7f32`. Dim behind panels: `#0b0a18` at 70%.
- Copy, exactly: menu "Sign in to gm48" / "Sign out {name}"; sign-in heading "Keep your scores and achievements", line "Sign in with your gm48.net account. Your game stays open while you do.", steps "On your phone or computer, open {address}" and "Enter this code", status "Waiting for you to approve it", approved "Signed in as {name}" and "Your scores and achievements now count. Back to the game in a moment."; toast label "Achievement unlocked"; strip "Sign in to gm48 to keep it"; later signed-out toasts use "Sign in to keep it" as the description; leaderboard heading "High scores", summary "Your best is {score}, {ordinal} on this board.", signed out "You scored {score}. Sign in to gm48 to put it on this board."; prompts "Sign in", "Back", "Play again", "Menu", "Page {n} of {m}".
- Copy rules for all prose, README included: address the reader as "you", no em dashes or double hyphens, never "free", "creators", "participants", "jam" alone, or "registration opens". Scan with `rg -n -i --pcre2 '(?<!game )\bjams?\b|\bcreators?\b|\x{2014}|--' <file>` (table rules `| --- |` are the only allowed matches).
- Timings: toast in 200 ms (slide 16 px + fade, ease-out), shown 4000 ms (8000 ms with the sign-in strip), out 300 ms, 500 ms gap, at most 2 visible; icon pop 0.6 → 1.12 → 1.0 over 350 ms after 100 ms (back ease); panel open/close 180 ms (scale 0.96 → 1.0, dim fade); approved panel closes after 1500 ms; waiting dots 1200 ms loop; your-row highlight fades in 150 ms; new best counts up over 600 ms; page change 150 ms slide 12 px. Reduced motion: every one of these becomes a 200 ms fade, count-up shows the final value.
- 8 scores per page.

## Review Focus

1. A browser build where `sprite_add` of an achievement icon fails (cross-origin): the toast must still draw, with the raised square in place of the icon.
2. A player who signs in while a toast with the sign-in strip is on screen: the strip must go away and pending awards must send once, not twice.
3. A board where lower is better (times like "01:23"): the best pending score and "Your best" must pick the lowest, and ranks must follow the server's order.
4. The catalog request failing or the game being unknown (404): awards made signed out are still not held for unknown UUIDs, the screens still open, and nothing errors.
5. A GUI size other than 1280×720 (say 1920×1080 or 960×540): panels stay centred, toasts stay inside the safe margin, and mouse hit-testing uses the scaled rectangles.

Each line has its test in the task that owns the code (Tasks 6, 7, 6, 5 and 9).

---

### Task 1: Public catalog route on gm48.net

**Repo:** server.

**Files:**
- Create: `app/Http/Controllers/Api/Game/CatalogController.php`
- Create: `app/Http/Resources/GameCatalogResource.php`
- Create: `app/Support/GameApiCache.php`
- Modify: `routes/api.php` (new public group inside `v4`)
- Modify: `app/GameAchievement.php`, `app/Leaderboard.php` (`booted()`: forget the catalog on saved/deleted)
- Test: `tests/Feature/Http/Controllers/Api/Game/CatalogControllerTest.php`

**Interfaces:**
- Produces: `GET /api/v4/games/{game}` (name `v4.games.catalog`), no auth, middleware `throttle:60,1`. Response:
  `{ data: { id, name, achievements: [{ uuid, name, description, icons: { large, small } }], leaderboards: [{ id, name, is_sorting_descending }] } }`. Only leaderboards with `is_viewable`; all achievements, ordered by `created_at`; leaderboards ordered by `id`.
- Headers: `Cache-Control: public, max-age=300`, `ETag` (quoted sha1 of the JSON body); a matching `If-None-Match` answers 304 with no body.
- Produces: `App\Support\GameApiCache::catalogKey(Game $game): string`, `::forgetCatalog(int $gameId): void`, `::scoresKey(Leaderboard $leaderboard, int $page): string`, `::forgetScores(int $leaderboardId): void`. Catalog stored with `Cache::rememberForever`; scores with a 30-second `Cache::remember`. Forgetting bumps a per-game or per-board version number that is part of the key, so all pages go at once.

Ruling to carry: the spec lists a leaderboard "value type" in the catalog, but leaderboards have no such column (values are numbers or time text per score), so the catalog carries only the sort direction.

Ruling to carry: Laravel's `Cache` with version keys, not Spatie Response Cache, because the app's `SharedPageCachePolicy` skips requests with query strings and its `clear()` empties the whole site cache.

- [ ] **Step 1: Write the failing tests** in `CatalogControllerTest`:
  - `test_a_guest_gets_the_catalog`: a game with two achievements and two leaderboards (one `is_viewable` false) → 200, `data.achievements` count 2 with `uuid`, `name`, `description`, `icons.small`; `data.leaderboards` count 1 with `is_sorting_descending`.
  - `test_it_sends_cache_headers_and_honours_etags`: response has `Cache-Control` containing `public` and `max-age=300` and an `ETag`; a second request with `If-None-Match` set to that ETag → 304.
  - `test_saving_an_achievement_refreshes_the_catalog`: request, rename the achievement, request again → new name.
  - `test_deleting_a_leaderboard_refreshes_the_catalog`.
  - `test_an_unknown_game_is_404`.
  - `test_it_is_rate_limited`: 61 requests in a minute → the last is 429.
- [ ] **Step 2: Run** `valet php artisan test --compact tests/Feature/Http/Controllers/Api/Game/CatalogControllerTest.php`. Expected: FAIL (route not defined).
- [ ] **Step 3: Implement** `GameApiCache`, `GameCatalogResource`, `CatalogController::__invoke(Request $request, Game $game): Response`, the route group, and the `booted()` hooks.
- [ ] **Step 4: Run** the test file. Expected: PASS. Then `vendor/bin/pint --dirty --format agent`.
- [ ] **Step 5: Commit** `feat(api): public game catalog for gm48.net for GameMaker`.

### Task 2: Public paged scores, ranked per player

**Repo:** server.

**Files:**
- Create: `app/Http/Controllers/Api/Game/LeaderboardScoresController.php`
- Create: `app/Domains/Leaderboards/RankedScores.php` (or the nearest existing domain folder for leaderboards; check `app/Collections/ScoreCollection.php` first and reuse `bestPerPlayer()`)
- Modify: `routes/api.php`, `app/Score.php` (`booted()`: `GameApiCache::forgetScores` on saved/deleted), `app/LeaderboardDisqualification.php` (same, so a disqualification shows at once)
- Test: `tests/Feature/Http/Controllers/Api/Game/LeaderboardScoresControllerTest.php`

**Interfaces:**
- Consumes: `GameApiCache` (Task 1), `Leaderboard::qualifiedScores()`, `ScoreCollection::bestPerPlayer()`.
- Produces: `GET /api/v4/games/{game}/leaderboards/{leaderboard}?page={n|me}` (name `v4.games.leaderboards.scores`), `throttle:60,1`, no auth required. The leaderboard must belong to the game and be `is_viewable`, else 404.
  Response: `{ data: { id, name, is_sorting_descending, scores: [{ rank, user_id, player, value }] }, meta: { page, pages, total, per_page: 8, rank } }`. One row per player (their best qualified score), sorted by the board's direction; `rank` starts at 1 and ties share no rank (stable by earliest `created_at`). `pages` is at least 1. `meta.rank` is the signed-in player's rank or `null`.
- `page=me` needs a bearer token (resolve with `auth('api')->user()`, no `auth:api` middleware): it returns the page holding the player's row, or page 1 with `meta.rank: null` when they have no score. Without a token, `page=me` is treated as page 1.
- Caching: plain pages use `GameApiCache::scoresKey` for 30 s. Any request carrying a bearer token is computed fresh and not stored, so "me" data never leaks between players. `Cache-Control: public, max-age=30` only on token-less responses; `private, no-store` otherwise.

Ruling to carry: the spec names `leaderboards/{id}?page=`; this route sits under `games/{game}/` instead, so the old signed-in `leaderboards/{id}` stays exactly as live games use it and every public read is keyed by Game ID, as the spec asks.

- [ ] **Step 1: Write the failing tests**:
  - `test_a_guest_gets_page_one_of_eight`: 20 players → 8 rows, `meta.pages` 3, `meta.total` 20, rows ranked 1..8 in the board's order.
  - `test_a_player_with_several_scores_appears_once_with_their_best` (both a higher-is-better and a lower-is-better board, the second with time values "01:23" and "00:59").
  - `test_page_me_returns_the_players_page_and_rank`: player ranked 11th → `meta.page` 2, `meta.rank` 11, the player's row is on that page.
  - `test_page_me_without_a_token_is_page_one`.
  - `test_disqualified_players_are_left_out` and `test_a_hidden_leaderboard_is_404` and `test_a_leaderboard_of_another_game_is_404`.
  - `test_a_new_score_shows_without_waiting_for_the_cache`.
  - `test_token_requests_are_not_cached_publicly`: `Cache-Control` contains `no-store` when a bearer token is sent.
  - `test_the_signed_in_route_still_returns_every_score`: existing `GET /api/v4/leaderboards/{id}` with a token returns all qualified rows, unpaged (guards live games).
- [ ] **Step 2: Run** the test file. Expected: FAIL (route not defined).
- [ ] **Step 3: Implement** `RankedScores::for(Leaderboard $leaderboard): Collection` (rows with `rank`), `RankedScores::pageOf(Collection $ranked, int $userId): int`, and `LeaderboardScoresController::__invoke(Request $request, Game $game, Leaderboard $leaderboard): JsonResponse`.
- [ ] **Step 4: Run** the test file and `tests/Feature/Http/Controllers/Api/LeaderboardControllerTest.php`. Expected: PASS. Pint.
- [ ] **Step 5: Commit** `feat(api): public paged leaderboard scores ranked per player`.

### Task 3: `/device` short address

**Repo:** server.

**Files:**
- Modify: `routes/web.php`
- Test: `tests/Feature/Http/DeviceRedirectTest.php`

**Interfaces:**
- Produces: `GET /device` (name `device`) → 302 to `route('passport.device')`, carrying `user_code` from the query when present.
- The device-code response's `verification_uri` is not changed in this task: the package shows whatever gm48.net sends. Pointing `verification_uri` at `/device` waits for Peter to confirm the address (spec: Open for Peter). Ledger it as open if unconfirmed when this task runs.

- [ ] **Step 1: Write the failing tests** `test_device_redirects_to_the_passport_page` and `test_device_keeps_the_user_code` (`/device?user_code=BCDFGHJK` → location ends `?user_code=BCDFGHJK`).
- [ ] **Step 2: Run.** Expected: FAIL (404).
- [ ] **Step 3: Implement** the route.
- [ ] **Step 4: Run.** Expected: PASS. Pint.
- [ ] **Step 5: Commit** `feat: gm48.net/device short address for sign-in codes`.

### Task 4: Copy code buttons on the dashboard

**Repo:** server.

**Files:**
- Modify: `resources/views/dashboard/pages/game/achievement/index.blade.php`, `resources/views/dashboard/pages/game/leaderboard/index.blade.php`
- Modify: `app/Domains/Dashboard/Data/*` DTO used by each page, if the line is built in PHP (check `AchievementsQuery` and `GameLeaderboardsQuery` for the row DTOs)
- Test: extend the existing feature tests for those two pages (find them with `rg -l "achievement/index|leaderboards" tests/Feature/Domains/Dashboard`)

**Interfaces:**
- Each achievement row shows a Flux copy button that copies exactly `global.gm48.achievements.award("{uuid}"); // {name}`.
- Each leaderboard row copies exactly `global.gm48.leaderboards.submit({id}, score); // {name}`.
- The button's accessible name is "Copy code for {name}". Use Flux's native copy pattern (search Flux docs with `search-docs` for "copyable" before building); no custom JS if Flux has it.

- [ ] **Step 1: Write the failing tests**: each page renders the exact line (HTML-escaped) and the accessible name.
- [ ] **Step 2: Run.** Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** both page tests. Expected: PASS. Pint.
- [ ] **Step 5: Commit** `feat(dashboard): copy the GameMaker line for each achievement and leaderboard`.

### Task 5: Public requests and the catalog in the package

**Repo:** package.

**Files:**
- Modify: `scripts/gm48_core/gm48_core.gml`
- Modify: `scripts/gm48_achievements/gm48_achievements.gml` (read names from the catalog, keep `earned` from `games/{id}/achievements/me`)
- Create: `scripts/gm48_test_catalog/gm48_test_catalog.gml` (suite `gm48_test_catalog`)
- Modify: `objects/obj_test_runner/Create_0.gml`, `scripts/gm48_test_achievements/gm48_test_achievements.gml`

**Interfaces:**
- Produces on `GM48`:
  - `catalog`: `{ loaded: bool, failed: bool, name: string, achievements: array<{uuid, name, description, icon_url}>, leaderboards: array<{id, name, descending}> }`.
  - `static _request_public(_job) -> Bool`: enqueues regardless of `ready`, and `_pump` sends no `Authorization` header when `_job.public == true`.
  - `static load_catalog() -> Bool`: GET `games/{game_id}`, public. Called by `start()`. A failure sets `catalog.failed` and `last_error` "Could not load this game from gm48.net." and never throws.
  - `static find_achievement(_uuid) -> Struct|Undefined` and `static find_leaderboard(_id) -> Struct|Undefined`.
- `GM48Achievements.items` is now built from `catalog.achievements` merged with the player's earned list; `award()` checks the UUID against the catalog, not against a signed-in load.

- [ ] **Step 1: Write the failing tests** in `gm48_test_catalog`:
  - "start loads the catalog without signing in": `gm48_test_client()`, `start()` → last sent URL `https://gm48.test/api/v4/games/12`, method GET, no `Authorization` header.
  - "the catalog fills names and leaderboards": reply 200 with two achievements and one leaderboard (`is_sorting_descending: false`) → `catalog.loaded`, `find_achievement(uuid).name`, `find_leaderboard(3).descending == false`.
  - "a failed catalog does not throw": reply 404 `""` → `catalog.failed`, `last_error` is the sentence, `find_achievement` is undefined.
  - "signed-in requests still carry the bearer": after `gm48_test_sign_in`, an award request has `Authorization: Bearer access-1`.
  - Update `gm48_test_achievements` so its catalog comes from the public reply.
- [ ] **Step 2: Run** `tools/test.sh`. Expected: FAIL on the new checks.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `tools/test.sh`. Expected: `GM48TESTS PASS`.
- [ ] **Step 5: Commit** `feat: load the game's catalog at start without sign-in`.

### Task 6: Hold signed-out progress and send it after sign-in

**Repo:** package.

**Files:**
- Modify: `scripts/gm48_achievements/gm48_achievements.gml`, `scripts/gm48_leaderboards/gm48_leaderboards.gml`, `scripts/gm48_core/gm48_core.gml` (hook order on sign-in)
- Test: `scripts/gm48_test_achievements/…`, `scripts/gm48_test_leaderboards/…`

**Interfaces:**
- Consumes: `catalog`, `find_achievement`, `find_leaderboard` (Task 5).
- Produces:
  - `GM48Achievements.award(_uuid)` while signed out: returns true and holds the UUID (once) when it is in the catalog; returns false for unknown UUIDs or before the catalog has loaded.
  - `GM48Achievements.held() -> Array<String>`; `GM48Leaderboards.held() -> Array<{id, value, meta}>`.
  - `GM48Leaderboards.submit(_id, _value, _meta)` while signed out: holds the best value per board, using `find_leaderboard(_id).descending` and `Score`-style comparison (numbers numerically; "mm:ss" and "hh:mm:ss" as seconds). Returns true.
  - On sign-in (`_on_signed_in`), held awards are sent first, then held scores, each once; the lists empty as each is queued.
  - A 409 reply to a held award marks it earned quietly (no `last_error`, no failure).
  - `GM48.clear_held()` empties both lists.
  - Event hook for the UI: `GM48.on_event` (a method or undefined) is called with `{ type: "earned", uuid, held: bool }` when an achievement is confirmed or held, and `{ type: "scored", id, value, held: bool }` when a score is stored or held.

- [ ] **Step 1: Write the failing tests**:
  - "a signed-out award is held, sent after sign-in": catalog loaded, signed out, `award(u)` → true, nothing sent; `gm48_test_sign_in` → an award POST for `u` is sent exactly once.
  - "an unknown UUID is not held" and "an award before the catalog loads is not held".
  - "a held award the player already has is dropped quietly": reply 409 → `earned(u)`, `last_error == ""`.
  - "only the best held score is kept" for a higher-is-better board (1200 then 900 → 1200) and a lower-is-better board ("01:23" then "00:59" → "00:59").
  - "held scores are sent after held awards".
  - "clear_held empties both lists".
  - "on_event reports held and confirmed awards".
- [ ] **Step 2: Run** `tools/test.sh`. Expected: FAIL on the new checks.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `tools/test.sh`. Expected: `GM48TESTS PASS`.
- [ ] **Step 5: Commit** `feat: keep signed-out awards and scores until the player signs in`.

### Task 7: Leaderboard paging in the package

**Repo:** package.

**Files:**
- Modify: `scripts/gm48_leaderboards/gm48_leaderboards.gml`
- Test: `scripts/gm48_test_leaderboards/gm48_test_leaderboards.gml`

**Interfaces:**
- Consumes: Task 2's route and response; `_request_public` (Task 5).
- Produces:
  - `board(_id)` gains `page`, `pages`, `total`, `rank` (Real or undefined), `rows` (array of `{ rank, user_id, player, value, is_you }`), `you` (the player's row or undefined).
  - `load_page(_id, _page) -> Bool`: GET `games/{game_id}/leaderboards/{id}?page={n}`; public when signed out, with the bearer when signed in. `_page` is a number or `"me"`.
  - When signed in and `you` is not in `rows`, `you` holds the player's row from a follow-up `page=me` request's data (one extra request per open, not per page).
  - `load()` and `load_mine()` are removed (no compatibility needed); the example rooms move to `load_page` in Task 10.

- [ ] **Step 1: Write the failing tests**:
  - "load_page asks for a page without signing in": URL `https://gm48.test/api/v4/games/12/leaderboards/3?page=2`, no `Authorization`.
  - "load_page fills rows and paging": reply with 8 rows, `meta { page: 2, pages: 3, total: 20, rank: null }` → `rows` 8, `page` 2, `pages` 3.
  - "page me finds the player": signed in, `load_page(3, "me")` → URL ends `?page=me`, `Authorization` set; reply `meta.rank 11` → `rank` 11, the row with `user_id 7` has `is_you`.
  - "a lower-is-better board keeps the server's order".
- [ ] **Step 2: Run** `tools/test.sh`. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `tools/test.sh`. Expected: `GM48TESTS PASS`.
- [ ] **Step 5: Commit** `feat: paged leaderboards that open on the player's page`.

### Task 8: `GM48UI` state, input and timing

**Repo:** package.

**Files:**
- Create: `scripts/gm48_ui/gm48_ui.gml` (constructor `GM48UI`)
- Modify: `scripts/gm48_config/gm48_config.gml` (add `ui`), `scripts/gm48_core/gm48_core.gml` (create `ui` when `config.ui.enabled`, step it, wire `on_event`)
- Create: `scripts/gm48_test_ui/gm48_test_ui.gml`; register it in `obj_test_runner`

**Interfaces:**
- Consumes: `on_event`, `catalog`, `held()`, `load_page` (Tasks 5 to 7).
- Config: `ui: { enabled: true, sign_in_key: vk_f1, toast_corner: "top_right", reduced_motion: false, prompts: { play_again: "Play again", menu: "Menu" }, sound: { toast: -1, confirm: -1, back: -1 } }`. `toast_corner` is one of `top_right`, `top_left`, `bottom_right`, `bottom_left`.
- Produces on `global.gm48.ui`:
  - `account_label() -> String` ("Sign in to gm48" / "Sign out {name}"), `account_pressed()` (opens the sign-in panel and calls `sign_in()`, or calls `sign_out()`).
  - `show_leaderboard(_id)` (opens the board panel and calls `load_page(_id, "me")` when signed in, else page 1), `close()`.
  - `wants_input() -> Bool` (a panel is open).
  - `on_close` (method or undefined), called with `{ panel: "sign_in"|"leaderboard", choice: "back"|"play_again"|"menu" }`.
  - `panel` (`"none"|"sign_in"|"leaderboard"`), `toasts` (array of `{ uuid, title, description, icon_url, strip: bool, born, state }`), `device` (`"keyboard"|"gamepad"|"mouse"`, last used).
  - `_now` (method, `current_time` by default, faked in tests), `_input` (a struct of methods `pressed(action) -> Bool` for actions `confirm`, `back`, `up`, `down`, `left`, `right`, `sign_in`, `page_prev`, `page_next`; faked in tests).
  - `step()`: input, toast lifecycle, closing the approved sign-in panel after 1500 ms.
  - `progress(_name, _duration, _start) -> Real` 0..1 and `ease_out(_t)`, `ease_back(_t)`: the timing helpers the draw code reads.
  - `best_flash` (`{ id, from, to, born }` or undefined): set when a stored score beats the player's previous best on a board that is open, for the 600 ms count-up and the row pulse.
- Mouse: `_input.mouse_x`, `_input.mouse_y` and `_input.clicked` (methods) in GUI coordinates; a click inside a prompt's rectangle from `gm48_ui_layout` (Task 9) counts as that prompt's action, and any mouse movement sets `device` to `mouse`.
- Sounds: when `config.ui.sound.toast`, `.confirm` or `.back` is a sound asset (not -1), `step()` plays it with `audio_play_sound` when a toast appears, a prompt confirms, or a panel closes.
- Rules: toasts follow the Global Constraints timings and the 2-visible limit; the first held award in a session gets `strip: true`, later held awards get `description: "Sign in to keep it"`; signing in removes every visible strip; `sign_in` input only works while a strip toast is visible or the leaderboard's signed-out bar is shown; Esc/B closes a panel; Enter/A on the leaderboard calls `on_close` with `play_again`; Left/Right and LB/RB page.

- [ ] **Step 1: Write the failing tests** in `gm48_test_ui` (fake `_now` and `_input`):
  - "account_label follows sign-in".
  - "a confirmed award shows a 4 s toast; a held one an 8 s toast with the strip".
  - "only the first held award gets the strip".
  - "at most two toasts are visible; the third waits for the gap".
  - "signing in removes the strip and sends the held award once" (Review Focus 2).
  - "sign_in input opens the sign-in panel only while a strip is visible".
  - "wants_input is true while a panel is open".
  - "the approved sign-in panel closes itself after 1500 ms".
  - "the leaderboard opens on the player's page and pages with left and right".
  - "on_close reports play_again and back".
  - "reduced motion turns every progress into a 200 ms fade".
  - "ui.enabled false creates no ui".
  - "a new best on an open board sets best_flash".
  - "a click on a prompt's rectangle counts as its action and switches device to mouse".
  - "a configured toast sound plays once per toast".
- [ ] **Step 2: Run** `tools/test.sh`. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `tools/test.sh`. Expected: `GM48TESTS PASS`.
- [ ] **Step 5: Commit** `feat: GM48UI handles the package's screens, toasts and input`.

### Task 9: Drawing the screens

**Repo:** package.

**Files:**
- Create: `scripts/gm48_ui_theme/gm48_ui_theme.gml` (colour constants, `gm48_ui_fonts()` loading fonts once with `font_add`, `gm48_ui_sprites()` loading the logo and icon with `sprite_add` from included files)
- Create: `scripts/gm48_ui_draw/gm48_ui_draw.gml`: `gm48_ui_draw(_ui)`, `gm48_ui_draw_sign_in(_ui, _rect)`, `gm48_ui_draw_toast(_ui, _toast, _rect)`, `gm48_ui_draw_leaderboard(_ui, _rect)`, `gm48_ui_draw_prompt(_ui, _action, _label, _x, _y, _align) -> Real` (width drawn), `gm48_ui_layout(_gui_w, _gui_h) -> Struct` (scale and the rectangles of every panel and toast slot)
- Add included files with `tools/gmres.py included`: `datafiles/Montserrat-ExtraBold.ttf` (from the official Montserrat OFL release; check the licence file already covers it), `datafiles/gm48-logo-navbar.png`, `datafiles/gm48-icon-256x256.png` (copy from gm48.net `public/img`)
- Modify: `objects/obj_gm48/obj_gm48.yy` (add a Draw GUI event, eventType 8, eventNum 64) and create `objects/obj_gm48/Draw_64.gml` calling `gm48_ui_draw(global.gm48.ui)` when it exists
- Remove: `scripts/gm48_sign_in_panel` (`tools/gmres.py remove gm48_sign_in_panel`); its job moves to `gm48_ui_draw_sign_in`
- Test: `scripts/gm48_test_ui/…` (layout checks), and `objects/obj_example_shots` (visual check, Task 10)

**Interfaces:**
- Consumes: `GM48UI` (Task 8), the Global Constraints colours, copy and timings.
- Achievement icons: `sprite_add(icon_url, …)` once per URL, cached on `_ui.icons`; drawn when ready, otherwise the raised square. A failed load stays the square for the session.
- Each draw function restores colour, alpha, font, halign and valign it changed. Each has a JSDoc block that says what it draws and that it can be copied into a game and changed.
- Leaderboard draw: bordered table, striped rows (`#1c1c1c`/`#262626`), hover highlight `#333333` from the mouse, trophies (a small drawn cup) in gold/silver/bronze beside places 1 to 3, your row `#2f3a24` with a 2 px secondary outline and a "You" pill, "···" gap row and your pinned row when you are off the page, footer with paging on the left and Play again / Menu prompts on the right.
- Prompts draw key caps for keyboard ("F1", "Esc", "Enter", "<", ">") and simple glyph circles for gamepad ("A", "B", "View", "LB", "RB"), from `_ui.device`.

- [ ] **Step 1: Write the failing tests** (layout is pure maths, so it is testable headless):
  - "layout at 1280x720 matches the canvas": sign-in panel `{ x: 340, y: 92, w: 600 }`, leaderboard panel `{ x: 320, w: 640 }`, first toast slot `{ x: 820, y: 36, w: 420 }` for `top_right`.
  - "layout scales to 1920x1080 and 960x540 and keeps the 40 px margin" (Review Focus 5).
  - "each toast corner keeps the toast inside the margin".
  - "a failed icon load keeps the square": `_ui.icons[$ url] = -1` → `gm48_ui_icon(_ui, url)` returns -1 without retrying (Review Focus 1).
- [ ] **Step 2: Run** `tools/test.sh`. Expected: FAIL.
- [ ] **Step 3: Implement** layout, theme, icons and the draw functions.
- [ ] **Step 4: Run** `tools/test.sh`. Expected: `GM48TESTS PASS`.
- [ ] **Step 5: Commit** `feat: draw the sign-in, toast and leaderboard screens in gm48's style`.

### Task 10: Example rooms, screenshots and README

**Repo:** package.

**Files:**
- Modify: `objects/obj_example_start`, `obj_example_leaderboard`, `obj_example_achievements` and `scripts/example_ui` so the example uses `ui.account_label()`, `ui.account_pressed()`, `award`, `submit` and `ui.show_leaderboard`, with its own plain menu
- Modify: `objects/obj_example_shots` to fake and capture: main menu signed out, sign-in waiting, sign-in approved, toast, toast with strip, leaderboard on your page, leaderboard with you off the page, leaderboard signed out
- Modify: `README.md`, `CONTRIBUTING.md`, `docs/VERIFICATION.md`
- Replace: `docs/screenshots/*` with the new captures

**Interfaces:**
- Consumes: everything above.
- README order: what it does (one paragraph), download, add it to your game (import, place `obj_gm48`, config), your menu item, achievements, leaderboards, game over, make it your own (`ui.enabled: false`, copy `gm48_ui_draw`), multiplayer (unchanged), security (mention the public catalog: it shows only what the game's page shows), troubleshooting, tests, packaging, licences. Each feature step shows the screenshot it produces, with alt text describing it.

- [ ] **Step 1: Update the shots room** to capture the eight states, run `tools/shots.sh docs/screenshots`. Expected: eight PNGs; open each and compare with the canvas.
- [ ] **Step 2: Update the example objects**, run `tools/test.sh`. Expected: `GM48TESTS PASS`.
- [ ] **Step 3: Rewrite the README** and run the copy scan from Global Constraints. Expected: only table-rule matches.
- [ ] **Step 4: Package** with `python3 tools/package.py <ProjectTool>`. Expected: `dist/gm48.yymps` and the example `.yyz` build.
- [ ] **Step 5: Commit** `docs: plug-and-play README with screenshots of the real screens`.

### Task 11: Live check for the new flow

**Repo:** package (plus local gm48.net records).

**Files:**
- Modify: `objects/obj_live_test/Create_0.gml`, `objects/obj_live_test/Step_0.gml`, `tools/live-test.sh` if records change

**Interfaces:**
- Consumes: Tasks 1, 2, 5 to 7 against the local site `http://gm48-plugin.test`.
- New steps before sign-in: the catalog loads without a token; `award(uuid)` while signed out is held; `submit` while signed out is held. After sign-in: the held award lands (earned), the held score lands; `load_page(id, "me")` returns the player's rank.

- [ ] **Step 1: Add the steps.**
- [ ] **Step 2: Run** `tools/live-test.sh <gm48.net checkout> <relay checkout> <records.json>` on desktop. Expected: `GM48LIVE PASS` with the new checks listed.
- [ ] **Step 3: Run** the same check as a GX.games browser build (as in the earlier live check). Expected: `GM48LIVE PASS`; note in `docs/VERIFICATION.md` whether achievement icons loaded or fell back.
- [ ] **Step 4: Update** `docs/VERIFICATION.md`.
- [ ] **Step 5: Commit** `test: live check covers signed-out progress and paged boards`.
