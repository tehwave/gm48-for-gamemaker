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

/// The last problem said, or "".
function gm48_test_last_problem() {
    var _problems = global.gm48.problems;
    return array_length(_problems) > 0 ? _problems[array_length(_problems) - 1].text : "";
}

/// Checks for the gm48_ multiplayer functions.
function gm48_test_api_multiplayer() {
    var _saved = variable_global_exists("gm48") ? global.gm48 : undefined;
    global.gm48 = gm48_test_ui_client(); // signed out, multiplayer off
    global.gm48._log = function(_line) {};
    gm48_check(!gm48_host() && global.gm48.problems[array_length(global.gm48.problems) - 1].key == "module:multiplayer", "multiplayer off is said");
    gm48_check(gm48_test_last_problem() == "gm48_host needs multiplayer: set modules.multiplayer to true in gm48_game.", "the module sentence names gm48_host");
    var _said = array_length(global.gm48.problems);
    gm48_check(!gm48_join("K7PQ2M") && array_length(global.gm48.problems) == _said, "multiplayer off is said once, not once per function");
    gm48_check(is_undefined(gm48_match()) && !gm48_send({ a: 1 }) && !gm48_find_matches() && !gm48_leave(), "every function is safe with multiplayer off");

    global.gm48 = gm48_test_client({ leaderboards: false, achievements: false, multiplayer: true });
    global.gm48._log = function(_line) {};
    gm48_check(gm48_host({ max_players: 2 }) && global.gm48.ui.panel == "sign_in", "hosting signed out opens sign-in");
    gm48_test_reply(global.gm48, 200, gm48_test_code_reply());
    gm48_test_reply_after_poll(global.gm48, 5000, { token_type: "Bearer", access_token: "a", refresh_token: "r", expires_in: 3600 });
    gm48_test_reply(global.gm48, 200, { data: { id: 7, name: "Ada", avatar_asset: "" } });
    var _body = json_parse(gm48_test_last_sent().body);
    gm48_check(string_pos("/sessions", gm48_test_last_sent().url) > 0 && _body.max_players == 2 && _body.visibility == "private", "it hosts once signed in, private by default");
    gm48_check(_body.topology == GM48_TOPOLOGY_HOST, "a host match by default");
    gm48_check(!gm48_join(42), "gm48_join refuses what isn't a code or a match");
    gm48_check(gm48_test_last_problem() == "gm48_join takes the six-character code or a match from gm48_find_matches.", "the refusal says what gm48_join takes");
    gm48_check(!gm48_start_match(), "start needs a match you host");

    // Public matches, and the rest of the options.
    var _client = gm48_test_multiplayer_client();
    _client._log = function(_line) {};
    global.gm48 = _client;
    gm48_check(gm48_host({ public: true, topology: GM48_TOPOLOGY_MESH, metadata: { mode: "duel" } }), "hosting signed in starts at once");
    _body = json_parse(gm48_test_last_sent().body);
    gm48_check(_body.visibility == "public" && _body.topology == GM48_TOPOLOGY_MESH && _body.metadata.mode == "duel" && _body.max_players == 4, "public, topology and metadata pass on, four players by default");
    gm48_check(gm48_match().state == GM48_MATCH_JOINING && gm48_match().host, "gm48_match is the match being hosted");

    // A player: joining by code or by a match, and host-only calls.
    _client = gm48_test_multiplayer_client();
    _client._log = function(_line) {};
    global.gm48 = _client;
    gm48_check(gm48_join("k7pq2m") && json_parse(gm48_test_last_sent().body).join_code == "K7PQ2M", "gm48_join takes a code");
    _client = gm48_test_multiplayer_client();
    _client._log = function(_line) {};
    global.gm48 = _client;
    gm48_check(gm48_join({ id: "abc", host_name: "Ada", players: 1, max_players: 4, metadata: {} }) && string_pos("/sessions/abc/join", gm48_test_last_sent().url) > 0, "gm48_join takes a match from gm48_find_matches");
    gm48_check(!gm48_join({ name: "no id" }) && gm48_test_last_problem() == "gm48_join takes the six-character code or a match from gm48_find_matches.", "a struct without an id is refused");
    gm48_test_reply(_client, 200, gm48_test_session_reply(1));
    _client.multiplayer.relay.state = "welcomed";
    _client.multiplayer.relay.slot = 1;
    _client.multiplayer._state = GM48_MATCH_LOBBY;
    gm48_check(!gm48_start_match() && gm48_test_last_problem() == "gm48_start_match is for the host only.", "a player can't start the match");
    gm48_check(!gm48_kick(2) && gm48_test_last_problem() == "gm48_kick is for the host only.", "a player can't kick");
    gm48_check(!gm48_match_results([]) && gm48_test_last_problem() == "gm48_match_results is for the host only.", "a player can't store results");
    gm48_check(gm48_leave() && is_undefined(gm48_match()), "gm48_leave leaves");
    gm48_check(!gm48_leave(), "leaving twice does nothing");

    // Signed out without screens.
    _client = gm48_test_client({ leaderboards: false, achievements: false, multiplayer: true });
    _client._log = function(_line) {};
    _client.ui = undefined;
    global.gm48 = _client;
    gm48_check(!gm48_host() && gm48_test_last_problem() == "Sign the player in first (gm48_sign_in).", "without screens, signed out is said");
    gm48_check(!gm48_join("K7PQ2M"), "joining signed out without screens is refused too");

    // Closing sign-in signed out drops the match with a failed event.
    _client = gm48_test_client({ leaderboards: false, achievements: false, multiplayer: true });
    _client._log = function(_line) {};
    global.gm48 = _client;
    var _failed = [];
    gm48_on(GM48_EVENT_FAILED, method({ failed: _failed }, function(_e) { array_push(failed, _e); }));
    gm48_check(gm48_join("K7PQ2M") && _client.ui.panel == "sign_in", "joining signed out opens sign-in");
    _client.ui.close();
    gm48_check(array_length(_failed) == 1 && _failed[0].feature == "multiplayer" && _failed[0].reason == "Sign in to play online.", "closing sign-in says sign in to play online");
    gm48_test_sign_in(_client);
    gm48_check(is_undefined(gm48_match()), "a dropped join does not come back after a later sign-in");
    global.gm48 = _saved;
}
