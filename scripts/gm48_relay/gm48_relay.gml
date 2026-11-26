/// One WebSocket connection to the gm48 game relay. global.gm48.multiplayer owns one; read
/// it through global.gm48.multiplayer.relay.
///
/// After WELCOME, send with send_to_host, send_to_peer, send_to_all and (host only) kick.
/// Call poll() once per Step and handle each event struct by its type:
///   "welcome"  you are in the room; slot, topology, max_players and peers are filled
///   "join"     { peer }            someone arrived
///   "leave"    { slot, reason }    someone left: closed, timed_out, replaced or kicked
///   "message"  { slot, buffer, size } bytes from another player; the buffer is deleted
///              on your next poll(), so read it now and never keep it
///   "closed"   { code, message, welcomed } the connection ended; show message when it is
///              not "". welcomed says whether you were ever in the room.
function GM48Relay() constructor {
    state = "idle";     // idle, connecting, open, welcomed, closed
    slot = -1;          // your seat; the host is always 0
    topology = "host";  // "host": peers talk to the host; "mesh": everyone talks to everyone
    max_players = 0;
    peers = [];         // { slot, role, user_id, name, avatar }, you included
    relay_version = 0;
    close_code = 0;
    message = "";

    _socket = -1;
    _ticket = "";
    _events = [];
    _delivered = [];
    _opened_at = 0;
    _last_send = 0;
    _last_receive = 0;
    _welcomed = false;

    // Seams that tests replace.
    _now = function() {
        return current_time;
    };
    _create_socket = function(_secure) {
        return network_create_socket(_secure ? network_socket_wss : network_socket_ws);
    };
    _connect_socket = function(_socket, _url, _port) {
        return network_connect_raw_async(_socket, _url, _port);
    };
    _destroy_socket = function(_socket) {
        network_destroy(_socket);
    };
    _socket_send = function(_buffer, _size) {
        return network_send_raw(_socket, _buffer, _size, network_send_binary);
    };

    /// Open the connection with a join ticket from gm48.net. The ticket works once, for 60 s.
    /// @param {String} _url The relay URL from the session reply, such as wss://game-relay.gm48.net.
    /// @param {String} _join_ticket
    static connect = function(_url, _join_ticket) {
        _reset();
        var _scheme = "ws";
        var _rest = _url;
        var _split = string_pos("://", _url);
        if (_split > 0) {
            _scheme = string_lower(string_copy(_url, 1, _split - 1));
            _rest = string_delete(_url, 1, _split + 2);
        }
        var _slash = string_pos("/", _rest);
        if (_slash > 0) _rest = string_copy(_rest, 1, _slash - 1);
        var _secure = _scheme == "wss";
        var _port = _secure ? 443 : 80;
        var _colon = string_pos(":", _rest);
        var _host = _rest;
        if (_colon > 0) {
            _host = string_copy(_rest, 1, _colon - 1);
            _port = real(string_delete(_rest, 1, _colon));
        }
        _ticket = _join_ticket;
        _socket = _create_socket(_secure);
        state = "connecting";
        _opened_at = _now();
        if (_socket < 0 || _connect_socket(_socket, (_secure ? "wss://" : "ws://") + _host, _port) < 0) {
            _closed(0, "Could not reach the match server.");
            return false;
        }
        return true;
    };

    /// Close the connection on purpose. Leave the session through gm48.net first, so the
    /// relay knows it was deliberate: GameMaker sends no WebSocket close frame.
    static close = function() {
        if (state == "closed" || state == "idle") return;
        _closed(1000, "");
    };

    /// @param {Id.Buffer} _buffer
    /// @param {Real} _size
    static send_to_host = function(_buffer, _size) {
        if (slot == 0) return false;
        return _send(GM48_RELAY_TO_HOST, 0, _buffer, _size);
    };

    /// @param {Real} _slot
    /// @param {Id.Buffer} _buffer
    /// @param {Real} _size
    static send_to_peer = function(_slot, _buffer, _size) {
        if (topology == "host" && slot != 0) return false;
        return _send(GM48_RELAY_TO_PEER, _slot, _buffer, _size);
    };

    /// Send to everyone else in the room.
    /// @param {Id.Buffer} _buffer
    /// @param {Real} _size
    static send_to_all = function(_buffer, _size) {
        if (topology == "host" && slot != 0) return false;
        return _send(GM48_RELAY_TO_ALL, 0, _buffer, _size);
    };

    /// Host only: remove a player from the room.
    /// @param {Real} _slot
    static kick = function(_slot) {
        if (slot != 0) return false;
        return _send(GM48_RELAY_KICK, _slot, undefined, 0);
    };

    /// Take the events since the last call. Message buffers from the previous call are freed.
    static poll = function() {
        for (var _i = 0; _i < array_length(_delivered); ++_i) {
            if (buffer_exists(_delivered[_i])) buffer_delete(_delivered[_i]);
        }
        _delivered = [];
        var _events_now = _events;
        _events = [];
        for (var _i = 0; _i < array_length(_events_now); ++_i) {
            if (_events_now[_i].type == "message") array_push(_delivered, _events_now[_i].buffer);
        }
        return _events_now;
    };

    /// Keepalive and connect timeout. global.gm48 calls this every Step.
    static step = function() {
        // GameMaker raises no event when the relay closes a WebSocket, so silence is the signal.
        if (state == "connecting" && _now() - _opened_at > 10000) {
            _closed(0, "Could not reach the match server.");
            return;
        }
        if (state == "open" && _now() - _opened_at > 10000) {
            _closed(0, gm48_relay_close_message(4001)); // connected, but the relay never let us in
            return;
        }
        // The relay answers every PING, so fifteen quiet seconds mean the room is gone.
        if (state == "welcomed" && _now() - _last_receive > 15000) {
            _closed(0, gm48_relay_close_message(0));
            return;
        }
        // The relay closes a connection that is quiet for 30 s; it needs a frame every 10 s.
        if (state == "welcomed" && _now() - _last_send >= 5000) _send(GM48_RELAY_PING, 0, undefined, 0);
    };

    /// Handle an Async Networking event. Returns true when it was for this connection.
    static network_event = function(_map) {
        if (_socket < 0 || _map[? "id"] != _socket) return false;
        switch (_map[? "type"]) {
            case network_type_non_blocking_connect:
                if (_map[? "succeeded"]) {
                    state = "open";
                    _send_hello();
                } else {
                    _closed(0, "Could not reach the match server.");
                }
                break;
            case network_type_data:
                if (_map[? "message_type"] == network_send_text) break; // the relay only speaks binary
                _frame(_map[? "buffer"], _map[? "size"]);
                break;
            case network_type_disconnect:
                _closed(0, gm48_relay_close_message(0));
                break;
        }
        return true;
    };

    static _send_hello = function() {
        var _length = string_byte_length(_ticket);
        var _payload = buffer_create(max(1, _length), buffer_fixed, 1);
        buffer_write(_payload, buffer_text, _ticket);
        _send(GM48_RELAY_HELLO, GM48_RELAY_PROTOCOL, _payload, _length);
        buffer_delete(_payload);
    };

    static _send = function(_type, _peer, _buffer, _size) {
        // Before WELCOME only HELLO may go out.
        if (_type == GM48_RELAY_HELLO ? state != "open" : state != "welcomed") return false;
        var _frame_buffer = gm48_relay_encode(_type, _peer, _buffer, _size);
        if (is_undefined(_frame_buffer)) return false;
        var _sent = _socket_send(_frame_buffer, 2 + _size);
        buffer_delete(_frame_buffer);
        if (_sent < 0) {
            _closed(0, gm48_relay_close_message(0));
            return false;
        }
        _last_send = _now();
        return true;
    };

    static _frame = function(_buffer, _size) {
        var _header = gm48_relay_decode(_buffer, _size);
        if (is_undefined(_header)) return;
        _last_receive = _now();
        switch (_header.type) {
            case GM48_RELAY_WELCOME: {
                var _room = gm48_relay_decode_welcome(_buffer, _size);
                if (is_undefined(_room)) {
                    _closed(0, gm48_relay_close_message(4006));
                    return;
                }
                slot = _header.peer;
                relay_version = max(1, _room.version);
                topology = _room.topology;
                max_players = _room.max;
                peers = _room.peers;
                state = "welcomed";
                _welcomed = true;
                _last_send = _now();
                array_push(_events, { type: "welcome" });
                break;
            }
            case GM48_RELAY_PEER_JOIN: {
                var _peer = gm48_relay_decode_peer(_buffer, 2, _size, false, _header.peer);
                if (is_undefined(_peer)) return;
                variable_struct_remove(_peer, "_end");
                _remove_peer(_peer.slot);
                array_push(peers, _peer);
                array_push(_events, { type: "join", peer: _peer });
                break;
            }
            case GM48_RELAY_PEER_LEAVE: {
                var _reason = _size > 2 ? buffer_peek(_buffer, 2, buffer_u8) : 0;
                _remove_peer(_header.peer);
                array_push(_events, { type: "leave", slot: _header.peer, reason: gm48_relay_leave_reason(_reason) });
                break;
            }
            case GM48_RELAY_MSG: {
                var _copy = buffer_create(max(1, _header.payload_size), buffer_fixed, 1);
                if (_header.payload_size > 0) buffer_copy(_buffer, 2, _header.payload_size, _copy, 0);
                array_push(_events, { type: "message", slot: _header.peer, buffer: _copy, size: _header.payload_size });
                break;
            }
        }
    };

    static _remove_peer = function(_slot) {
        for (var _i = array_length(peers) - 1; _i >= 0; --_i) {
            if (peers[_i].slot == _slot) array_delete(peers, _i, 1);
        }
    };

    static _closed = function(_code, _message) {
        if (_socket >= 0) _destroy_socket(_socket);
        _socket = -1;
        state = "closed";
        close_code = _code;
        message = _message;
        array_push(_events, { type: "closed", code: _code, message: _message, welcomed: _welcomed });
    };

    static _reset = function() {
        if (_socket >= 0) _destroy_socket(_socket);
        _socket = -1;
        state = "idle";
        slot = -1;
        topology = "host";
        max_players = 0;
        peers = [];
        relay_version = 0;
        close_code = 0;
        message = "";
        _welcomed = false;
        _last_receive = 0;
    };
}
