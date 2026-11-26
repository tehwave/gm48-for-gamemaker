/// Checks for the achievements module, ported from the gm48.net achievements client.
function gm48_test_achievements() {
    var _uuid = "aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee";
    var _client = gm48_test_client({ leaderboards: false, achievements: true, multiplayer: false });
    var _achievements = _client.achievements;
    gm48_check(is_struct(_achievements), "the achievements module exists when turned on");
    gm48_check(!_achievements.award(_uuid) && !_achievements.earned(_uuid), "signed-out calls cannot award");

    // Signing in loads the catalog, then the player's achievements.
    gm48_test_sign_in(_client);
    var _sent = gm48_test_last_sent();
    gm48_check(_sent.url == "https://gm48.test/api/v4/games/12/achievements" && _sent.method == "GET", "sign-in loads the catalog");
    gm48_check(!variable_struct_exists(_sent.headers, "Game-Token"), "the catalog needs no Game-Token");
    gm48_check(!_achievements.award(_uuid) && !_achievements.failed(_uuid) && _client.last_error == "", "Step calls wait quietly for the catalog");
    gm48_test_reply(_client, 200, { data: [{ uuid: _uuid, name: "First Steps", description: "Move." }] });
    gm48_check(array_length(_achievements.items) == 1 && !_achievements.earned(_uuid), "catalog parsing");
    gm48_check(gm48_test_last_sent().url == "https://gm48.test/api/v4/games/12/achievements/me", "the player's achievements follow");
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

    // Rate limits pause retries. retry() reloads the catalog, then sends the award; the
    // player's achievements are queued behind the award.
    _achievements.retry();
    gm48_test_reply(_client, 200, { data: [{ uuid: _uuid, name: "First Steps", description: "Move." }] });
    gm48_test_reply(_client, 429, "{}");
    gm48_test_reply(_client, 200, { data: [] });
    gm48_check(_achievements.failed(_uuid) && _achievements._retry_after > global.gm48_fake_time, "429 starts a cooldown");
    _count = array_length(global.gm48_sent);
    _achievements.retry();
    gm48_check(array_length(global.gm48_sent) == _count, "retry waits out the cooldown");

    // The player's achievements reconcile a failure.
    global.gm48_fake_time += 11000;
    _achievements.retry();
    gm48_test_reply(_client, 200, { data: [{ uuid: _uuid, name: "First Steps", description: "Move." }] });
    gm48_test_reply(_client, 403, "{}");
    gm48_check(_achievements.failed(_uuid), "the retried award failed again");
    gm48_test_reply(_client, 200, { data: [{ uuid: _uuid, name: "First Steps", description: "Move." }] });
    gm48_check(_achievements.earned(_uuid) && !_achievements.failed(_uuid), "an owned achievement clears its failure");

    // Unknown achievements.
    var _unknown = "bbbbbbbb-bbbb-4ccc-8ddd-eeeeeeeeeeee";
    gm48_check(!_achievements.award(_unknown) && _achievements.failed(_unknown), "an unknown UUID fails without a request");
    gm48_check(string_pos("dashboard", _client.last_error) > 0, "an unknown UUID points at the dashboard");

    // Signing out clears local state; server awards stay on gm48.net.
    _client.sign_out();
    gm48_check(array_length(_achievements.items) == 0 && !_achievements.failed(_unknown) && !_achievements.earned(_uuid), "signing out clears local state");
    _client.dispose();
}
