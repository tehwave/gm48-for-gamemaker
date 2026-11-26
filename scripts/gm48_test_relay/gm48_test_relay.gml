/// Checks for the relay connection, driven through hand-built async events.

/// Records each frame the relay sends, as an array of bytes.
function gm48_test_relay_send(_buffer, _size) {
    var _bytes = [];
    for (var _i = 0; _i < _size; ++_i) array_push(_bytes, buffer_peek(_buffer, _i, buffer_u8));
    array_push(global.gm48_relay_sent, _bytes);
    return _size;
}

/// A relay wired to fake sockets and a fake clock.
function gm48_test_relay_client() {
    global.gm48_relay_sent = [];
    global.gm48_fake_time = 0;
    var _relay = new GM48Relay();
    _relay._now = function() { return global.gm48_fake_time; };
    _relay._socket_send = gm48_test_relay_send;
    _relay._create_socket = function(_secure) { global.gm48_relay_secure = _secure; return 77; };
    _relay._connect_socket = function(_socket, _url, _port) { global.gm48_relay_target = _url + ":" + string(_port); return 0; };
    _relay._destroy_socket = function(_socket) {};
    return _relay;
}

/// Deliver an async networking event for the relay's socket.
function gm48_test_relay_event(_relay, _type, _buffer = undefined, _size = 0, _succeeded = true) {
    var _map = ds_map_create();
    _map[? "id"] = _relay._socket;
    _map[? "type"] = _type;
    _map[? "succeeded"] = _succeeded;
    if (!is_undefined(_buffer)) {
        _map[? "buffer"] = _buffer;
        _map[? "size"] = _size;
        _map[? "message_type"] = network_send_binary;
    }
    var _handled = _relay.network_event(_map);
    ds_map_destroy(_map);
    return _handled;
}

/// Connect and receive WELCOME for the given slot.
function gm48_test_relay_welcome(_relay, _slot, _topology) {
    _relay.connect("ws://127.0.0.1:8787", "tick");
    gm48_test_relay_event(_relay, network_type_non_blocking_connect);
    var _welcome = gm48_test_bytes([0x04, _slot, 0x01, _topology, 0x04, 0x01, _slot, _slot == 0 ? 0 : 1, 0x07, 0x00, 0x00, 0x00, 0x03, "Ada", 0x00]);
    gm48_test_relay_event(_relay, network_type_data, _welcome, buffer_tell(_welcome));
    buffer_delete(_welcome);
}

function gm48_test_relay() {
    // Connecting picks the socket type and port from the URL.
    var _relay = gm48_test_relay_client();
    gm48_check(_relay.connect("wss://game-relay.gm48.net", "tick"), "connect starts");
    gm48_check(global.gm48_relay_secure && global.gm48_relay_target == "wss://game-relay.gm48.net:443", "wss URLs use a secure socket on port 443");
    gm48_check(_relay.state == "connecting", "the relay is connecting");
    _relay = gm48_test_relay_client();
    _relay.connect("ws://127.0.0.1:8787", "tick");
    gm48_check(!global.gm48_relay_secure && global.gm48_relay_target == "ws://127.0.0.1:8787", "ws URLs keep their port");

    // Opening sends HELLO with the protocol version and the ticket.
    gm48_check(gm48_test_relay_event(_relay, network_type_non_blocking_connect), "the relay handles its own socket's events");
    gm48_check(array_length(global.gm48_relay_sent) == 1, "opening sends exactly one frame");
    var _hello = global.gm48_relay_sent[0];
    gm48_check(_hello[0] == 0x01 && _hello[1] == 0x01 && _hello[2] == ord("t") && array_length(_hello) == 6, "the first frame is HELLO, version 1, then the ticket");
    gm48_check(!_relay.send_to_host(undefined, 0), "nothing but HELLO goes out before WELCOME");

    // WELCOME.
    var _welcome = gm48_test_bytes([0x04, 0x01, 0x01, 0x00, 0x04, 0x01, 0x00, 0x00, 0x07, 0x00, 0x00, 0x00, 0x03, "Ada", 0x00]);
    gm48_test_relay_event(_relay, network_type_data, _welcome, buffer_tell(_welcome));
    buffer_delete(_welcome);
    gm48_check(_relay.state == "welcomed" && _relay.slot == 1 && _relay.topology == "host" && _relay.max_players == 4, "WELCOME opens the room");
    gm48_check(array_length(_relay.peers) == 1 && _relay.peers[0].name == "Ada", "WELCOME fills the peers");
    var _events = _relay.poll();
    gm48_check(array_length(_events) == 1 && _events[0].type == "welcome", "WELCOME is one welcome event");

    // A message from slot 2.
    var _message = gm48_test_bytes([0x20, 0x02, 0xaa, 0xbb]);
    gm48_test_relay_event(_relay, network_type_data, _message, 4);
    buffer_delete(_message);
    _events = _relay.poll();
    gm48_check(array_length(_events) == 1 && _events[0].type == "message" && _events[0].slot == 2 && _events[0].size == 2, "MSG becomes a message event");
    var _copy = _events[0].buffer;
    gm48_check(buffer_peek(_copy, 0, buffer_u8) == 0xaa, "the message buffer is a copy of the payload");
    _relay.poll();
    gm48_check(!buffer_exists(_copy), "message buffers are deleted on the next poll");

    // Joins and leaves.
    var _join = gm48_test_bytes([0x05, 0x03, 0x01, 0x09, 0x00, 0x00, 0x00, 0x02, "Bo", 0x00]);
    gm48_test_relay_event(_relay, network_type_data, _join, buffer_tell(_join));
    buffer_delete(_join);
    var _leave = gm48_test_bytes([0x06, 0x03, 0x03]);
    gm48_test_relay_event(_relay, network_type_data, _leave, 3);
    buffer_delete(_leave);
    _events = _relay.poll();
    gm48_check(array_length(_events) == 2 && _events[0].type == "join" && _events[0].peer.name == "Bo", "PEER_JOIN is a join event");
    gm48_check(_events[1].type == "leave" && _events[1].slot == 3 && _events[1].reason == "kicked", "PEER_LEAVE is a leave event with its reason");
    gm48_check(array_length(_relay.peers) == 1, "a leaving peer is removed");

    // Who may send what, in host topology.
    var _payload = buffer_create(1, buffer_fixed, 1);
    buffer_poke(_payload, 0, buffer_u8, 0x2a);
    var _count = array_length(global.gm48_relay_sent);
    gm48_check(!_relay.send_to_all(_payload, 1) && !_relay.send_to_peer(2, _payload, 1), "a peer in a host room cannot send to all or to peers");
    gm48_check(array_length(global.gm48_relay_sent) == _count, "refused sends send nothing");
    gm48_check(_relay.send_to_host(_payload, 1), "a peer sends to the host");
    var _sent = global.gm48_relay_sent[array_length(global.gm48_relay_sent) - 1];
    gm48_check(_sent[0] == 0x10 && _sent[2] == 0x2a, "TO_HOST carries the payload");
    gm48_check(!_relay.kick(2), "only the host kicks");

    // Keepalive.
    _count = array_length(global.gm48_relay_sent);
    global.gm48_fake_time += 4999;
    _relay.step();
    gm48_check(array_length(global.gm48_relay_sent) == _count, "no PING before five quiet seconds");
    global.gm48_fake_time += 1;
    _relay.step();
    _sent = global.gm48_relay_sent[array_length(global.gm48_relay_sent) - 1];
    gm48_check(array_length(global.gm48_relay_sent) == _count + 1 && _sent[0] == 0x02 && _sent[1] == 0x00, "a PING goes out after five quiet seconds");

    // Disconnect.
    gm48_test_relay_event(_relay, network_type_disconnect);
    gm48_check(_relay.state == "closed", "a disconnect closes the relay");
    _events = _relay.poll();
    gm48_check(array_length(_events) == 1 && _events[0].type == "closed" && _events[0].message != "", "a disconnect is a closed event with a message");
    buffer_delete(_payload);

    // The host may send to everyone and kick.
    _relay = gm48_test_relay_client();
    gm48_test_relay_welcome(_relay, 0, 0);
    _payload = buffer_create(1, buffer_fixed, 1);
    gm48_check(!_relay.send_to_host(_payload, 1), "the host does not send to itself");
    gm48_check(_relay.send_to_all(_payload, 1) && _relay.send_to_peer(2, _payload, 1) && _relay.kick(2), "the host sends to all, to one peer and kicks");
    var _big = buffer_create(2049, buffer_fixed, 1);
    gm48_check(!_relay.send_to_all(_big, 2049), "an oversize payload is refused");
    buffer_delete(_big);
    buffer_delete(_payload);

    // Mesh rooms let anyone send to all.
    _relay = gm48_test_relay_client();
    gm48_test_relay_welcome(_relay, 2, 1);
    _payload = buffer_create(1, buffer_fixed, 1);
    gm48_check(_relay.send_to_all(_payload, 1) && _relay.send_to_peer(1, _payload, 1), "a peer in a mesh room sends to all and to peers");
    buffer_delete(_payload);

    // Closing on purpose.
    _relay.close();
    _events = _relay.poll();
    gm48_check(_relay.state == "closed" && _relay.close_code == 1000 && _events[array_length(_events) - 1].type == "closed", "close() ends with a normal closed event");

    // Events for other sockets are not the relay's.
    var _other = ds_map_create();
    _other[? "id"] = 9999;
    _other[? "type"] = network_type_data;
    gm48_check(!_relay.network_event(_other), "events for other sockets are ignored");
    ds_map_destroy(_other);

    // A connection that never opens gives up.
    _relay = gm48_test_relay_client();
    _relay.connect("ws://127.0.0.1:8787", "tick");
    global.gm48_fake_time += 10001;
    _relay.step();
    gm48_check(_relay.state == "closed" && _relay.message == "Could not reach the match server.", "a connection that never opens closes after ten seconds");

    // GameMaker raises no event when the relay closes the socket, so silence is the signal.
    // An open socket that never gets WELCOME was refused, most likely for its ticket.
    _relay = gm48_test_relay_client();
    _relay.connect("ws://127.0.0.1:8787", "tick");
    gm48_test_relay_event(_relay, network_type_non_blocking_connect);
    global.gm48_fake_time += 10001;
    _relay.step();
    _events = _relay.poll();
    gm48_check(_relay.state == "closed" && _relay.message == "Could not join the match.", "an open socket without WELCOME could not join");
    gm48_check(!_events[array_length(_events) - 1].welcomed, "the closed event says WELCOME never arrived");

    // After WELCOME, the relay answers every PING; fifteen silent seconds mean the room is gone.
    _relay = gm48_test_relay_client();
    gm48_test_relay_welcome(_relay, 1, 0);
    _relay.poll();
    repeat (2) {
        global.gm48_fake_time += 5000;
        _relay.step();
    }
    var _pong = gm48_test_bytes([0x03, 0x00]);
    gm48_test_relay_event(_relay, network_type_data, _pong, 2);
    buffer_delete(_pong);
    global.gm48_fake_time += 10000;
    _relay.step();
    gm48_check(_relay.state == "welcomed", "a PONG keeps the connection alive");
    global.gm48_fake_time += 5001;
    _relay.step();
    _events = _relay.poll();
    gm48_check(_relay.state == "closed" && _relay.message == "The connection to the match was lost.", "fifteen silent seconds close the connection");
    gm48_check(_events[array_length(_events) - 1].welcomed, "a closed event after WELCOME says so");

    // A failed send closes the connection.
    _relay = gm48_test_relay_client();
    gm48_test_relay_welcome(_relay, 1, 0);
    _relay._socket_send = function(_buffer, _size) { return -1; };
    _payload = buffer_create(1, buffer_fixed, 1);
    gm48_check(!_relay.send_to_host(_payload, 1) && _relay.state == "closed", "a failed send closes the connection");
    buffer_delete(_payload);
}
