/// Checks for awards and scores made while signed out: held, then sent after sign-in.
function gm48_test_held() {
    var _first = "aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee";
    var _second = "bbbbbbbb-bbbb-4ccc-8ddd-eeeeeeeeeeee";
    var _unknown = "cccccccc-bbbb-4ccc-8ddd-eeeeeeeeeeee";
    var _sent;
    var _modules = { leaderboards: true, achievements: true, multiplayer: false };

    // Before the catalog loads nothing can be checked, so the call waits and nothing is held.
    var _client = gm48_test_client(_modules);
    gm48_check(_client.achievements.award(_first) && array_length(_client.achievements.held()) == 0, "an award before the catalog loads waits, not held");
    gm48_check(_client.leaderboards.submit(3, 100) && array_length(_client.leaderboards.held()) == 0, "a score before the catalog loads waits, not held");
    _client.dispose();

    _client = gm48_test_client_with_catalog(_modules);
    var _events = [];
    var _hear = method({ events: _events }, function(_event) { array_push(events, _event); });
    _client.on(GM48_EVENT_EARNED, _hear);
    _client.on(GM48_EVENT_SCORED, _hear);
    var _count = array_length(global.gm48_sent);

    gm48_check(_client.achievements.award(_first), "a signed-out award returns true");
    gm48_check(_client.achievements.award(_first), "awarding it again is fine");
    gm48_check(array_length(_client.achievements.held()) == 1 && _client.achievements.held()[0] == _first, "the award is held once");
    gm48_check(!_client.achievements.award(_unknown) && array_length(_client.achievements.held()) == 1, "an unknown UUID is not held");
    gm48_check(array_length(global.gm48_sent) == _count, "nothing is sent while signed out");
    gm48_check(array_length(_events) == 1 && _events[0].type == "earned" && _events[0].uuid == _first && _events[0].held, "the earned event reports the held award once");

    // Lower is better on board 3: the best held time is kept.
    gm48_check(_client.leaderboards.submit(3, "01:23"), "a signed-out score returns true");
    _client.leaderboards.submit(3, "00:59", { lap: 2 });
    _client.leaderboards.submit(3, "01:10");
    var _held = _client.leaderboards.held();
    gm48_check(array_length(_held) == 1 && _held[0].value == "00:59" && _held[0].meta.lap == 2, "only the best held time is kept (got " + string(_held) + ")");
    gm48_check(!_client.leaderboards.submit(99, 5), "a board that isn't in the catalog is not held");
    gm48_check(_events[1].type == "scored" && _events[1].id == 3 && _events[1].held, "the scored event reports held scores");

    // Signing in sends the player's achievements check, then the held award, then the held score.
    _count = array_length(global.gm48_sent);
    gm48_test_sign_in(_client);
    var _urls = [];
    for (var _i = _count; _i < array_length(global.gm48_sent); ++_i) array_push(_urls, global.gm48_sent[_i].url);
    gm48_check(_urls[array_length(_urls) - 1] == "https://gm48.test/api/v4/games/12/achievements/me", "the player's achievements are checked first");
    gm48_test_reply(_client, 200, { data: [] });
    _sent = gm48_test_last_sent();
    gm48_check(_sent.url == "https://gm48.test/api/v4/game-achievements/" + _first + "/award", "the held award is sent next");
    gm48_check(array_length(_client.achievements.held()) == 0, "the held award list empties once sent");
    gm48_test_reply(_client, 201, { message: "Achievement awarded successfully." });
    gm48_check(_client.achievements.earned(_first), "the held award lands");
    var _last = _events[array_length(_events) - 1];
    gm48_check(_last.type == "earned" && !_last.held && _last.from_hold, "the confirmation says it came from a hold");
    _sent = gm48_test_last_sent();
    gm48_check(_sent.url == "https://gm48.test/api/v4/leaderboards/3/scores" && string_pos("value=00%3A59", _sent.body) > 0, "the held score is sent after the award");
    gm48_check(array_length(_client.leaderboards.held()) == 0, "the held score list empties once sent");
    _client.dispose();

    // Higher is better keeps the highest; a held award the player already has is dropped quietly.
    _client = gm48_test_client(_modules);
    _client.load_catalog();
    var _catalog = gm48_test_catalog_reply();
    _catalog.data.leaderboards[0].is_sorting_descending = true;
    gm48_test_reply(_client, 200, _catalog);
    _client.leaderboards.submit(3, 1200);
    _client.leaderboards.submit(3, 900);
    gm48_check(_client.leaderboards.held()[0].value == 1200, "only the highest held score is kept");
    _client.achievements.award(_second);
    gm48_test_sign_in(_client);
    gm48_test_reply(_client, 200, { data: [{ uuid: _second }] });
    gm48_test_reply(_client, 409, { message: "User already has this achievement." });
    gm48_check(_client.achievements.earned(_second) && _client.last_error == "" && !_client.achievements.failed(_second), "a held award the player has is dropped quietly");
    _client.dispose();

    // clear_held empties both lists.
    _client = gm48_test_client_with_catalog(_modules);
    _client.achievements.award(_first);
    _client.leaderboards.submit(3, 5);
    _client.clear_held();
    gm48_check(array_length(_client.achievements.held()) == 0 && array_length(_client.leaderboards.held()) == 0, "clear_held empties both lists");
    _client.dispose();

    // Names, early calls that wait, and unknown names said.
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
    gm48_check(_wrong.achievement_names()[1] == "Night Owl" && _wrong.leaderboard_names()[0] == "Fastest run", "names are listed in catalog order");
    gm48_check(_wrong.find_leaderboard("FASTEST run").id == 3 && _wrong.find_leaderboard(3).id == 3 && _wrong.find_achievement("night  owl").uuid == _second, "find_* accept names, IDs and UUIDs");
    _wrong.ui.show_leaderboard("Fastest run");
    gm48_check(_wrong.ui.panel == "leaderboard" && _wrong.ui.board_id == 3, "show_leaderboard takes a name");
    _wrong.ui.close();
    _wrong.ui.show_leaderboard("Slowest run");
    gm48_check(_wrong.ui.panel == "none" && string_pos("gm48_show_leaderboard: there's no leaderboard called \"Slowest run\". This game's leaderboards are: Fastest run.", global.gm48_test_log[array_length(global.gm48_test_log) - 1]) > 0, "an unknown board is not opened and is said");

    // A signed-in call by name goes out under the UUID / ID.
    var _named = gm48_test_client_with_catalog(_modules);
    gm48_test_sign_in(_named);
    gm48_test_reply(_named, 200, { data: [] });
    _named.achievements.award("night  owl");
    gm48_check(string_pos("game-achievements/bbbbbbbb-bbbb-4ccc-8ddd-eeeeeeeeeeee/award", gm48_test_last_sent().url) > 0, "a signed-in award by name goes to the UUID");
    gm48_test_reply(_named, 201, { message: "ok" });
    _named.leaderboards.submit("fastest  RUN", 5);
    gm48_check(string_pos("leaderboards/3/scores", gm48_test_last_sent().url) > 0, "a signed-in score by name goes to the board's ID");
    _named.dispose();

    // A leaderboard asked for by name before the catalog waits, briefly.
    var _wait = gm48_test_client(_modules);
    _wait.ui._now = function() { return global.gm48_fake_time; };
    _wait.start();
    _wait.ui.show_leaderboard("Fastest run");
    gm48_check(_wait.ui.panel == "none", "a board by name waits for the catalog");
    gm48_test_reply(_wait, 200, gm48_test_catalog_reply());
    gm48_check(_wait.ui.panel == "leaderboard" && _wait.ui.board_id == 3, "it opens when the catalog arrives within 5 s");
    _wait.dispose();

    _wait = gm48_test_client(_modules);
    _wait.ui._now = function() { return global.gm48_fake_time; };
    _wait.start();
    _wait.ui.show_leaderboard("Fastest run");
    global.gm48_fake_time += 5001;
    gm48_test_reply(_wait, 200, gm48_test_catalog_reply());
    gm48_check(_wait.ui.panel == "none", "it does not open after 5 s");
    _wait.dispose();

    _wait = gm48_test_client(_modules);
    _wait.ui._now = function() { return global.gm48_fake_time; };
    _wait.start();
    _wait.ui.show_leaderboard("Nowhere");
    _wait.ui.show_leaderboard("Fastest run");
    gm48_test_reply(_wait, 200, gm48_test_catalog_reply());
    gm48_check(_wait.ui.panel == "leaderboard" && _wait.ui.board_id == 3 && array_length(_wait.problems) == 0, "a newer call replaces the waiting one");
    _wait.dispose();

    _wait = gm48_test_client(_modules);
    _wait.ui._now = function() { return global.gm48_fake_time; };
    _wait.start();
    _wait.ui.show_leaderboard("Fastest run");
    _wait.ui.open_sign_in();
    _wait.ui.close();
    gm48_test_reply(_wait, 200, gm48_test_catalog_reply());
    gm48_check(_wait.ui.panel == "none", "opening another panel clears the waiting board");
    _wait.dispose();
}
