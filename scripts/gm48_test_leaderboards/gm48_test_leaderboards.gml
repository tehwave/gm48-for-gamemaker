/// Checks for the leaderboards module.
function gm48_test_leaderboards() {
    var _client = gm48_test_client({ leaderboards: true, achievements: false, multiplayer: false });
    gm48_test_sign_in(_client);
    var _boards = _client.leaderboards;
    gm48_check(is_struct(_boards), "the leaderboards module exists when turned on");

    // Submitting a number with meta.
    gm48_check(_boards.submit(3, 1200, { level: 2 }), "submit queues a request");
    var _sent = gm48_test_last_sent();
    gm48_check(_sent.url == "https://gm48.test/api/v4/leaderboards/3/scores" && _sent.method == "POST", "submit posts to the leaderboard's scores");
    gm48_check(string_pos("value=1200", _sent.body) > 0 && string_pos("meta=%7B%22level%22%3A2", _sent.body) > 0, "submit sends the value and meta as JSON (got " + _sent.body + ")");
    gm48_check(!variable_struct_exists(_sent.headers, "Game-Token"), "scores need no Game-Token");
    gm48_check(_boards.board(3).sending, "the board is sending");
    gm48_test_reply(_client, 200, { data: { id: 1, user_id: 7, value: "1200" } });
    gm48_check(!_boards.board(3).sending && !_boards.board(3).failed, "a stored score finishes sending");
    gm48_check(gm48_test_last_sent().url == "https://gm48.test/api/v4/leaderboards/3/me", "a stored score reloads the player's scores");
    gm48_test_reply(_client, 200, { data: { id: 3, name: "High scores", scores: [{ user_id: 7, value: "1200" }] } });

    // Submitting a time without meta.
    _boards.submit(3, "01:23", undefined);
    gm48_check(gm48_test_last_sent().body == "value=01%3A23", "a time is sent as text, without meta");

    // A better score already exists: not a failure.
    gm48_test_reply(_client, 200, { message: "The score was not persisted. Only a better score than the existing can be submitted.", data: undefined });
    var _board = _boards.board(3);
    gm48_check(!_board.failed && _board.note != "" && !_board.sending, "a kept better score is a note, not a failure");
    gm48_check(gm48_test_last_sent().url == "https://gm48.test/api/v4/leaderboards/3/me", "the player's scores are reloaded");
    gm48_test_reply(_client, 200, { data: { id: 3, name: "High scores", scores: [{ user_id: 7, value: "1500", meta: undefined }] } });
    gm48_check(array_length(_boards.board(3).mine) == 1 && _boards.board(3).mine[0].value == "1500", "the player's best is shown");

    // Loading keeps the server's order.
    gm48_check(_boards.load(3), "load queues a request");
    gm48_check(gm48_test_last_sent().url == "https://gm48.test/api/v4/leaderboards/3" && gm48_test_last_sent().method == "GET", "load reads the leaderboard");
    gm48_check(_boards.board(3).loading, "the board is loading");
    gm48_test_reply(_client, 200, { data: { id: 3, name: "High scores", scores: [{ user_id: 8, value: "900" }, { user_id: 7, value: "1500" }] } });
    _board = _boards.board(3);
    gm48_check(!_board.loading && _board.name == "High scores", "load fills the name");
    gm48_check(array_length(_board.scores) == 2 && _board.scores[0].value == "900" && _board.scores[1].value == "1500", "scores keep the server's order");

    // Refusals with a message.
    var _refusals = [
        [403, "You're disqualified from this game's leaderboards."],
        [429, "Too many scores. Try again in a minute."],
        [422, "The score is outside this leaderboard's limits."],
    ];
    for (var _i = 0; _i < array_length(_refusals); ++_i) {
        _boards.submit(3, 5, undefined);
        var _count = array_length(global.gm48_sent);
        gm48_test_reply(_client, _refusals[_i][0], { message: _refusals[_i][1] });
        _board = _boards.board(3);
        gm48_check(_board.failed && _board.note == _refusals[_i][1] && !_board.sending, "a " + string(_refusals[_i][0]) + " refusal shows the server's message");
        gm48_check(array_length(global.gm48_sent) == _count, "a refusal is not retried");
    }


    // Browser builds get refusals without a body; the note still explains them.
    var _bodiless = [[422, "The score is outside this leaderboard's limits."], [429, "Too many scores. Try again in a minute."], [403, "gm48.net refused this score."]];
    for (var _b = 0; _b < array_length(_bodiless); ++_b) {
        _boards.submit(3, 5, undefined);
        gm48_test_reply(_client, _bodiless[_b][0], "");
        gm48_check(_boards.board(3).failed && _boards.board(3).note == _bodiless[_b][1], "a bodiless " + string(_bodiless[_b][0]) + " gets the package's sentence");
    }

    // Signing out forgets the boards.
    _client.sign_out();
    gm48_check(_boards.board(3).name == "" && array_length(_boards.board(3).scores) == 0, "signing out clears the boards");
    gm48_check(!_boards.submit(3, 1, undefined), "submit refuses while signed out");
    _client.dispose();
}
