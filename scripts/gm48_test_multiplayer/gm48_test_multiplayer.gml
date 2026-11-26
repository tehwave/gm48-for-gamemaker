/// Checks for the multiplayer module: sessions on gm48.net, then the relay.

/// A session reply as gm48.net sends it: a resource wrapped in data.
function gm48_test_session_reply(_slot) {
    return { data: {
        session: { id: "0195c2f4-6f3e-7c1a-9d3b-0d4c2a1b9e77", status: "lobby", topology: "host", visibility: "private", join_code: "K7PQ2M", max_players: 4, player_count: 1, host: { user_id: 7, name: "Ada", avatar: "" }, players: [] },
        relay: { url: "ws://127.0.0.1:8787", ticket: "ticket-" + string(_slot), slot: _slot, role: _slot == 0 ? "host" : "peer", expires_in: 60 },
    } };
}

/// A signed-in client whose relay records connect and close instead of opening sockets.
function gm48_test_multiplayer_client() {
    var _client = gm48_test_client({ leaderboards: false, achievements: false, multiplayer: true });
    gm48_test_sign_in(_client);
    global.gm48_mp_connects = [];
    global.gm48_mp_closed_after = -1;
    _client.multiplayer.relay.connect = function(_url, _ticket) {
        array_push(global.gm48_mp_connects, _url + "|" + _ticket);
        return true;
    };
    _client.multiplayer.relay.close = function() {
        global.gm48_mp_closed_after = array_length(global.gm48_sent);
    };
    return _client;
}

function gm48_test_multiplayer() {
    var _client = gm48_test_multiplayer_client();
    var _multiplayer = _client.multiplayer;
    gm48_check(is_struct(_multiplayer) && is_struct(_multiplayer.relay), "the multiplayer module exists with a relay");
    gm48_check(string_pos("multiplayer", _client._scopes()) > 0, "sign-in asks for the multiplayer scope");

    // Hosting.
    gm48_check(_multiplayer.host({ topology: "host", max_players: 4 }), "host queues a request");
    var _sent = gm48_test_last_sent();
    gm48_check(_sent.url == "https://gm48.test/api/v4/games/12/sessions" && _sent.method == "POST", "host creates a session");
    gm48_check(_sent.headers[$ "Content-Type"] == "application/json" && !variable_struct_exists(_sent.headers, "Game-Token"), "host sends JSON without a Game-Token");
    var _body = json_parse(_sent.body);
    gm48_check(_body.topology == "host" && _body.max_players == 4, "host sends the topology and size");
    gm48_check(string_pos("gm48-for-gamemaker/", _body.client_version) == 1, "host names this client's version");
    gm48_check(_multiplayer.busy, "the module is busy while gm48.net answers");
    gm48_test_reply(_client, 201, gm48_test_session_reply(0));
    gm48_check(!_multiplayer.busy && _multiplayer.session.join_code == "K7PQ2M", "the session is kept");
    gm48_check(array_length(global.gm48_mp_connects) == 1 && global.gm48_mp_connects[0] == "ws://127.0.0.1:8787|ticket-0", "the relay connects with the ticket at once");

    // The host leaves by closing the session.
    _multiplayer.relay.slot = 0;
    var _before = array_length(global.gm48_sent);
    gm48_check(_multiplayer.leave(), "leave starts");
    _sent = gm48_test_last_sent();
    gm48_check(_sent.method == "DELETE" && _sent.url == "https://gm48.test/api/v4/games/12/sessions/0195c2f4-6f3e-7c1a-9d3b-0d4c2a1b9e77", "the host closes the session");
    gm48_check(global.gm48_mp_closed_after == _before + 1, "the session is closed on gm48.net before the relay socket");
    gm48_check(is_undefined(_multiplayer.session), "leaving forgets the session");
    gm48_test_reply(_client, 204, "");

    // Joining by code.
    gm48_check(!_multiplayer.join_code("ABC"), "a code must have six characters");
    gm48_check(_multiplayer.join_code("abc123"), "join_code queues a request");
    _sent = gm48_test_last_sent();
    gm48_check(_sent.url == "https://gm48.test/api/v4/games/12/sessions/join" && json_parse(_sent.body).join_code == "ABC123", "join_code sends the code in capitals");
    gm48_test_reply(_client, 200, gm48_test_session_reply(1));
    gm48_check(global.gm48_mp_connects[array_length(global.gm48_mp_connects) - 1] == "ws://127.0.0.1:8787|ticket-1", "joining connects the relay");

    // An expired ticket asks for a fresh one, once.
    array_push(_multiplayer.relay._events, { type: "closed", code: 4002, message: "Could not join the match." });
    var _events = _multiplayer.poll();
    gm48_check(array_length(_events) == 0, "a retried ticket hides the closed event");
    _sent = gm48_test_last_sent();
    gm48_check(_sent.url == "https://gm48.test/api/v4/games/12/sessions/0195c2f4-6f3e-7c1a-9d3b-0d4c2a1b9e77/join", "an expired ticket joins again for a fresh one");
    gm48_test_reply(_client, 200, gm48_test_session_reply(1));
    _before = array_length(global.gm48_sent);
    array_push(_multiplayer.relay._events, { type: "closed", code: 4002, message: "Could not join the match." });
    _events = _multiplayer.poll();
    gm48_check(array_length(_events) == 1 && _events[0].type == "closed", "a second expired ticket is reported");
    gm48_check(array_length(global.gm48_sent) == _before + 1 && string_pos("/leave", gm48_test_last_sent().url) > 0, "a second expired ticket is not retried; the player leaves instead");
    gm48_test_reply(_client, 204, "");

    // A connection that dies before WELCOME also gets one fresh ticket: GameMaker does not
    // report the relay's close code.
    _multiplayer.join_code("abc123");
    gm48_test_reply(_client, 200, gm48_test_session_reply(1));
    array_push(_multiplayer.relay._events, { type: "closed", code: 0, message: "Could not join the match.", welcomed: false });
    _events = _multiplayer.poll();
    gm48_check(array_length(_events) == 0 && string_pos("/join", gm48_test_last_sent().url) > 0, "a close before WELCOME gets a fresh ticket");
    gm48_test_reply(_client, 200, gm48_test_session_reply(1));
    array_push(_multiplayer.relay._events, { type: "closed", code: 0, message: "The connection to the match was lost.", welcomed: true });
    _events = _multiplayer.poll();
    gm48_check(array_length(_events) == 1 && is_undefined(_multiplayer.session), "a close after WELCOME reaches the game and ends the session");
    gm48_test_reply(_client, 204, "");

    // A close that is not retried ends the match: gm48.net hears, and the session is gone.
    _multiplayer.join_code("abc123");
    gm48_test_reply(_client, 200, gm48_test_session_reply(1));
    array_push(_multiplayer.relay._events, { type: "closed", code: 0, message: "The connection to the match was lost.", welcomed: true });
    _events = _multiplayer.poll();
    gm48_check(array_length(_events) == 1 && _events[0].type == "closed", "a lost connection reaches the game");
    gm48_check(is_undefined(_multiplayer.session) && _multiplayer.role == "", "a lost connection forgets the session");
    gm48_check(gm48_test_last_sent().method == "POST" && string_pos("/leave", gm48_test_last_sent().url) > 0, "a peer whose connection ended tells gm48.net it left");
    gm48_test_reply(_client, 204, "");
    gm48_check(_multiplayer.join_code("abc123"), "the lobby works again after a lost connection");
    gm48_test_reply(_client, 200, gm48_test_session_reply(1));

    // A peer leaves through the leave endpoint.
    _multiplayer.relay.slot = 1;
    _before = array_length(global.gm48_sent);
    _multiplayer.leave();
    _sent = gm48_test_last_sent();
    gm48_check(_sent.method == "POST" && string_pos("/leave", _sent.url) > 0, "a peer posts leave");
    gm48_check(global.gm48_mp_closed_after == _before + 1, "the peer leaves gm48.net before closing the relay");
    gm48_test_reply(_client, 204, "");

    // Joining from the list, updating and results.
    gm48_check(_multiplayer.list(), "list queues a request");
    gm48_check(gm48_test_last_sent().method == "GET" && gm48_test_last_sent().url == "https://gm48.test/api/v4/games/12/sessions", "list reads the open sessions");
    gm48_test_reply(_client, 200, { data: [{ id: "s-1", join_code: "AAAAAA", player_count: 1, max_players: 4 }] });
    gm48_check(array_length(_multiplayer.sessions) == 1 && _multiplayer.sessions[0].id == "s-1", "list fills sessions");
    _multiplayer.join("s-1");
    gm48_check(gm48_test_last_sent().url == "https://gm48.test/api/v4/games/12/sessions/s-1/join", "join uses the session's ID");
    gm48_test_reply(_client, 200, gm48_test_session_reply(1));
    gm48_check(_multiplayer.update({ status: "playing" }), "update queues a request");
    _sent = gm48_test_last_sent();
    gm48_check(_sent.method == "PATCH" && json_parse(_sent.body).status == "playing", "update patches the session");
    gm48_test_reply(_client, 200, { data: gm48_test_session_reply(0).data.session });
    gm48_check(_multiplayer.results([{ user_id: 7, placement: 1 }]), "results queues a request");
    _sent = gm48_test_last_sent();
    gm48_check(string_pos("/results", _sent.url) > 0 && json_parse(_sent.body).placements[0].placement == 1, "results posts placements");
    gm48_test_reply(_client, 200, { data: gm48_test_session_reply(0).data.session });

    // A refused join shows gm48.net's message.
    _multiplayer.join_code("ZZZZZZ");
    gm48_test_reply(_client, 404, { message: "No session has that join code." });
    gm48_check(!_multiplayer.busy && _multiplayer.message == "No session has that join code.", "a refused join shows the message");

    // Signing out closes the relay.
    global.gm48_mp_closed_after = -1;
    _client.sign_out();
    gm48_check(global.gm48_mp_closed_after >= 0 && is_undefined(_multiplayer.session), "signing out closes the relay and forgets the session");
    gm48_check(!_multiplayer.host({ topology: "host" }), "host refuses while signed out");
    _client.dispose();
}
