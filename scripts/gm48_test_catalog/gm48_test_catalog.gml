/// A catalog reply as gm48.net sends it: two achievements and one lower-is-better board.
function gm48_test_catalog_reply() {
    return { data: {
        id: 12, name: "Lantern Drift",
        achievements: [
            { uuid: "aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee", name: "First Flight", description: "Drift across the first valley", icons: { large: "https://gm48.test/l1.png", small: "https://gm48.test/s1.png" } },
            { uuid: "bbbbbbbb-bbbb-4ccc-8ddd-eeeeeeeeeeee", name: "Night Owl", description: "Light every lantern before dawn", icons: { large: "https://gm48.test/l2.png", small: "https://gm48.test/s2.png" } },
        ],
        leaderboards: [{ id: 3, name: "Fastest run", is_sorting_descending: false }],
    } };
}

/// A test client that has loaded the catalog, still signed out.
function gm48_test_client_with_catalog(_modules = undefined) {
    var _client = gm48_test_client(_modules);
    _client.load_catalog();
    gm48_test_reply(_client, 200, gm48_test_catalog_reply());
    return _client;
}

/// Checks for the public catalog loaded before sign-in.
function gm48_test_catalog() {
    var _client = gm48_test_client({ leaderboards: true, achievements: true, multiplayer: false });
    _client.start();
    var _sent = gm48_test_last_sent();
    gm48_check(_sent.url == "https://gm48.test/api/v4/games/12" && _sent.method == "GET", "start loads the catalog without signing in (got " + _sent.url + ")");
    gm48_check(!variable_struct_exists(_sent.headers, "Authorization"), "the catalog request carries no Authorization header");
    gm48_check(!_client.catalog.loaded && !_client.catalog.failed, "the catalog is loading");

    gm48_test_reply(_client, 200, gm48_test_catalog_reply());
    gm48_check(_client.catalog.loaded && _client.catalog.name == "Lantern Drift", "the catalog fills the game's name");
    var _achievement = _client.find_achievement("aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee");
    gm48_check(is_struct(_achievement) && _achievement.name == "First Flight" && _achievement.icon_url == "https://gm48.test/l1.png", "find_achievement reads the catalog");
    var _board = _client.find_leaderboard(3);
    gm48_check(is_struct(_board) && _board.name == "Fastest run" && _board.descending == false, "find_leaderboard reads the sort direction");
    gm48_check(is_undefined(_client.find_leaderboard(99)) && is_undefined(_client.find_achievement("nope")), "unknown ids are undefined");
    gm48_check(array_length(_client.achievements.items) == 2 && _client.achievements.items[0].name == "First Flight" && !_client.achievements.items[0].earned, "achievement items come from the catalog");
    _client.dispose();

    // A failed catalog never throws.
    _client = gm48_test_client();
    _client.load_catalog();
    gm48_test_reply(_client, 404, "");
    gm48_check(_client.catalog.failed && !_client.catalog.loaded, "a 404 marks the catalog failed");
    gm48_check(_client.last_error == "Could not load this game from gm48.net.", "a failed catalog explains itself");
    gm48_check(is_undefined(_client.find_achievement("aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee")), "nothing is found in a failed catalog");
    _client.dispose();

    // Signed-in requests still carry the player's token; the catalog survives signing out.
    _client = gm48_test_client_with_catalog({ leaderboards: false, achievements: true, multiplayer: false });
    gm48_test_sign_in(_client);
    gm48_check(gm48_test_last_sent().url == "https://gm48.test/api/v4/games/12/achievements/me", "sign-in loads only the player's achievements");
    gm48_check(gm48_test_last_sent().headers[$ "Authorization"] == "Bearer access-1", "signed-in requests carry the bearer");
    gm48_test_reply(_client, 200, { data: [] });
    _client.sign_out();
    gm48_check(_client.catalog.loaded && array_length(_client.achievements.items) == 2, "signing out keeps the catalog");
    _client.dispose();

    // A catalog reply that lands after a sign-out is still used.
    _client = gm48_test_client();
    _client.load_catalog();
    _client._clear_session();
    gm48_test_reply(_client, 200, gm48_test_catalog_reply());
    gm48_check(_client.catalog.loaded, "a public reply is not dropped by a session change");
    _client.dispose();

    // A catalog that failed at boot loads again, signed in, once the player signs in.
    _client = gm48_test_client({ leaderboards: false, achievements: true, multiplayer: false });
    _client.load_catalog();
    gm48_test_reply(_client, 0, "");
    gm48_check(_client.catalog.failed, "an offline boot fails the catalog");
    gm48_test_sign_in(_client);
    var _catalog_sent = undefined;
    for (var _i = 0; _i < array_length(global.gm48_sent); ++_i) if (global.gm48_sent[_i].url == "https://gm48.test/api/v4/games/12") _catalog_sent = global.gm48_sent[_i];
    gm48_check(gm48_test_last_sent().url == "https://gm48.test/api/v4/games/12" && gm48_test_last_sent().headers[$ "Authorization"] == "Bearer access-1", "signing in loads a failed catalog again, with the player's token");
    gm48_check(!_client.achievements.award("aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee") && _client.last_error == "Achievements are still loading from gm48.net.", "an award before the catalog says why it waits");
    gm48_test_reply(_client, 200, gm48_test_catalog_reply());
    gm48_check(_client.catalog.loaded && !_client.catalog.failed, "the catalog loads after sign-in");
    gm48_test_reply(_client, 200, { data: [] });
    gm48_check(_client.achievements.award("aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee"), "achievements work once it loads");
    _client.dispose();

    // retry() loads a failed catalog again too.
    _client = gm48_test_client();
    _client.load_catalog();
    gm48_test_reply(_client, 500, "");
    var _count = array_length(global.gm48_sent);
    _client.retry();
    gm48_check(array_length(global.gm48_sent) > _count && gm48_test_last_sent().url == "https://gm48.test/api/v4/games/12", "retry loads a failed catalog");
    _client.dispose();
}
