/// @description One step at a time, each with a time limit.
if (live.base_url == "") exit;
host.step();
peer.step();
if (!is_undefined(restored)) restored.step();

if (step == "passed" || string_pos("failed", step) == 1) exit;
var _limit = step == "approve" ? 180000 : 45000;
if (current_time - step_started > _limit) {
    fail(step == "kick_wait" ? "timed out (host heard the kick: " + string(host_saw_kick) + ", player heard it: " + string(peer_heard_kick) + ")" : "timed out");
    exit;
}

var _boards = host.leaderboards;
var _board = _boards.board(live.leaderboard_id);
switch (step) {
    case "catalog":
        host.load_catalog();
        step = "catalog_wait";
        break;

    case "catalog_wait":
        if (host.catalog.failed) {
            fail("catalog failed: " + host.last_error);
            exit;
        }
        if (host.catalog.loaded) {
            if (is_undefined(host.find_achievement(live.held_uuid)) || is_undefined(host.find_leaderboard(live.leaderboard_id))) {
                fail("the catalog is missing the test achievement or leaderboard");
                exit;
            }
            if (!host.achievements.award(live.held_uuid) || !host.leaderboards.submit(live.leaderboard_id, 777)) {
                fail("signed-out progress was not held");
                exit;
            }
            if (array_length(host.achievements.held()) != 1 || array_length(host.leaderboards.held()) != 1) {
                fail("held lists are wrong");
                exit;
            }
            advance("sign_in", "catalog loaded without a token; an award and a score were held while signed out");
        }
        break;

    case "sign_in":
        if (!host.sign_in() || !peer.sign_in()) {
            fail("sign_in refused");
            exit;
        }
        step = "approve";
        step_started = current_time;
        break;

    case "approve":
        if (!printed_codes && host.phase == "waiting" && peer.phase == "waiting") {
            printed_codes = true;
            show_debug_message("[GM48LIVE] code host " + host.code.user_code);
            show_debug_message("[GM48LIVE] code peer " + peer.code.user_code);
        }
        if (host.phase == "signed_out" || peer.phase == "signed_out") {
            fail("sign-in stopped");
            exit;
        }
        if (host.ready && peer.ready) {
            if (host.user.name != live.host_name) {
                fail("host profile name is " + host.user.name);
                exit;
            }
            advance("held_wait", "device sign-in for two players; profile " + host.user.name);
        }
        break;

    case "held_wait":
        if (host.achievements.earned(live.held_uuid) && array_length(host.leaderboards.held()) == 0 && !_board.sending && !_board.loading && is_undefined(host._active) && array_length(host._queue) == 0) {
            if (_board.failed) {
                fail("the held score was refused: " + _board.note);
                exit;
            }
            advance("score", "the held award and score landed after sign-in");
        } else if (host.achievements.failed(live.held_uuid)) {
            fail("the held award failed: " + host.last_error);
            exit;
        }
        break;

    case "score":
        _boards.submit(live.leaderboard_id, 1234, { check: "live" });
        step = "score_wait";
        break;

    case "score_wait":
        if (!_board.sending && !_board.loading) {
            if (_board.failed) {
                fail("score refused: " + _board.note);
                exit;
            }
            _boards.submit(live.leaderboard_id, 999999, undefined);
            advance("limit_wait", "score 1234 stored without a Game-Token");
        }
        break;

    case "limit_wait":
        if (!_board.sending) {
            if (!_board.failed || string_pos("limits", _board.note) == 0) {
                fail("a score over the highest score was not refused (note: " + _board.note + ")");
                exit;
            }
            _boards.load_page(live.leaderboard_id, "me");
            advance("load_wait", "score over the limit refused: " + _board.note);
        }
        break;

    case "load_wait":
        if (!_board.loading && is_undefined(host._active)) {
            if (!is_struct(_board.you) || string(_board.you.value) != "1234" || is_undefined(_board.rank)) {
                fail("the player's best is not on the leaderboard page (" + string(_board.you) + ")");
                exit;
            }
            advance("award", "the board opens on the player's page: best 1234, rank " + string(_board.rank));
        }
        break;

    case "award":
        if (array_length(host.achievements.items) > 0) {
            host.achievements.award(live.achievement_uuid);
            step = "award_wait";
        }
        break;

    case "award_wait":
        if (host.achievements.earned(live.achievement_uuid)) {
            advance("host", "achievement awarded without a Game-Token");
        } else if (host.achievements.failed(live.achievement_uuid)) {
            fail("award failed: " + host.last_error);
            exit;
        }
        break;

    case "host":
        host.multiplayer.host({ topology: GM48_TOPOLOGY_HOST, max_players: 4 });
        step = "host_wait";
        break;

    case "host_wait":
        if (host_joined) {
            var _code = host.multiplayer.match().code;
            match_code = _code;
            peer.multiplayer.join_code(_code);
            advance("join_wait", "hosted a session; join code " + _code);
        } else if (host.multiplayer.message != "") {
            fail("hosting failed: " + host.multiplayer.message);
            exit;
        }
        break;

    case "join_wait":
        if (peer_joined) {
            if (!peer.multiplayer.send({ ping: 42 })) {
                fail("the player could not send");
                exit;
            }
            advance("message_wait", "second player joined by code at slot " + string(peer.multiplayer.match().slot));
        } else if (peer.multiplayer.message != "") {
            fail("joining failed: " + peer.multiplayer.message);
            exit;
        }
        break;

    case "message_wait":
        if (host_heard_peer) {
            peer.multiplayer.leave();
            advance("leave_wait", "host received the player's message through the relay");
        }
        break;

    case "leave_wait":
        if (host_saw_leave) {
            peer_joined = false;
            peer.multiplayer.join_code(match_code);
            advance("rejoin_wait", "host saw the player leave");
        }
        break;

    case "rejoin_wait":
        if (peer_joined && host_saw_rejoin) {
            // The host kicks the player as a game does, through gm48_kick.
            var _saved = variable_global_exists("gm48") ? global.gm48 : undefined;
            global.gm48 = host;
            var _kicked = gm48_kick(peer.multiplayer.match().slot);
            global.gm48 = _saved;
            if (!_kicked) {
                fail("the host could not kick the player");
                exit;
            }
            step = "kick_wait";
        } else if (peer.multiplayer.message != "" && !peer_joined) {
            fail("rejoining failed: " + peer.multiplayer.message);
            exit;
        }
        break;

    case "kick_wait":
        if (host_saw_kick && peer_heard_kick) {
            host.multiplayer.leave();
            advance("restore", "the player rejoined and was kicked: both clients heard GM48_REASON_KICKED");
        }
        break;

    case "restore":
        if (is_undefined(host._active) && array_length(host._queue) == 0) {
            restored = make_client();
            restored.start();
            if (restored._is_browser()) {
                // Browser builds keep tokens in memory only, so a new start is signed out.
                if (restored.phase != "signed_out") {
                    fail("a browser build restored a sign-in from storage");
                    exit;
                }
                advance("done", "the browser build keeps no saved sign-in");
                exit;
            }
            step = "restore_wait";
        }
        break;

    case "restore_wait":
        if (restored.ready) {
            if (restored.user.name != live.host_name) {
                fail("restored profile name is " + restored.user.name);
                exit;
            }
            restored.sign_out(); // also deletes the saved tokens
            advance("done", "a saved desktop sign-in restores after a restart");
        } else if (restored.phase == "signed_out") {
            fail("the saved sign-in did not restore: " + restored.last_error);
            exit;
        }
        break;

    case "done":
        show_debug_message("GM48LIVE PASS " + string(array_length(results)) + " checks");
        step = "passed";
        if (!host._is_browser()) game_end(); // a browser build stays on screen to be read
        break;
}
