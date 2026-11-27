/// Checks for the achievements module. The achievements come from the public catalog;
/// signing in loads which ones the player has.
function gm48_test_achievements() {
    var _uuid = "aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee";
    var _client = gm48_test_client({ leaderboards: false, achievements: true, multiplayer: false });
    var _achievements = _client.achievements;
    gm48_check(is_struct(_achievements), "the achievements module exists when turned on");
    gm48_check(_achievements.award(_uuid) && !_achievements.earned(_uuid), "an award before the catalog waits, unearned");
    _client.load_catalog();
    gm48_test_reply(_client, 200, gm48_test_catalog_reply());
    gm48_check(array_length(_achievements.items) == 2 && _achievements.items[0].name == "First Flight" && !_achievements.earned(_uuid), "items come from the catalog");

    // Signing in loads the player's achievements.
    gm48_test_sign_in(_client);
    var _sent = gm48_test_last_sent();
    gm48_check(_sent.url == "https://gm48.test/api/v4/games/12/achievements/me" && _sent.method == "GET", "sign-in loads the player's achievements");
    gm48_check(!variable_struct_exists(_sent.headers, "Game-Token"), "it needs no Game-Token");
    gm48_test_reply(_client, 200, { data: [] });
    gm48_check(!_achievements.earned(_uuid), "unearned state");

    // Awarding.
    gm48_check(_achievements.award(_uuid) && _achievements.pending(_uuid), "award queues a request");
    _sent = gm48_test_last_sent();
    gm48_check(_sent.url == "https://gm48.test/api/v4/game-achievements/" + _uuid + "/award" && _sent.method == "POST", "award posts to the achievement");
    gm48_check(!variable_struct_exists(_sent.headers, "Game-Token"), "an award needs no Game-Token");
    var _count = array_length(global.gm48_sent);
    gm48_check(_achievements.award(_uuid) && array_length(global.gm48_sent) == _count, "a pending award is not sent twice");
    gm48_test_reply(_client, 201, { message: "Achievement awarded successfully." });
    gm48_check(_achievements.earned(_uuid) && !_achievements.pending(_uuid), "201 confirms the award");
    _count = array_length(global.gm48_sent);
    gm48_check(_achievements.award(_uuid) && array_length(global.gm48_sent) == _count, "an earned achievement is not sent again");

    // Already awarded counts as earned.
    _achievements.items[0].earned = false;
    _achievements.award(_uuid);
    gm48_test_reply(_client, 409, { message: "User already has this achievement." });
    gm48_check(_achievements.earned(_uuid), "409 is an earned achievement");

    // A failed award waits for a manual retry.
    _achievements.items[0].earned = false;
    _achievements.award(_uuid);
    gm48_test_reply(_client, 403, "{}");
    gm48_check(!_achievements.earned(_uuid) && _achievements.failed(_uuid), "a failed award is not confirmed");
    _count = array_length(global.gm48_sent);
    repeat (60) _achievements.award(_uuid);
    gm48_check(array_length(global.gm48_sent) == _count, "copied Step calls do not retry failures every frame");

    // Rate limits pause retries. retry() reloads the player's achievements, then sends the award.
    _achievements.retry();
    gm48_test_reply(_client, 200, { data: [] });
    gm48_test_reply(_client, 429, "{}");
    gm48_check(_achievements.failed(_uuid) && _achievements._retry_after > global.gm48_fake_time, "429 starts a cooldown");
    _count = array_length(global.gm48_sent);
    _achievements.retry();
    gm48_check(array_length(global.gm48_sent) == _count, "retry waits out the cooldown");

    // The player's achievements reconcile a failure.
    gm48_check(_achievements.refresh(), "refresh reloads the player's achievements");
    gm48_test_reply(_client, 200, { data: [{ uuid: _uuid }] });
    gm48_check(_achievements.earned(_uuid) && !_achievements.failed(_uuid), "an owned achievement clears its failure");

    // Unknown achievements.
    var _unknown = "cccccccc-bbbb-4ccc-8ddd-eeeeeeeeeeee";
    _count = array_length(global.gm48_sent);
    gm48_check(!_achievements.award(_unknown) && array_length(global.gm48_sent) == _count, "an unknown UUID fails without a request");
    gm48_check(array_length(_client.problems) >= 1 && string_pos("First Flight, Night Owl", _client.problems[array_length(_client.problems) - 1].text) > 0, "an unknown UUID is said with the real names");

    // Signing out forgets what the player earned; the catalog stays.
    _client.sign_out();
    gm48_check(array_length(_achievements.items) == 2 && !_achievements.failed(_unknown) && !_achievements.earned(_uuid), "signing out clears the player's state");
    _client.dispose();
}
