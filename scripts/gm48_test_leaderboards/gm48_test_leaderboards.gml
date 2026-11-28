/// A page of scores as gm48.net sends it.
function gm48_test_page_reply(_page, _pages, _total, _rank, _first_rank, _count, _you = -1) {
    var _rows = [];
    for (var _i = 0; _i < _count; ++_i) {
        var _r = _first_rank + _i;
        array_push(_rows, { rank: _r, user_id: _r == _you ? 7 : 100 + _r, player: _r == _you ? "Ada" : "player" + string(_r), value: string(5000 - _r * 100) });
    }
    return { data: { id: 3, name: "High scores", is_sorting_descending: true, scores: _rows }, meta: { page: _page, pages: _pages, total: _total, per_page: 8, rank: _rank } };
}

/// Checks for the leaderboards module.
function gm48_test_leaderboards() {
    var _sent;
    var _client = gm48_test_client_with_catalog({ leaderboards: true, achievements: false, multiplayer: false });
    var _boards = _client.leaderboards;
    gm48_check(is_struct(_boards), "the leaderboards module exists when turned on");

    // Paging without signing in.
    gm48_check(_boards.load_page(3, 2), "load_page queues a request");
    _sent = gm48_test_last_sent();
    gm48_check(_sent.url == "https://gm48.test/api/v4/games/12/leaderboards/3?page=2" && _sent.method == "GET", "load_page asks for a page (got " + _sent.url + ")");
    gm48_check(!variable_struct_exists(_sent.headers, "Authorization"), "a signed-out page carries no token");
    gm48_check(_boards.board(3).loading, "the board is loading");
    gm48_test_reply(_client, 200, gm48_test_page_reply(2, 3, 20, undefined, 9, 8));
    var _board = _boards.board(3);
    gm48_check(!_board.loading && _board.name == "High scores", "the page fills the name");
    gm48_check(array_length(_board.rows) == 8 && _board.page == 2 && _board.pages == 3 && _board.total == 20, "the page fills rows and paging");
    gm48_check(_board.rows[0].rank == 9 && _board.rows[0].player == "player9" && !_board.rows[0].is_you, "rows keep rank and player");
    gm48_check(is_undefined(_board.rank) && is_undefined(_board.you), "a guest has no rank");

    // Signed in, page me finds the player.
    gm48_test_sign_in(_client);
    _boards.load_page(3, "me");
    _sent = gm48_test_last_sent();
    gm48_check(string_pos("?page=me", _sent.url) > 0 && _sent.headers[$ "Authorization"] == "Bearer access-1", "page me is signed in");
    gm48_test_reply(_client, 200, gm48_test_page_reply(2, 3, 20, 11, 9, 8, 11));
    _board = _boards.board(3);
    gm48_check(_board.rank == 11 && _board.page == 2, "page me fills the rank");
    gm48_check(_board.rows[2].is_you && is_struct(_board.you) && _board.you.rank == 11, "the player's row is marked");

    // Off the page, the player's row is fetched once and pinned.
    var _count = array_length(global.gm48_sent);
    _boards.load_page(3, 1);
    gm48_test_reply(_client, 200, gm48_test_page_reply(1, 3, 20, 11, 1, 8));
    gm48_check(array_length(global.gm48_sent) == _count + 2, "one extra request finds the player's row");
    gm48_check(string_pos("?page=2", gm48_test_last_sent().url) > 0, "it asks for the player's page");
    gm48_test_reply(_client, 200, gm48_test_page_reply(2, 3, 20, 11, 9, 8, 11));
    _board = _boards.board(3);
    gm48_check(_board.page == 1 && _board.rows[0].rank == 1, "the page shown stays page 1");
    gm48_check(is_struct(_board.you) && _board.you.rank == 11 && _board.you.player == "Ada", "the player's row is pinned");

    // A lower-is-better board keeps the server's order.
    var _times = gm48_test_page_reply(1, 1, 2, undefined, 1, 2);
    _times.data.is_sorting_descending = false;
    _times.data.scores[0].value = "00:59";
    _times.data.scores[1].value = "01:23";
    _boards.load_page(3, 1);
    gm48_test_reply(_client, 200, _times);
    gm48_check(_boards.board(3).rows[0].value == "00:59" && _boards.board(3).rows[1].value == "01:23", "rows keep the server's order");

    // Submitting a number with meta.
    gm48_check(_boards.submit(3, 1200, { level: 2 }), "submit queues a request");
    _sent = gm48_test_last_sent();
    gm48_check(_sent.url == "https://gm48.test/api/v4/leaderboards/3/scores" && _sent.method == "POST", "submit posts to the leaderboard's scores");
    gm48_check(string_pos("value=1200", _sent.body) > 0 && string_pos("meta=%7B%22level%22%3A2", _sent.body) > 0, "submit sends the value and meta as JSON (got " + _sent.body + ")");
    gm48_check(!variable_struct_exists(_sent.headers, "Game-Token"), "scores need no Game-Token");
    gm48_check(_boards.board(3).sending, "the board is sending");
    gm48_test_reply(_client, 200, { data: { id: 1, user_id: 7, value: "1200" } });
    gm48_check(!_boards.board(3).sending && !_boards.board(3).failed, "a stored score finishes sending");
    gm48_check(string_pos("leaderboards/3?page=me", gm48_test_last_sent().url) > 0, "a stored score reloads the player's page");
    gm48_test_reply(_client, 200, gm48_test_page_reply(1, 1, 1, 1, 1, 1, 1));

    // A better score already exists: not a failure.
    _boards.submit(3, "01:23", undefined);
    gm48_check(gm48_test_last_sent().body == "value=01%3A23", "a time is sent as text, without meta");
    gm48_test_reply(_client, 200, { message: "The score was not persisted. Only a better score than the existing can be submitted.", data: undefined });
    _board = _boards.board(3);
    gm48_check(!_board.failed && _board.note != "" && !_board.sending, "a kept better score is a note, not a failure");
    gm48_test_reply(_client, 200, gm48_test_page_reply(1, 1, 1, 1, 1, 1, 1));

    // Refusals with a message.
    var _refusals = [
        [403, "You're disqualified from this game's leaderboards."],
        [429, "Too many scores. Try again in a minute."],
        [422, "The score is outside this leaderboard's limits."],
    ];
    for (var _i = 0; _i < array_length(_refusals); ++_i) {
        global.gm48_fake_time += 2500; // the same score within two seconds would count as one run
        _boards.submit(3, 5, undefined);
        _count = array_length(global.gm48_sent);
        gm48_test_reply(_client, _refusals[_i][0], { message: _refusals[_i][1] });
        _board = _boards.board(3);
        gm48_check(_board.failed && _board.note == _refusals[_i][1] && !_board.sending, "a " + string(_refusals[_i][0]) + " refusal shows the server's message");
        gm48_check(array_length(global.gm48_sent) == _count, "a refusal is not retried");
    }

    // Browser builds get refusals without a body; the note still explains them.
    var _bodiless = [[422, "The score is outside this leaderboard's limits."], [429, "Too many scores. Try again in a minute."], [403, "gm48.net refused this score."]];
    for (var _b = 0; _b < array_length(_bodiless); ++_b) {
        global.gm48_fake_time += 2500;
        _boards.submit(3, 5, undefined);
        gm48_test_reply(_client, _bodiless[_b][0], "");
        gm48_check(_boards.board(3).failed && _boards.board(3).note == _bodiless[_b][1], "a bodiless " + string(_bodiless[_b][0]) + " gets the package's sentence");
    }

    // A failed page explains itself.
    _boards.load_page(3, 1);
    gm48_test_reply(_client, 404, "");
    gm48_check(_boards.board(3).failed && !_boards.board(3).loading, "a missing board fails");

    // Signing out forgets the player's row but not the board.
    _client.sign_out();
    gm48_check(is_undefined(_boards.board(3).you) && is_undefined(_boards.board(3).rank), "signing out forgets the player's place");
    gm48_check(_boards.load_page(3, 1), "pages still load signed out");
    _client.dispose();
}

/// The same score every Step is sent once; a new run after two seconds is sent again.
function gm48_test_leaderboards_every_step() {
    var _submits = function(_client) {
        var _n = 0;
        for (var _i = 0; _i < array_length(global.gm48_sent); ++_i) if (string_pos("/scores", global.gm48_sent[_i].url) > 0) _n += 1;
        for (var _i = 0; _i < array_length(_client._queue); ++_i) if (_client._queue[_i].kind == "leaderboard_submit") _n += 1;
        return _n;
    };
    var _c = gm48_test_client_with_catalog({ leaderboards: true, achievements: false, multiplayer: false });
    gm48_test_sign_in(_c);
    repeat (60) _c.leaderboards.submit(3, 1500);
    gm48_check(_submits(_c) == 1, "the same score every Step is sent once");
    gm48_test_reply(_c, 200, { data: { id: 1 } });
    global.gm48_fake_time += 2500;
    _c.leaderboards.submit(3, 1500);
    gm48_check(_submits(_c) == 2, "the same score after two seconds is a new run");
    gm48_check(_c.leaderboards.submit(3, 1500), "a repeated score still answers true");
    gm48_check(_submits(_c) == 2, "the repeat inside two seconds sends nothing");
    _c.leaderboards.submit(3, 1600);
    gm48_check(_submits(_c) == 3, "a different score is sent at once");
    _c.leaderboards.submit("Fastest run", 1600);
    gm48_check(_submits(_c) == 3, "the name and the ID are the same board");
    _c.dispose();

    // Signed out: held, and the repeats are not held again.
    var _o = gm48_test_client_with_catalog({ leaderboards: true, achievements: false, multiplayer: false });
    global.gm48_test_scored = 0;
    _o.on(GM48_EVENT_SCORED, function(_e) { global.gm48_test_scored += 1; });
    repeat (60) _o.leaderboards.submit(3, 9);
    gm48_check(global.gm48_test_scored == 1 && array_length(_o.leaderboards.held()) == 1, "a score made signed out every Step is held once");
    _o.dispose();
}
