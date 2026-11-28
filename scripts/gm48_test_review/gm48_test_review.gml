/// Checks from the final review: calls made every Step, failed events and what the player sees.

/// How many requests went to a URL that contains _part.
function gm48_test_sent_to(_part) {
    var _n = 0;
    for (var _i = 0; _i < array_length(global.gm48_sent); ++_i) if (string_pos(_part, global.gm48_sent[_i].url) > 0) _n += 1;
    return _n;
}

/// How many requests to a path that contains _part a client has made: the ones sent (its one
/// in flight among them) plus the ones still waiting in its queue behind that one.
function gm48_test_requests_to(_client, _part) {
    var _n = gm48_test_sent_to(_part);
    for (var _i = 0; _i < array_length(_client._queue); ++_i) if (string_pos(_part, _client._queue[_i].path) > 0) _n += 1;
    return _n;
}

/// Call gm48_sign_in and Step the client 30 times, answering every request with _status.
/// @return {Bool} True when a call started sign-in or the sign-in screen opened again.
function gm48_test_sign_in_every_step(_client, _status) {
    var _started = false;
    repeat (30) {
        if (gm48_sign_in()) _started = true;
        _client.step();
        if (!is_undefined(_client._active)) gm48_test_reply(_client, _status, {});
    }
    return _started;
}

function gm48_test_review() {
    var _saved = variable_global_exists("gm48") ? global.gm48 : undefined;
    var _first = "aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee";

    // 1. The same score every Step for a minute is sent once; the window slides with the calls.
    var _c = gm48_test_client_with_catalog({ leaderboards: true, achievements: false, multiplayer: false });
    gm48_test_sign_in(_c);
    repeat (3600) {
        _c.leaderboards.submit(3, 1500);
        global.gm48_fake_time += 17;
    }
    // Count the queue too: requests go one at a time, so repeats would wait there, unsent.
    gm48_check(gm48_test_requests_to(_c, "/scores") == 1, "the same score every Step for a minute is sent once");
    gm48_test_reply(_c, 200, { data: { id: 1 } });
    _c._active = undefined; // the page reload after it isn't part of this check
    _c._queue = [];
    _c.leaderboards.submit(3, 1400);
    gm48_check(gm48_test_sent_to("/scores") == 2 && gm48_test_requests_to(_c, "/scores") == 2, "a new value is sent at once");
    _c.sign_out();
    gm48_check(is_undefined(_c.leaderboards.board(3).last_value) && _c.leaderboards.board(3).last_at == 0, "signing out forgets the last score sent");

    // 2. A board the player closed isn't reopened by a call every Step.
    _c = gm48_test_ui_client();
    _c.ui.show_leaderboard(3);
    gm48_test_ui_press(_c, "back");
    gm48_check(_c.ui.panel == "none", "back closes the board");
    var _reopened = false;
    repeat (30) {
        _c.ui.show_leaderboard(3);
        _c.ui.step();
        if (_c.ui.panel != "none") _reopened = true;
    }
    gm48_check(!_reopened && !_c.ui.show_leaderboard(3), "showing the closed board every Step leaves it closed");
    _c.ui.step();
    _c.ui.step();
    gm48_check(_c.ui.show_leaderboard(3) && _c.ui.panel == "leaderboard", "after a Step without the call, the board opens again");

    // 3. A module turned on since the last sign-in: the sign-in screen says why, until sign-in.
    var _later = gm48_test_client({ leaderboards: true, achievements: true, multiplayer: false });
    _later._log = function(_line) {};
    _later._is_browser = function() { return false; };
    _later._load_tokens = function() { return { access_token: "a", refresh_token: "r", expires_at: 0, user_id: 7, name: "Ada", scopes: "me achievements" }; };
    _later._delete_tokens = function() {};
    global.gm48_test_written = undefined;
    _later._write_auth = function(_values) { global.gm48_test_written = _values; };
    _later.start();
    gm48_test_reply(_later, 200, gm48_test_catalog_reply());
    var _note = "This game now has leaderboards. Sign in again to keep your scores.";
    gm48_check(_later.sign_in_note == _note && gm48_ui_sign_in_line(_later) == _note, "the sign-in screen says a module was turned on");
    _later.achievements.award("First Flight");
    gm48_check(array_length(_later.ui.toasts) == 1 && _later.ui.toasts[0].strip, "the first held award offers sign-in on its strip");
    _later.ui.open_sign_in();
    gm48_check(_later.phase == "requesting_code" && gm48_ui_sign_in_line(_later) == _note, "the note stays while sign-in is under way");
    gm48_test_reply(_later, 200, gm48_test_code_reply());
    gm48_check(gm48_ui_sign_in_line(_later) == _note, "the note stays while the player enters the code");
    gm48_test_reply_after_poll(_later, 5000, { token_type: "Bearer", access_token: "a2", refresh_token: "r2", expires_in: 3600 });
    gm48_test_reply(_later, 200, { data: { id: 7, name: "Ada", avatar_asset: "" } });
    gm48_check(_later.ready && _later.sign_in_note == "", "signing in clears the note");
    // 3b. A failure while the note shows: the note stays first, and the failure shows under it.
    var _offline = gm48_test_ui_client();
    _offline.sign_in_note = _note;
    _offline.ui.open_sign_in();
    gm48_test_reply(_offline, 0, "");
    var _status = gm48_ui_sign_in_status(_offline);
    gm48_check(gm48_ui_sign_in_line(_offline) == _note && _status.failed && _status.text == "Could not reach gm48.net. Check your connection and try again.", "a failure on the sign-in screen keeps the note and shows the failure under it");
    _offline.sign_in_note = "";
    gm48_check(gm48_ui_sign_in_line(_offline) == "Sign in with your gm48.net account. Your game stays open while you do." && gm48_ui_sign_in_status(_offline).failed, "without a note, the invitation stays and the failure still shows");
    gm48_check(is_struct(global.gm48_test_written) && global.gm48_test_written.scopes == "me leaderboards achievements" && global.gm48_test_written.access_token == "a2", "the saved sign-in records its scopes");

    // 4 and 15. Failed awards and scores are failed events, in words for players.
    var _failed = [];
    var _hear = method({ failed: _failed }, function(_e) { array_push(failed, _e); });
    _c = gm48_test_client_with_catalog({ leaderboards: false, achievements: true, multiplayer: false });
    gm48_test_sign_in(_c);
    gm48_test_reply(_c, 200, { data: [] });
    _c.on(GM48_EVENT_FAILED, _hear);
    _c.achievements.award("First Flight");
    gm48_test_reply(_c, 404, {});
    gm48_check(array_length(_failed) == 1 && _failed[0].feature == "achievements" && _failed[0].id == _first && _failed[0].reason == "That achievement no longer exists on gm48.net.", "a failed award is a failed event");
    _c = gm48_test_client_with_catalog({ leaderboards: true, achievements: false, multiplayer: false });
    gm48_test_sign_in(_c);
    _c.on(GM48_EVENT_FAILED, _hear);
    _c.leaderboards.submit(3, 5);
    gm48_test_reply(_c, 404, {});
    gm48_check(array_length(_failed) == 2 && _failed[1].feature == "leaderboards" && _failed[1].id == 3 && _failed[1].reason == "That leaderboard doesn't exist on gm48.net.", "a failed score is a failed event, in words for players");

    // 4b. A refused award or multiplayer call: the developer hears what to fix, the player a plain sentence.
    var _refused = [];
    var _hear_refused = method({ refused: _refused }, function(_e) { array_push(refused, _e); });
    _c = gm48_test_client_with_catalog({ leaderboards: false, achievements: true, multiplayer: false });
    _c._log = function(_line) {};
    gm48_test_sign_in(_c);
    gm48_test_reply(_c, 200, { data: [] });
    _c.on(GM48_EVENT_FAILED, _hear_refused);
    _c.achievements.award("First Flight");
    gm48_test_reply(_c, 403, { message: "Invalid scope(s) provided." });
    gm48_check(array_length(_refused) == 2 && _refused[0].feature == "setup" && _refused[0].reason == "gm48.net refused an award. Check that modules.achievements is true in gm48_game and that the achievement belongs to this game.", "a refused award tells the developer what to fix");
    gm48_check(_refused[1].feature == "achievements" && _refused[1].id == _first && _refused[1].reason == "gm48.net couldn't save this achievement.", "and tells the player plainly");
    _c = gm48_test_multiplayer_client();
    _c._log = function(_line) {};
    _refused = [];
    _c.on(GM48_EVENT_FAILED, method({ refused: _refused }, function(_e) { array_push(refused, _e); }));
    _c.multiplayer.host({});
    gm48_test_reply(_c, 403, { message: "Invalid scope(s) provided." });
    gm48_check(array_length(_refused) == 2 && _refused[0].feature == "setup" && _refused[0].reason == "gm48.net refused a multiplayer call. Check that modules.multiplayer is true in gm48_game and that its Game ID and Client ID come from this game's page on gm48.net.", "a refused multiplayer call tells the developer what to fix");
    gm48_check(_refused[1].feature == "multiplayer" && _refused[1].reason == "Online play isn't available for this game right now." && _c.multiplayer.message == _refused[1].reason, "and tells the player plainly");

    // 5. gm48_on wants a function, not what it returns.
    _c = gm48_test_client();
    _c._log = function(_line) {};
    gm48_check(_c.on(GM48_EVENT_EARNED, undefined) == -1 && _c.problems[array_length(_c.problems) - 1].text == "gm48_on needs a function: pass on_earned, not on_earned().", "gm48_on with what a call returned is said");
    gm48_check(_c.on(GM48_EVENT_SCORED, "on_scored") == -1 && array_length(_c._listeners) == 0, "a string is not a listener");
    gm48_check(_c.on(GM48_EVENT_SCORED, gm48_test_smoke) > 0 && _c.on(GM48_EVENT_SCORED, function(_e) {}) > 0, "a script function and a method are listeners");

    // 6. A refused seat or an ended match isn't asked for again by a call every Step.
    _c = gm48_test_multiplayer_client();
    _c._log = function(_line) {};
    global.gm48 = _c;
    _failed = [];
    _c.on(GM48_EVENT_FAILED, method({ failed: _failed }, function(_e) { array_push(failed, _e); }));
    var _joins = gm48_test_sent_to("/sessions/join");
    gm48_join("BADBAD");
    gm48_test_reply(_c, 404, { message: "No session has that join code." });
    repeat (60) {
        gm48_join("BADBAD");
        _c.step();
    }
    gm48_check(gm48_test_sent_to("/sessions/join") == _joins + 1 && array_length(_failed) == 1, "a bad code joined every Step is one request and one failed event");
    _c.step();
    _c.step();
    gm48_check(gm48_join("BADBAD") && gm48_test_sent_to("/sessions/join") == _joins + 2, "after a Step without the call, it asks again");
    gm48_test_reply(_c, 404, { message: "No session has that join code." });

    _c = gm48_test_multiplayer_client();
    _c._log = function(_line) {};
    global.gm48 = _c;
    var _ended = [];
    _c.on(GM48_EVENT_MATCH_ENDED, method({ ended: _ended }, function(_e) { array_push(ended, _e); }));
    gm48_join("K7PQ2M");
    gm48_test_reply(_c, 200, gm48_test_session_reply(1));
    _c.multiplayer.relay.slot = 1;
    array_push(_c.multiplayer.relay._events, { type: "welcome" });
    _c.step();
    gm48_check(gm48_match().state == GM48_MATCH_LOBBY, "the player is in the lobby");
    array_push(_c.multiplayer.relay._events, { type: "leave", slot: 1, reason: "kicked" }, { type: "closed", code: 0, message: "", welcomed: true });
    gm48_join("K7PQ2M");
    _c.step();
    gm48_check(array_length(_ended) == 1 && _ended[0].reason == GM48_REASON_KICKED, "the kick ends the match");
    gm48_test_reply(_c, 204, "");
    _joins = gm48_test_sent_to("/sessions/join");
    repeat (60) {
        gm48_join("K7PQ2M");
        _c.step();
    }
    gm48_check(gm48_test_sent_to("/sessions/join") == _joins && is_undefined(gm48_match()), "after a kick, joining every Step doesn't rejoin");

    // 7. gm48_off never creates the client.
    global.gm48 = undefined;
    gm48_check(!gm48_off(1) && !instance_exists(obj_gm48), "gm48_off without a client is false and creates nothing");

    // 8. gm48_sign_in every Step doesn't start sign-in over.
    _c = gm48_test_ui_client();
    global.gm48 = _c;
    var _codes = gm48_test_sent_to("/oauth/device/code");
    gm48_check(gm48_sign_in() && _c.ui.panel == "sign_in" && gm48_test_sent_to("/oauth/device/code") == _codes + 1, "gm48_sign_in opens sign-in");
    var _again = false;
    repeat (10) _again = _again || gm48_sign_in();
    gm48_check(!_again && gm48_test_sent_to("/oauth/device/code") == _codes + 1, "gm48_sign_in again while it asks for a code does nothing");
    gm48_test_reply(_c, 200, gm48_test_code_reply());
    gm48_check(!gm48_sign_in() && _c.code.user_code == "BCDFGHJK" && _c.phase == "waiting", "gm48_sign_in while the player enters the code keeps the code");
    gm48_test_ui_press(_c, "back");
    gm48_check(_c.ui.panel == "none" && _c.phase == "signed_out", "back closes sign-in");
    gm48_check(!gm48_test_sign_in_every_step(_c, 200) && _c.ui.panel == "none" && gm48_test_sent_to("/oauth/device/code") == _codes + 1, "gm48_sign_in every Step leaves the closed sign-in screen closed");
    _c.step();
    _c.step();
    gm48_check(gm48_sign_in() && _c.ui.panel == "sign_in" && gm48_test_sent_to("/oauth/device/code") == _codes + 2, "after a Step without the call, gm48_sign_in opens it again");

    // 8b. After a failed code request, gm48_sign_in every Step doesn't ask gm48.net again.
    _c = gm48_test_ui_client();
    global.gm48 = _c;
    _codes = gm48_test_sent_to("/oauth/device/code");
    gm48_sign_in();
    gm48_test_reply(_c, 500, {});
    gm48_check(_c.phase == "signed_out" && _c.ui.panel == "sign_in" && gm48_ui_sign_in_status(_c).failed, "a failed code request says so on the sign-in screen");
    gm48_check(!gm48_test_sign_in_every_step(_c, 500) && gm48_test_sent_to("/oauth/device/code") == _codes + 1, "gm48_sign_in every Step after a failed code request asks once");
    _c.step();
    _c.step();
    gm48_check(gm48_sign_in() && gm48_test_sent_to("/oauth/device/code") == _codes + 2, "after a Step without the call, gm48_sign_in asks again");
    _c = gm48_test_client({ leaderboards: true, achievements: false, multiplayer: false });
    _c.ui = undefined; // with the screens off, gm48_sign_in asks gm48.net itself
    global.gm48 = _c;
    _codes = gm48_test_sent_to("/oauth/device/code");
    gm48_check(gm48_sign_in(), "gm48_sign_in without the screens asks for a code");
    gm48_test_reply(_c, 0, "");
    gm48_check(!gm48_test_sign_in_every_step(_c, 0) && gm48_test_sent_to("/oauth/device/code") == _codes + 1, "and every Step after it fails, asks once");
    _c.step();
    _c.step();
    gm48_check(gm48_sign_in() && gm48_test_sent_to("/oauth/device/code") == _codes + 2, "and asks again after a Step without the call");

    // 9. A different call while one waits says what it waits for.
    _c = gm48_test_client({ leaderboards: false, achievements: false, multiplayer: true });
    _c._log = function(_line) {};
    global.gm48 = _c;
    gm48_host();
    gm48_check(!gm48_join("ABCDEF") && gm48_test_last_problem() == "gm48_join: waiting for the player to sign in for the last call. Call gm48_leave to cancel it.", "a different call while sign-in is pending says it waits for sign-in");
    _c = gm48_test_multiplayer_client();
    _c._log = function(_line) {};
    global.gm48 = _c;
    gm48_join("K7PQ2M");
    gm48_leave();
    gm48_join("ABCDEF");
    gm48_check(!gm48_host() && gm48_test_last_problem() == "gm48_host: the last call waits for the match you left to close. Call gm48_leave to cancel it.", "a different call while one waits for a left match says so");

    // 12. A held score that isn't better says nothing.
    _c = gm48_test_client_with_catalog({ leaderboards: true, achievements: false, multiplayer: false });
    var _scored = [];
    _c.on(GM48_EVENT_SCORED, method({ scored: _scored }, function(_e) { array_push(scored, _e); }));
    _c.leaderboards.submit(3, "00:59");
    _c.leaderboards.submit(3, "01:10");
    gm48_check(array_length(_scored) == 1, "a worse held time is not announced");
    _c.leaderboards.submit(3, "00:40");
    gm48_check(array_length(_scored) == 2 && _scored[1].value == "00:40" && _scored[1].held, "a better held time is announced");

    // 13. A held award the player already had is still said as landed, without a second toast.
    _c = gm48_test_ui_client();
    var _earned = [];
    _c.on(GM48_EVENT_EARNED, method({ earned: _earned }, function(_e) { array_push(earned, _e); }));
    _c.achievements.award("First Flight");
    gm48_test_sign_in(_c);
    gm48_test_reply(_c, 200, { data: [] });
    gm48_test_reply(_c, 409, { message: "Already earned." });
    gm48_check(array_length(_earned) == 2 && !_earned[1].held && _earned[1].from_hold && _earned[1].uuid == _first, "a held award answered 409 is said with held false");
    gm48_check(array_length(_c.ui.toasts) == 1, "and shows no second toast");

    // 14. gm48_send_bytes wants a size the buffer holds.
    _c = gm48_test_multiplayer_client();
    _c._log = function(_line) {};
    global.gm48 = _c;
    var _buffer = buffer_create(4, buffer_fixed, 1);
    gm48_check(!gm48_send_bytes(_buffer, 0) && gm48_test_last_problem() == "gm48_send_bytes takes a buffer that exists and how many of its bytes to send: more than 0 and no more than the buffer holds.", "a size of 0 is refused");
    _c.problems = []; // each problem is said once: forget size 0's, so size 5 has to say its own
    gm48_check(!gm48_send_bytes(_buffer, 5) && array_length(_c.problems) == 1 && gm48_test_last_problem() == "gm48_send_bytes takes a buffer that exists and how many of its bytes to send: more than 0 and no more than the buffer holds.", "a size past the buffer's end is refused");
    buffer_delete(_buffer);

    global.gm48 = _saved;
}
