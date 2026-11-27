/// Checks for awards and scores made while signed out: held, then sent after sign-in.
function gm48_test_held() {
    var _first = "aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee";
    var _second = "bbbbbbbb-bbbb-4ccc-8ddd-eeeeeeeeeeee";
    var _unknown = "cccccccc-bbbb-4ccc-8ddd-eeeeeeeeeeee";
    var _sent;
    var _modules = { leaderboards: true, achievements: true, multiplayer: false };

    // Before the catalog loads nothing can be checked, so nothing is held.
    var _client = gm48_test_client(_modules);
    gm48_check(!_client.achievements.award(_first) && array_length(_client.achievements.held()) == 0, "an award before the catalog loads is not held");
    gm48_check(!_client.leaderboards.submit(3, 100) && array_length(_client.leaderboards.held()) == 0, "a score before the catalog loads is not held");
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
}
