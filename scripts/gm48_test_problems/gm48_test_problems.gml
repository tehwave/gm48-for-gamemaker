/// Checks that setup problems are said once, in plain words.
function gm48_test_problems() {
    var _client = gm48_test_client({ leaderboards: true, achievements: true, multiplayer: false });
    global.gm48_test_log = [];
    _client._log = function(_line) { array_push(global.gm48_test_log, _line); };
    var _heard = [];
    _client.on(GM48_EVENT_FAILED, method({ heard: _heard }, function(_e) { array_push(heard, _e.id); }));
    _client.start();
    gm48_test_reply(_client, 404, "{}");
    gm48_check(array_length(global.gm48_test_log) == 1 && global.gm48_test_log[0] == "[gm48] Game ID 12 isn't on gm48.net. Copy the setup code again from your game's dashboard on gm48.net, under gm48.net in your game.", "a missing game says which Game ID and what to do");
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

    // A saved sign-in that covers every enabled module is restored.
    var _same = gm48_test_client({ leaderboards: true, achievements: true, multiplayer: false });
    _same._is_browser = function() { return false; };
    _same._load_tokens = function() { return { access_token: "a", refresh_token: "r", expires_at: 0, user_id: 7, name: "Ada", scopes: "me leaderboards achievements" }; };
    _same.start();
    gm48_test_reply(_same, 200, gm48_test_catalog_reply());
    gm48_check(_same.phase == "loading_profile" && gm48_test_last_sent().url == "https://gm48.test/api/v4/user/me", "a sign-in covering every enabled module is restored");

    // The ids and offline sentences.
    var _noids = gm48_test_client();
    _noids.config.client_id = "";
    global.gm48_test_log = [];
    _noids._log = function(_line) { array_push(global.gm48_test_log, _line); };
    _noids.start();
    gm48_check(global.gm48_test_log[0] == "[gm48] gm48_game has no Game ID or Client ID. Copy the setup code again from your game's dashboard on gm48.net, under gm48.net in your game.", "missing ids are said in plain words");
    var _off = gm48_test_client();
    global.gm48_test_log = [];
    _off._log = function(_line) { array_push(global.gm48_test_log, _line); };
    _off.start();
    gm48_test_reply(_off, 0, "");
    gm48_check(global.gm48_test_log[0] == "[gm48] Could not reach https://gm48.test. Your game keeps working, and gm48 tries again when the player signs in.", "an unreachable site is said in plain words");
}
