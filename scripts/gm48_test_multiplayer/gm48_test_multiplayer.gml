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
    gm48_check(_multiplayer.host({ topology: GM48_TOPOLOGY_HOST, max_players: 4 }), "host queues a request");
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
    var _heard = [];
    var _hear = method({ heard: _heard }, function(_event) { array_push(heard, _event); });
    var _hear_kinds = [GM48_EVENT_FAILED, GM48_EVENT_MATCH_JOINED, GM48_EVENT_MATCH_ENDED, GM48_EVENT_MATCHES];
    for (var _i = 0; _i < array_length(_hear_kinds); ++_i) _client.on(_hear_kinds[_i], _hear);
    array_push(_multiplayer.relay._events, { type: "closed", code: 4002, message: "Could not join the match." });
    _multiplayer._step();
    gm48_check(array_length(_heard) == 0, "a retried ticket says nothing");
    _sent = gm48_test_last_sent();
    gm48_check(_sent.url == "https://gm48.test/api/v4/games/12/sessions/0195c2f4-6f3e-7c1a-9d3b-0d4c2a1b9e77/join", "an expired ticket joins again for a fresh one");
    gm48_test_reply(_client, 200, gm48_test_session_reply(1));
    _before = array_length(global.gm48_sent);
    array_push(_multiplayer.relay._events, { type: "closed", code: 4002, message: "Could not join the match." });
    _multiplayer._step();
    gm48_check(array_length(_heard) == 1 && _heard[0].type == GM48_EVENT_FAILED && _heard[0].feature == "multiplayer" && _heard[0].id == "join_code" && _heard[0].reason == "Could not join the match.", "a second expired ticket fails the join");
    gm48_check(array_length(global.gm48_sent) == _before + 1 && string_pos("/leave", gm48_test_last_sent().url) > 0, "a second expired ticket is not retried; the player leaves instead");
    gm48_check(is_undefined(_multiplayer.match()), "a failed join is no match");
    gm48_test_reply(_client, 204, "");

    // A connection that dies before WELCOME also gets one fresh ticket: GameMaker does not
    // report the relay's close code. The failed code isn't asked for again until a Step
    // passes without the call.
    _multiplayer._step();
    _multiplayer._step();
    _multiplayer.join_code("abc123");
    gm48_test_reply(_client, 200, gm48_test_session_reply(1));
    array_push(_multiplayer.relay._events, { type: "closed", code: 0, message: "Could not join the match.", welcomed: false });
    _before = array_length(_heard);
    _multiplayer._step();
    gm48_check(array_length(_heard) == _before && string_pos("/join", gm48_test_last_sent().url) > 0, "a close before WELCOME gets a fresh ticket");
    gm48_test_reply(_client, 200, gm48_test_session_reply(1));
    array_push(_multiplayer.relay._events, { type: "welcome" }, { type: "closed", code: 0, message: "The connection to the match was lost.", welcomed: true });
    _multiplayer._step();
    var _ended = _heard[array_length(_heard) - 1];
    gm48_check(_heard[array_length(_heard) - 2].type == GM48_EVENT_MATCH_JOINED && _ended.type == GM48_EVENT_MATCH_ENDED && _ended.reason == GM48_REASON_LOST && _ended.message == "The connection to the match was lost.", "a close after WELCOME ends the match as lost");
    gm48_check(is_undefined(_multiplayer.session) && is_undefined(_multiplayer.match()) && _multiplayer.role == "", "a lost connection forgets the session");
    gm48_check(gm48_test_last_sent().method == "POST" && string_pos("/leave", gm48_test_last_sent().url) > 0, "a peer whose connection ended tells gm48.net it left");
    gm48_test_reply(_client, 204, "");
    _multiplayer._step();
    _multiplayer._step();
    gm48_check(_multiplayer.join_code("abc123"), "the lobby works again after a lost connection and a Step without the call");
    gm48_test_reply(_client, 200, gm48_test_session_reply(1));

    // A peer leaves through the leave endpoint.
    _multiplayer.relay.slot = 1;
    _before = array_length(global.gm48_sent);
    _multiplayer.leave();
    _sent = gm48_test_last_sent();
    gm48_check(_sent.method == "POST" && string_pos("/leave", _sent.url) > 0, "a peer posts leave");
    gm48_check(global.gm48_mp_closed_after == _before + 1, "the peer leaves gm48.net before closing the relay");
    gm48_test_reply(_client, 204, "");

    // Finding matches, joining one, updating and results.
    gm48_check(_multiplayer.find(), "find queues a request");
    gm48_check(gm48_test_last_sent().method == "GET" && gm48_test_last_sent().url == "https://gm48.test/api/v4/games/12/sessions", "find reads the open sessions");
    gm48_test_reply(_client, 200, { data: [{ id: "s-1", join_code: "AAAAAA", player_count: 1, max_players: 4, host: { user_id: 7, name: "Ada", avatar: "" }, metadata: { mode: "duel" } }] });
    var _found = _heard[array_length(_heard) - 1];
    gm48_check(_found.type == GM48_EVENT_MATCHES && array_length(_found.matches) == 1, "find says the matches");
    var _row = _found.matches[0];
    gm48_check(_row.id == "s-1" && _row.host_name == "Ada" && _row.player_count == 1 && _row.max_players == 4 && _row.metadata.mode == "duel", "each match has its id, host, size and metadata");
    gm48_check(array_length(_multiplayer.sessions) == 1 && _multiplayer.sessions[0].id == "s-1", "find keeps the sessions");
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
    gm48_test_reply(_client, 422, { message: "Placements need a user_id." });
    _ended = _heard[array_length(_heard) - 1];
    gm48_check(_ended.type == GM48_EVENT_FAILED && _ended.id == "results" && _ended.reason == "Placements need a user_id.", "refused results are a failed event");

    // A refused join shows gm48.net's message. Leave the joined session first.
    _multiplayer.leave();
    gm48_test_reply(_client, 200, {});
    _multiplayer.join_code("ZZZZZZ");
    gm48_test_reply(_client, 404, { message: "No session has that join code." });
    _ended = _heard[array_length(_heard) - 1];
    gm48_check(!_multiplayer.busy && _multiplayer.message == "No session has that join code.", "a refused join shows the message");
    gm48_check(_ended.type == GM48_EVENT_FAILED && _ended.feature == "multiplayer" && _ended.id == "join_code" && _ended.reason == "No session has that join code.", "a refused join is a failed event");
    gm48_check(is_undefined(_multiplayer.match()), "a refused join is no match");

    // Signing out closes the relay.
    global.gm48_mp_closed_after = -1;
    _client.sign_out();
    gm48_check(global.gm48_mp_closed_after >= 0 && is_undefined(_multiplayer.session), "signing out closes the relay and forgets the session");
    gm48_check(!_multiplayer.host({ topology: GM48_TOPOLOGY_HOST }), "host refuses while signed out");
    _client.dispose();
}

/// A signed-in multiplayer client on a real relay with fake sockets, and every event it
/// says collected into got.
function gm48_test_match_client() {
    var _client = gm48_test_multiplayer_client();
    var _relay = gm48_test_relay_client();
    _client.multiplayer.relay = _relay;
    _client._log = function(_line) {};
    var _got = [];
    var _kinds = [GM48_EVENT_MATCH_JOINED, GM48_EVENT_PLAYER_JOINED, GM48_EVENT_PLAYER_LEFT, GM48_EVENT_MESSAGE, GM48_EVENT_BYTES, GM48_EVENT_MATCH_STARTED, GM48_EVENT_MATCH_ENDED, GM48_EVENT_FAILED];
    for (var _i = 0; _i < array_length(_kinds); ++_i) _client.on(_kinds[_i], method({ got: _got }, function(_e) { array_push(got, _e); }));
    return { client: _client, relay: _relay, got: _got };
}

/// The last event said, or undefined.
function gm48_test_last_event(_got) {
    return array_length(_got) > 0 ? _got[array_length(_got) - 1] : undefined;
}

/// Deliver one relay frame built from parts, then step the client.
function gm48_test_match_frame(_test, _parts) {
    var _frame = gm48_test_bytes(_parts);
    gm48_test_relay_event(_test.relay, network_type_data, _frame, buffer_tell(_frame));
    buffer_delete(_frame);
    _test.client.step();
}

/// Checks for the match: events, state and struct messages through a real relay.
function gm48_test_multiplayer_match() {
    // A player in a host match.
    var _t = gm48_test_match_client();
    var _c = _t.client;
    var _relay = _t.relay;
    var _got = _t.got;
    gm48_check(GM48_MATCH_JOINING == "joining" && GM48_MATCH_LOBBY == "lobby" && GM48_MATCH_PLAYING == "playing", "the state macros have the spec's values");
    gm48_check(GM48_REASON_LEFT == "left" && GM48_REASON_TIMED_OUT == "timed_out" && GM48_REASON_KICKED == "kicked" && GM48_REASON_REPLACED == "replaced" && GM48_REASON_CLOSED == "closed" && GM48_REASON_LOST == "lost", "the reason macros have the spec's values");
    gm48_check(GM48_TOPOLOGY_HOST == "host" && GM48_TOPOLOGY_MESH == "mesh", "the topology macros have the spec's values");
    gm48_check(is_undefined(_c.multiplayer.match()), "no match before a seat request");
    _c.multiplayer.join_code("K7PQ2M");
    gm48_check(_c.multiplayer.match().state == GM48_MATCH_JOINING, "a seat request is a joining match");
    gm48_check(array_length(_c.multiplayer.match().players) == 0, "a joining match has no players yet");
    gm48_test_reply(_c, 200, gm48_test_session_reply(1));
    gm48_test_relay_welcome(_relay, 1, 0);
    _c.step();
    gm48_check(_got[0].type == GM48_EVENT_MATCH_JOINED && _c.multiplayer.match().state == GM48_MATCH_LOBBY && _c.multiplayer.match().code == "K7PQ2M", "WELCOME is match_joined, in the lobby");
    var _match = _c.multiplayer.match();
    gm48_check(_got[0].match.state == GM48_MATCH_LOBBY && _match.id == "0195c2f4-6f3e-7c1a-9d3b-0d4c2a1b9e77" && _match.topology == GM48_TOPOLOGY_HOST && _match.max_players == 4, "the match has its id, topology and size");
    gm48_check(!_match.host && _match.slot == 1 && !_match.public, "a joined player is not the host, has a slot, and the match is private");
    var _you = _match.players;
    gm48_check(array_length(_you) >= 1, "players come from the relay");
    gm48_check(_you[0].slot == 1 && _you[0].you && !_you[0].host && _you[0].name == "Ada" && _you[0].user_id == 7, "each player has a slot, a name and who is you");

    var _json = json_stringify({ x: 3 });
    var _frame = gm48_test_bytes([0x20, 0x00, 0x01, _json]);
    gm48_test_relay_event(_relay, network_type_data, _frame, buffer_tell(_frame));
    buffer_delete(_frame);
    _c.step();
    var _last = _got[array_length(_got) - 1];
    gm48_check(_last.type == GM48_EVENT_MESSAGE && _last.from == 0 && _last.data.x == 3 && _last.player.host, "tag 1 is a message with its data, from the host");

    _frame = gm48_test_bytes([0x20, 0x00, 0x09, 0x01]);
    gm48_test_relay_event(_relay, network_type_data, _frame, buffer_tell(_frame));
    buffer_delete(_frame);
    var _count = array_length(_got);
    _c.step();
    gm48_check(array_length(_got) == _count, "an unknown tag is ignored");
    gm48_test_match_frame(_t, [0x20, 0x00, 0x02, json_stringify({ kind: "ready" })]);
    gm48_test_match_frame(_t, [0x20, 0x00, 0x01, "not json"]);
    gm48_check(array_length(_got) == _count && _c.multiplayer.match().state == GM48_MATCH_LOBBY, "an unknown control kind and broken data are ignored");

    _frame = gm48_test_bytes([0x20, 0x00, 0x02, json_stringify({ kind: "start" })]);
    gm48_test_relay_event(_relay, network_type_data, _frame, buffer_tell(_frame));
    buffer_delete(_frame);
    _c.step();
    gm48_check(_got[array_length(_got) - 1].type == GM48_EVENT_MATCH_STARTED && _c.multiplayer.match().state == GM48_MATCH_PLAYING, "the start control message starts the match");

    // Bytes arrive without the tag, and live only for the call.
    var _kept = { buffer: -1, first: -1 };
    var _handle = _c.on(GM48_EVENT_BYTES, method({ kept: _kept }, function(_e) { kept.buffer = _e.buffer; kept.first = buffer_peek(_e.buffer, 0, buffer_u8); }));
    gm48_test_match_frame(_t, [0x20, 0x00, 0x00, 0xaa, 0xbb]);
    _last = gm48_test_last_event(_got);
    gm48_check(_last.type == GM48_EVENT_BYTES && _last.from == 0 && _last.size == 2 && _kept.first == 0xaa, "tag 0 is bytes without the tag");
    gm48_check(!buffer_exists(_kept.buffer), "the bytes buffer is freed after the listeners return");
    _c.off(_handle);

    global.gm48_relay_sent = [];
    gm48_check(_c.multiplayer.send({ dx: 1 }), "a player sends data");
    var _sent = global.gm48_relay_sent[0];
    gm48_check(_sent[0] == 0x10 && _sent[2] == 0x01, "a host-match player's data goes to the host, tagged as data");
    var _text = "";
    for (var _i = 3; _i < array_length(_sent); ++_i) _text += chr(_sent[_i]);
    gm48_check(json_parse(_text).dx == 1, "the data is the struct as JSON");
    gm48_check(_c.multiplayer.send({ a: 1 }, 0), "a player may name the host");
    _c._log = function(_line) {};
    var _big = string_repeat("a", 2100);
    gm48_check(!_c.multiplayer.send({ text: _big }) && _c.problems[array_length(_c.problems) - 1].key == "send_size", "too big is said, not sent");
    gm48_check(string_pos("2047", _c.problems[array_length(_c.problems) - 1].text) > 0, "the size problem names the limit");
    gm48_check(!_c.multiplayer.send({ a: 1 }, 2), "a host-match player can't send to another player");
    gm48_check(_c.problems[array_length(_c.problems) - 1].text == "gm48_send: in a host match, players send to the host only.", "sending to another player is said");
    var _bytes = buffer_create(2, buffer_fixed, 1);
    buffer_poke(_bytes, 0, buffer_u8, 0x07);
    global.gm48_relay_sent = [];
    gm48_check(_c.multiplayer.send_bytes(_bytes, 2), "a player sends bytes");
    gm48_check(global.gm48_relay_sent[0][0] == 0x10 && global.gm48_relay_sent[0][2] == 0x00 && global.gm48_relay_sent[0][3] == 0x07 && array_length(global.gm48_relay_sent[0]) == 5, "bytes go behind tag 0");
    buffer_delete(_bytes);

    // The host's leave ends the match as closed once the relay lets go.
    gm48_test_match_frame(_t, [0x06, 0x00, 0x00]);
    _last = gm48_test_last_event(_got);
    gm48_check(_last.type == GM48_EVENT_PLAYER_LEFT && _last.player.slot == 0 && _last.reason == GM48_REASON_LEFT, "the host leaving is player_left");
    gm48_test_relay_event(_relay, network_type_disconnect);
    _c.step();
    _last = gm48_test_last_event(_got);
    gm48_check(_last.type == GM48_EVENT_MATCH_ENDED && _last.reason == GM48_REASON_CLOSED && _last.message == "The host left the match.", "the host's leave ends the match as closed");
    gm48_check(is_undefined(_c.multiplayer.match()), "a closed match is gone");

    // Leaving on purpose.
    _t = gm48_test_match_client();
    _c = _t.client;
    _relay = _t.relay;
    _got = _t.got;
    _c.multiplayer.join_code("K7PQ2M");
    gm48_test_reply(_c, 200, gm48_test_session_reply(1));
    gm48_test_relay_welcome(_relay, 1, 0);
    _c.step();
    _c.multiplayer.leave();
    _c.step();
    gm48_check(_got[array_length(_got) - 1].type == GM48_EVENT_MATCH_ENDED && _got[array_length(_got) - 1].reason == GM48_REASON_LEFT && is_undefined(_c.multiplayer.match()), "leaving ends the match as left");
    gm48_check(_got[array_length(_got) - 1].message == "You left the match.", "leaving says so");
    _count = array_length(_got);
    _c.step();
    gm48_check(array_length(_got) == _count, "a match ends once");

    // A lost connection.
    _c.multiplayer.join_code("K7PQ2M");
    gm48_test_reply(_c, 200, gm48_test_session_reply(1));
    gm48_test_relay_welcome(_relay, 1, 0);
    _c.step();
    gm48_test_relay_event(_relay, network_type_disconnect);
    _c.step();
    _last = gm48_test_last_event(_got);
    gm48_check(_last.type == GM48_EVENT_MATCH_ENDED && _last.reason == GM48_REASON_LOST && _last.message == "The connection to the match was lost.", "a lost connection ends the match as lost");

    // The host.
    _t = gm48_test_match_client();
    _c = _t.client;
    _relay = _t.relay;
    _got = _t.got;
    _c.multiplayer.host({ topology: GM48_TOPOLOGY_HOST, max_players: 4 });
    gm48_check(_c.multiplayer.match().state == GM48_MATCH_JOINING && _c.multiplayer.match().host, "hosting is a joining match you host");
    var _reply = gm48_test_session_reply(0);
    _reply.data.session.visibility = "public";
    gm48_test_reply(_c, 201, _reply);
    gm48_test_relay_welcome(_relay, 0, 0);
    _c.step();
    _match = _c.multiplayer.match();
    gm48_check(_match.host && _match.slot == 0 && _match.public && _match.players[0].host && _match.players[0].you, "the host is slot 0, and a public match says so");
    gm48_test_match_frame(_t, [0x05, 0x02, 0x01, 0x09, 0x00, 0x00, 0x00, 0x02, "Bo", 0x00]);
    _last = gm48_test_last_event(_got);
    gm48_check(_last.type == GM48_EVENT_PLAYER_JOINED && _last.player.slot == 2 && _last.player.name == "Bo" && _last.player.user_id == 9 && !_last.player.you, "an arrival is player_joined");
    gm48_check(array_length(_c.multiplayer.match().players) == 2, "the arrival is in the players");
    gm48_test_match_frame(_t, [0x20, 0x02, 0x01, json_stringify({ dx: -1 })]);
    _last = gm48_test_last_event(_got);
    gm48_check(_last.type == GM48_EVENT_MESSAGE && _last.from == 2 && _last.player.name == "Bo" && _last.data.dx == -1, "the host hears a player's data");
    global.gm48_relay_sent = [];
    gm48_check(_c.multiplayer.send([1, 2]) && global.gm48_relay_sent[0][0] == 0x12, "the host's data goes to everyone");
    gm48_check(_c.multiplayer.send("hi", 2) && global.gm48_relay_sent[1][0] == 0x11 && global.gm48_relay_sent[1][1] == 0x02, "the host may send to one player");
    var _oversize = buffer_create(2048, buffer_fixed, 1);
    gm48_check(!_c.multiplayer.send_bytes(_oversize, 2048) && string_pos("2048 bytes", _c.problems[array_length(_c.problems) - 1].text) > 0, "too many bytes are said, not sent");
    buffer_delete(_oversize);

    // Starting.
    global.gm48_relay_sent = [];
    gm48_check(_c.multiplayer.start(), "the host starts the match");
    _sent = gm48_test_last_sent();
    gm48_check(_sent.method == "PATCH" && json_parse(_sent.body).status == "playing", "start marks the session as playing on gm48.net");
    gm48_check(_c.multiplayer.match().state == GM48_MATCH_LOBBY, "the match waits for gm48.net");
    var _playing = gm48_test_session_reply(0).data.session;
    _playing.status = "playing";
    gm48_test_reply(_c, 200, { data: _playing });
    _last = gm48_test_last_event(_got);
    gm48_check(_last.type == GM48_EVENT_MATCH_STARTED && _last.match.state == GM48_MATCH_PLAYING && _c.multiplayer.match().state == GM48_MATCH_PLAYING, "a started match is playing");
    _sent = global.gm48_relay_sent[0];
    _text = "";
    for (var _i = 3; _i < array_length(_sent); ++_i) _text += chr(_sent[_i]);
    gm48_check(_sent[0] == 0x12 && _sent[2] == 0x02 && json_parse(_text).kind == "start", "start tells everyone with a control message");
    gm48_check(!_c.multiplayer.start(), "a playing match does not start again");

    // A player removed by the host.
    gm48_test_match_frame(_t, [0x06, 0x02, 0x03]);
    _last = gm48_test_last_event(_got);
    gm48_check(_last.type == GM48_EVENT_PLAYER_LEFT && _last.player.name == "Bo" && _last.reason == GM48_REASON_KICKED, "a kicked player is player_left, kicked");
    gm48_check(array_length(_c.multiplayer.match().players) == 1, "a player who left is no longer listed");
    gm48_test_match_frame(_t, [0x05, 0x03, 0x01, 0x0a, 0x00, 0x00, 0x00, 0x02, "Cy", 0x00]);
    gm48_test_match_frame(_t, [0x06, 0x03, 0x01]);
    gm48_check(gm48_test_last_event(_got).reason == GM48_REASON_TIMED_OUT, "a quiet player timed out");
    gm48_test_match_frame(_t, [0x06, 0x03, 0x02]);
    gm48_check(gm48_test_last_event(_got).reason == GM48_REASON_REPLACED, "a player who reconnected was replaced");

    // A refused start is a failed event.
    _t = gm48_test_match_client();
    _c = _t.client;
    _got = _t.got;
    _c.multiplayer.host({});
    gm48_test_reply(_c, 201, gm48_test_session_reply(0));
    gm48_test_relay_welcome(_t.relay, 0, 0);
    _c.step();
    _c.multiplayer.start();
    gm48_test_reply(_c, 409, { message: "The session has already started." });
    _last = gm48_test_last_event(_got);
    gm48_check(_last.type == GM48_EVENT_FAILED && _last.feature == "multiplayer" && _last.id == "start" && _last.reason == "The session has already started.", "a refused start is a failed event");
    gm48_check(_c.multiplayer.match().state == GM48_MATCH_LOBBY, "a refused start stays in the lobby");

    // Signing out ends the match.
    _c.sign_out();
    _c.step();
    _last = gm48_test_last_event(_got);
    gm48_check(_last.type == GM48_EVENT_MATCH_ENDED && _last.reason == GM48_REASON_LEFT && is_undefined(_c.multiplayer.match()), "signing out ends the match");

    // A kicked player hears the match end, not that they left.
    _t = gm48_test_match_client();
    _c = _t.client;
    _relay = _t.relay;
    _got = _t.got;
    _c.multiplayer.join_code("K7PQ2M");
    gm48_test_reply(_c, 200, gm48_test_session_reply(1));
    gm48_test_relay_welcome(_relay, 1, 0);
    _c.step();
    _count = array_length(_got);
    gm48_test_match_frame(_t, [0x06, 0x01, 0x03]);
    gm48_check(array_length(_got) == _count, "a kicked player hears no player_left about themselves");
    gm48_test_relay_event(_relay, network_type_disconnect);
    _c.step();
    _last = gm48_test_last_event(_got);
    gm48_check(_last.type == GM48_EVENT_MATCH_ENDED && _last.reason == GM48_REASON_KICKED && _last.message == "The host removed you from the match.", "a kicked player's match ends as kicked");

    // A late start reply after leaving changes nothing.
    _t = gm48_test_match_client();
    _c = _t.client;
    _got = _t.got;
    _c.multiplayer.host({});
    gm48_test_reply(_c, 201, gm48_test_session_reply(0));
    gm48_test_relay_welcome(_t.relay, 0, 0);
    _c.step();
    _c.multiplayer.start();
    _c.multiplayer.leave();
    _c.step();
    _count = array_length(_got);
    _playing = gm48_test_session_reply(0).data.session;
    _playing.status = "playing";
    gm48_test_reply(_c, 200, { data: _playing });
    _c.step();
    gm48_check(array_length(_got) == _count && is_undefined(_c.multiplayer.session) && is_undefined(_c.multiplayer.match()), "a late start reply after leaving is ignored");
    _t = gm48_test_match_client();
    _c = _t.client;
    _got = _t.got;
    _c.multiplayer.host({});
    gm48_test_reply(_c, 201, gm48_test_session_reply(0));
    gm48_test_relay_welcome(_t.relay, 0, 0);
    _c.step();
    _c.multiplayer.start();
    _c.multiplayer.leave();
    _c.step();
    _count = array_length(_got);
    gm48_test_reply(_c, 409, { message: "The session has already started." });
    gm48_check(array_length(_got) == _count, "a late start refusal after leaving says nothing");

    // A join abandoned while gm48.net seats says no failure when gm48.net refuses.
    _t = gm48_test_match_client();
    _c = _t.client;
    _got = _t.got;
    _c.multiplayer.join_code("K7PQ2M");
    _c.multiplayer.leave();
    _count = array_length(_got);
    gm48_test_reply(_c, 500, {});
    gm48_check(array_length(_got) == _count && is_undefined(_c.multiplayer.match()), "an abandoned join's refusal says nothing");

    // Leaving and joining in the same Step: the old match ends before the new one starts.
    _t = gm48_test_match_client();
    _c = _t.client;
    _got = _t.got;
    _c.multiplayer.join_code("K7PQ2M");
    gm48_test_reply(_c, 200, gm48_test_session_reply(1));
    gm48_test_relay_welcome(_t.relay, 1, 0);
    _c.step();
    var _seen = { state: "unset" };
    _c.on(GM48_EVENT_MATCH_ENDED, method({ seen: _seen, client: _c }, function(_e) { var _m = client.multiplayer.match(); seen.state = is_undefined(_m) ? "none" : _m.state; }));
    _c.multiplayer.leave();
    _c.multiplayer.join_code("ABCDEF");
    _last = gm48_test_last_event(_got);
    gm48_check(_last.type == GM48_EVENT_MATCH_ENDED && _last.reason == GM48_REASON_LEFT && _seen.state == "none", "the left match ends before the new join starts");
    gm48_check(_c.multiplayer.match().state == GM48_MATCH_JOINING, "the new join is under way");
    _count = array_length(_got);
    _c.step();
    gm48_check(array_length(_got) == _count, "the old match ends once");

    // Signing out while joining: a late seat reply connects nothing.
    _t = gm48_test_match_client();
    _c = _t.client;
    _got = _t.got;
    _c.multiplayer.join_code("K7PQ2M");
    _c.sign_out();
    _c.multiplayer._seated(200, gm48_test_session_reply(1));
    gm48_check(_t.relay.state != "connecting" && is_undefined(_c.multiplayer.match()) && is_undefined(_c.multiplayer.session), "a seat reply after signing out connects nothing");
}
