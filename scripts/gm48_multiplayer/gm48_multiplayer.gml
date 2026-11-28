/// Online multiplayer for global.gm48. Turn on modules.multiplayer in gm48_game.
///
/// Host with host({ topology: GM48_TOPOLOGY_HOST, max_players: 4 }) or join with
/// join_code("K7PQ2M"). gm48.net answers with a seat and the relay connects at once. What
/// happens next arrives as events (GM48_EVENT_MATCH_JOINED, GM48_EVENT_MESSAGE and the rest);
/// match() is the match you're in. Send with send(data) or send_bytes(buffer, size).
/// message explains the last failure in a sentence.

#macro GM48_MATCH_JOINING "joining"   // asked gm48.net for a seat; not in the room yet
#macro GM48_MATCH_LOBBY "lobby"       // in the room, waiting for the host to start
#macro GM48_MATCH_PLAYING "playing"   // the host started the match

#macro GM48_REASON_LEFT "left"
#macro GM48_REASON_TIMED_OUT "timed_out"
#macro GM48_REASON_KICKED "kicked"
#macro GM48_REASON_REPLACED "replaced"
#macro GM48_REASON_CLOSED "closed"
#macro GM48_REASON_LOST "lost"

#macro GM48_TOPOLOGY_HOST "host"      // players talk to the host, the host talks to everyone
#macro GM48_TOPOLOGY_MESH "mesh"      // everyone talks to everyone

// The first byte of every relay payload says what follows. Unknown tags are ignored, so
// later versions can add tags without breaking games built today.
#macro GM48_MP_BYTES 0
#macro GM48_MP_DATA 1
#macro GM48_MP_CONTROL 2
#macro GM48_MP_MAX_DATA 2047

/// @param {Struct.GM48} _core
function GM48Multiplayer(_core) constructor {
    _client = _core;
    sessions = [];          // open sessions from find()
    session = undefined;    // the session you are in
    relay = new GM48Relay();
    busy = false;           // true while gm48.net answers host, join or join_code
    role = "";              // "host" or "peer", from gm48.net's reply
    message = "";
    _ticket_retried = false;
    _state = "";            // "" or a GM48_MATCH_ state
    _call = "";             // the call that asked for the seat, for failed events
    _code = "";             // the join code asked for, before gm48.net answers
    _hosting = false;       // asked to host, before gm48.net answers
    _abandoned = false;     // left while gm48.net was still seating
    _ending = undefined;    // { reason, message } for the relay's coming close
    _seen = {};             // slot => player, so a player who left can still be named
    _pending = [];          // events said on the next Step
    _after_sign_in = undefined; // { action, argument, key }: host or join once the player signs in
    _seat_key = "";         // the seat call in progress, so the same call again sends nothing
    _held = undefined;      // { name, method, path, body, code }: asked for while a left seat was still on its way
    _declined_key = "";     // the call whose sign-in the player closed; it doesn't reopen sign-in...
    _declined_seen = false; // ...until a Step passes without it
    _spent_key = "";        // the seat call that failed or whose match ended; it isn't sent again...
    _spent_seen = false;    // ...until a Step passes without it

    // Sign-in closed, or another panel opened, before the player signed in: the match they
    // asked for is dropped.
    _client.on(GM48_EVENT_CLOSED, method(self, function(_event) {
        if (_event.panel == "sign_in") _drop_sign_in_call();
    }));
    _client.on(GM48_EVENT_OPENED, method(self, function(_event) {
        if (_event.panel != "sign_in") _drop_sign_in_call();
    }));

    /// The match you're in, or undefined.
    /// @return {Struct|Undefined} { id, code, state, topology, max_players, public, host, slot, players }
    static match = function() {
        if (_state == "") return undefined;
        var _in_room = _state != GM48_MATCH_JOINING;
        var _players = [];
        if (_in_room) {
            for (var _i = 0; _i < array_length(relay.peers); ++_i) array_push(_players, _player(relay.peers[_i]));
        }
        var _session = is_struct(session) ? session : {};
        return {
            id: gm48_field(_session, "id"),
            code: string(gm48_field(_session, "join_code", _code)),
            state: _state,
            topology: _in_room ? relay.topology : string(gm48_field(_session, "topology", GM48_TOPOLOGY_HOST)),
            max_players: _in_room ? relay.max_players : gm48_field(_session, "max_players", 0),
            public: gm48_field(_session, "visibility", "") == "public",
            host: role == "host" || (role == "" && _hosting),
            slot: _in_room ? relay.slot : -1,
            players: _players,
        };
    };

    /// Ask for the game's open matches. They arrive as GM48_EVENT_MATCHES.
    static find = function() {
        var _owner = self;
        return _client._request({
            kind: "sessions", method: "GET", path: _path(""), body: "", content_type: "",
            done: method({ owner: _owner }, function(_status, _data, _text) { owner._found(_status, _data); }),
        });
    };

    /// Create a session and take the host seat.
    /// @param {Struct} _options { topology: GM48_TOPOLOGY_HOST or GM48_TOPOLOGY_MESH, max_players (2 to 16), visibility: "public" or "private", metadata }
    static host = function(_options) {
        var _body = {
            topology: gm48_field(_options, "topology", GM48_TOPOLOGY_HOST),
            client_version: "gm48-for-gamemaker/" + GM48_VERSION,
        };
        if (variable_struct_exists(_options, "max_players")) _body.max_players = _options.max_players;
        if (variable_struct_exists(_options, "visibility")) _body.visibility = _options.visibility;
        if (variable_struct_exists(_options, "metadata")) _body.metadata = _options.metadata;
        return _seat("host", "POST", _path(""), json_stringify(_body), "");
    };

    /// Join a session from the matches event by its ID.
    /// @param {String} _session_id
    static join = function(_session_id) {
        return _seat("join", "POST", _path("/" + _session_id + "/join"), "{}", "");
    };

    /// Join a session by the six-character code its host shares.
    /// @param {String} _code_text
    static join_code = function(_code_text) {
        if (!is_string(_code_text) || string_length(_code_text) != 6) {
            message = "Join codes have six characters.";
            return false;
        }
        var _upper = string_upper(_code_text);
        return _seat("join_code", "POST", _path("/join"), json_stringify({ join_code: _upper }), _upper);
    };

    /// Host only: move the match from the lobby to playing and tell everyone.
    static start = function() {
        if (role != "host" || _state != GM48_MATCH_LOBBY) return false;
        var _owner = self;
        return _client._request({
            kind: "session_update", method: "PATCH", path: _path("/" + session.id), body: json_stringify({ status: "playing" }), content_type: "json",
            done: method({ owner: _owner }, function(_status, _data, _text) { owner._started(_status, _data); }),
        });
    };

    /// Host only: remove a player from the match.
    /// @param {Real} _slot
    static kick = function(_slot) {
        if (role != "host" || relay.state != "welcomed" || _slot == relay.slot) return false;
        return relay.kick(_slot);
    };

    /// Host only: change the session on gm48.net.
    /// @param {Struct} _fields
    static update = function(_fields) {
        if (is_undefined(session)) return false;
        var _owner = self;
        return _client._request({
            kind: "session_update", method: "PATCH", path: _path("/" + session.id), body: json_stringify(_fields), content_type: "json",
            done: method({ owner: _owner }, function(_status, _data, _text) { owner._session_reply("update", _status, _data); }),
        });
    };

    /// Host only: store the match result. Each placement is { user_id, placement, stats }.
    /// @param {Array<Struct>} _placements
    /// @param {Struct} [_metadata]
    static results = function(_placements, _metadata = undefined) {
        if (is_undefined(session)) return false;
        var _body = { placements: _placements };
        if (is_struct(_metadata)) _body.metadata = _metadata;
        var _owner = self;
        return _client._request({
            kind: "session_results", method: "POST", path: _path("/" + session.id + "/results"), body: json_stringify(_body), content_type: "json",
            done: method({ owner: _owner }, function(_status, _data, _text) { owner._session_reply("results", _status, _data); }),
        });
    };

    /// Leave the match. The host closes it for everyone. gm48.net hears first, then the
    /// relay socket closes: GameMaker sends no WebSocket close frame, so the order matters.
    static leave = function() {
        if (is_struct(_held)) {
            _held = undefined; // not sent yet: forget it
            return true;
        }
        if (is_undefined(session)) {
            if (_state != GM48_MATCH_JOINING) return false;
            _abandoned = true; // gm48.net is still seating: leave as soon as it answers
            _state = "";
            return true;
        }
        var _was_in_room = _state == GM48_MATCH_LOBBY || _state == GM48_MATCH_PLAYING;
        _tell_left();
        relay.close();
        _drop_relay_events();
        _state = "";
        if (_was_in_room) array_push(_pending, { type: GM48_EVENT_MATCH_ENDED, reason: GM48_REASON_LEFT, message: "You left the match." });
        return true;
    };

    /// Send a struct, array, string or number to the others. In a host match a player's goes
    /// to the host and the host's to everyone; in a mesh match everyone's goes to everyone.
    /// @param {Any} _data
    /// @param {Real} [_to] A player's slot, to send to one player only.
    static send = function(_data, _to = undefined) {
        var _json = json_stringify(_data);
        var _length = string_byte_length(_json);
        if (_length > GM48_MP_MAX_DATA) {
            _client._problem("send_size", "gm48_send: that message is " + string(_length) + " bytes; the most is " + string(GM48_MP_MAX_DATA) + ". Send less at a time.");
            return false;
        }
        var _payload = buffer_create(_length + 1, buffer_fixed, 1);
        buffer_write(_payload, buffer_u8, GM48_MP_DATA);
        if (_length > 0) buffer_write(_payload, buffer_text, _json);
        var _sent = _deliver("gm48_send", _payload, _length + 1, _to);
        buffer_delete(_payload);
        return _sent;
    };

    /// The same as send for a buffer's first _size bytes, for experts.
    /// @param {Id.Buffer} _buffer
    /// @param {Real} _size
    /// @param {Real} [_to]
    static send_bytes = function(_buffer, _size, _to = undefined) {
        if (_size > GM48_MP_MAX_DATA) {
            _client._problem("send_bytes_size", "gm48_send_bytes: that message is " + string(_size) + " bytes; the most is " + string(GM48_MP_MAX_DATA) + ". Send less at a time.");
            return false;
        }
        var _payload = buffer_create(_size + 1, buffer_fixed, 1);
        buffer_poke(_payload, 0, buffer_u8, GM48_MP_BYTES);
        if (_size > 0) buffer_copy(_buffer, 0, _size, _payload, 1);
        var _sent = _deliver("gm48_send_bytes", _payload, _size + 1, _to);
        buffer_delete(_payload);
        return _sent;
    };

    static _deliver = function(_name, _payload, _size, _to) {
        if (relay.state != "welcomed") return false;
        if (relay.topology == GM48_TOPOLOGY_HOST && relay.slot != 0) {
            if (!is_undefined(_to) && _to != 0) {
                _client._problem("send_to", _name + ": in a host match, players send to the host only.");
                return false;
            }
            return relay.send_to_host(_payload, _size);
        }
        return is_undefined(_to) ? relay.send_to_all(_payload, _size) : relay.send_to_peer(_to, _payload, _size);
    };

    /// A relay peer as the game sees a player.
    /// @param {Struct} _peer { slot, role, user_id, name, avatar }
    static _player = function(_peer) {
        return {
            slot: _peer.slot,
            user_id: gm48_field(_peer, "user_id", 0),
            name: string(gm48_field(_peer, "name", "")),
            avatar: string(gm48_field(_peer, "avatar", "")),
            host: _peer.slot == 0,
            you: _peer.slot == relay.slot,
        };
    };

    /// The player at a slot, also after the relay has dropped them.
    static _player_at = function(_slot) {
        var _known = _seen[$ string(_slot)];
        return is_struct(_known) ? _player(_known) : _player({ slot: _slot });
    };

    /// Tell gm48.net this player is out (the host closes the session), then forget it.
    static _tell_left = function() {
        var _was_host = role == "host";
        _client._request({
            kind: "session_leave", method: _was_host ? "DELETE" : "POST",
            path: _path("/" + session.id + (_was_host ? "" : "/leave")), body: "", content_type: "",
            done: function(_status, _data, _text) {},
        });
        session = undefined;
        role = "";
    };

    /// Discard what the relay still holds, freeing its message buffers.
    static _drop_relay_events = function() {
        relay.poll();
        relay.poll();
    };

    /// Take the relay's events. A connection refused before WELCOME (most often an expired
    /// ticket) gets one fresh ticket quietly; a close that is not retried tells gm48.net.
    static _take_relay_events = function() {
        var _events = relay.poll();
        for (var _i = array_length(_events) - 1; _i >= 0; --_i) {
            var _event = _events[_i];
            if (_event.type != "closed" || is_undefined(session)) continue;
            // GameMaker does not report the relay's close code, so a connection that dies
            // before WELCOME is treated like an expired ticket too.
            var _refused = _event.code == 4002 || _event.code == 4003 || _event.code == 4005 || !gm48_field(_event, "welcomed", true);
            if (_refused && !_ticket_retried && _state == GM48_MATCH_JOINING) {
                _ticket_retried = true;
                array_delete(_events, _i, 1);
                _request_seat(_call, "POST", _path("/" + session.id + "/join"), "{}");
                continue;
            }
            // The match is over for this player: say so on gm48.net and free the lobby.
            _tell_left();
        }
        return _events;
    };

    /// One relay event as hub events.
    static _relay_event = function(_event) {
        if (_state == "") return;
        switch (_event.type) {
            case "welcome":
                for (var _i = 0; _i < array_length(relay.peers); ++_i) _seen[$ string(relay.peers[_i].slot)] = relay.peers[_i];
                _state = gm48_field(session, "status", "") == "playing" ? GM48_MATCH_PLAYING : GM48_MATCH_LOBBY;
                _client._emit({ type: GM48_EVENT_MATCH_JOINED, match: match() });
                break;
            case "join":
                _seen[$ string(_event.peer.slot)] = _event.peer;
                if (_event.peer.slot == 0) _ending = undefined; // the host is back
                _client._emit({ type: GM48_EVENT_PLAYER_JOINED, player: _player(_event.peer) });
                break;
            case "leave": {
                if (_event.slot == relay.slot && _event.reason == "kicked") {
                    _ending = { reason: GM48_REASON_KICKED, message: gm48_relay_close_message(4010) };
                } else if (_event.slot == 0 && relay.slot != 0) {
                    _ending = { reason: GM48_REASON_CLOSED, message: gm48_relay_close_message(4007) };
                }
                if (_event.slot == relay.slot) break; // you: the match ends when the relay lets go
                var _reasons = { closed: GM48_REASON_LEFT, timed_out: GM48_REASON_TIMED_OUT, kicked: GM48_REASON_KICKED, replaced: GM48_REASON_REPLACED };
                var _reason = _reasons[$ _event.reason] ?? GM48_REASON_LEFT;
                _client._emit({ type: GM48_EVENT_PLAYER_LEFT, player: _player_at(_event.slot), reason: _reason });
                break;
            }
            case "message":
                if (_state != GM48_MATCH_JOINING && _event.size >= 1) _receive(_event.slot, _event.buffer, _event.size);
                break;
            case "closed":
                _closed(_event);
                break;
        }
    };

    /// A payload from another player, by its tag.
    static _receive = function(_from, _buffer, _size) {
        switch (buffer_peek(_buffer, 0, buffer_u8)) {
            case GM48_MP_BYTES: {
                var _bytes = buffer_create(max(1, _size - 1), buffer_fixed, 1);
                if (_size > 1) buffer_copy(_buffer, 1, _size - 1, _bytes, 0);
                _client._emit({ type: GM48_EVENT_BYTES, from: _from, player: _player_at(_from), buffer: _bytes, size: _size - 1 });
                if (buffer_exists(_bytes)) buffer_delete(_bytes);
                break;
            }
            case GM48_MP_DATA: {
                var _data = _parse(_buffer, _size);
                if (is_undefined(_data)) break;
                _client._emit({ type: GM48_EVENT_MESSAGE, from: _from, player: _player_at(_from), data: _data.value });
                break;
            }
            case GM48_MP_CONTROL: {
                var _control = _parse(_buffer, _size);
                if (is_undefined(_control) || !is_struct(_control.value)) break;
                if (gm48_field(_control.value, "kind", "") == "start" && _from == 0 && _state == GM48_MATCH_LOBBY) {
                    _state = GM48_MATCH_PLAYING;
                    _client._emit({ type: GM48_EVENT_MATCH_STARTED, match: match() });
                }
                break;
            }
        }
    };

    /// The JSON after the tag, as { value }, or undefined when it doesn't parse.
    static _parse = function(_buffer, _size) {
        var _text_buffer = buffer_create(_size, buffer_fixed, 1); // the tag's byte holds the end mark
        if (_size > 1) buffer_copy(_buffer, 1, _size - 1, _text_buffer, 0);
        buffer_poke(_text_buffer, _size - 1, buffer_u8, 0);
        var _text = buffer_peek(_text_buffer, 0, buffer_string);
        buffer_delete(_text_buffer);
        try {
            return { value: json_parse(_text) };
        } catch (_error) {
            return undefined;
        }
    };

    static _closed = function(_event) {
        var _joining = _state == GM48_MATCH_JOINING;
        _state = "";
        _spend();
        if (_joining) {
            var _reason = _event.message != "" ? _event.message : "Could not join the match.";
            message = _reason;
            _client._emit({ type: GM48_EVENT_FAILED, feature: "multiplayer", id: _call, reason: _reason });
            return;
        }
        var _end = _ending;
        _ending = undefined;
        if (is_undefined(_end)) {
            switch (_event.code) {
                case 4007: _end = { reason: GM48_REASON_CLOSED, message: _event.message }; break;
                case 4010: _end = { reason: GM48_REASON_KICKED, message: _event.message }; break;
                default:
                    _end = { reason: GM48_REASON_LOST, message: _event.message != "" ? _event.message : gm48_relay_close_message(0) };
            }
        }
        _client._emit({ type: GM48_EVENT_MATCH_ENDED, reason: _end.reason, message: _end.message });
    };

    /// Ask gm48.net for a seat. The same call as the one in progress sends nothing and
    /// returns true; a different one while in a match is refused. Asked while a seat the
    /// player left is still on its way, it waits for that reply. After the call failed or
    /// its match ended, the same call isn't sent again until a Step passes without it.
    static _seat = function(_name, _method, _path_text, _body, _code_text) {
        if (!_client.ready) return false;
        var _key = _name + " " + _path_text + " " + _body;
        var _waiting_for_left = busy && _abandoned;
        var _fn = _name == "host" ? "gm48_host" : "gm48_join";
        if (_state != "") {
            if (_key == _seat_key) return true;
            _client._problem("multiplayer:in_match:" + _fn, _fn + ": you're already in a match. Call gm48_leave first.");
            return false;
        }
        if (_waiting_for_left && is_struct(_held)) {
            if (_key == _seat_key) return true;
            _client._problem("multiplayer:held:" + _fn, _fn + ": the last call waits for the match you left to close. Call gm48_leave to cancel it.");
            return false;
        }
        if (_key == _spent_key) {
            // It failed, or its match ended: a call every Step doesn't ask again at once.
            _spent_seen = true;
            return false;
        }
        if (_waiting_for_left) {
            _held = { name: _name, method: _method, path: _path_text, body: _body, code: _code_text };
            _seat_key = _key;
            return true;
        }
        _say_pending(); // a match just left ends before the new one starts
        _ticket_retried = false;
        var _queued = _request_seat(_name, _method, _path_text, _body);
        if (_queued) {
            _seat_key = _key;
            _call = _name;
            _code = _code_text;
            _hosting = _name == "host";
            _abandoned = false;
            _ending = undefined;
            _seen = {};
            _state = GM48_MATCH_JOINING;
            message = "";
        }
        return _queued;
    };

    static _request_seat = function(_name, _method, _path_text, _body) {
        var _owner = self;
        var _queued = _client._request({
            kind: "session_seat", method: _method, path: _path_text, body: _body, content_type: "json",
            done: method({ owner: _owner }, function(_status, _data, _text) { owner._seated(_status, _data); }),
        });
        if (_queued) busy = true;
        return _queued;
    };

    static _seated = function(_status, _data) {
        busy = false;
        var _reply = gm48_field(_data, "data");
        var _relay = gm48_field(_reply, "relay");
        if ((_status == 200 || _status == 201) && is_struct(gm48_field(_reply, "session")) && is_struct(_relay)) {
            session = _reply.session;
            role = string(gm48_field(_relay, "role", "peer"));
            if (_abandoned) {
                _abandoned = false;
                _tell_left();
                _send_held();
                return;
            }
            relay.connect(_relay.url, _relay.ticket);
            return;
        }
        var _was_abandoned = _abandoned;
        _abandoned = false;
        if (_was_abandoned) { // nobody waits for this seat any more
            _send_held();
            return;
        }
        if (_state == GM48_MATCH_JOINING) _state = "";
        _spend();
        _fail(_call, _status, _data);
    };

    /// The seat call failed or its match ended: the same call isn't sent again until a
    /// Step passes without it.
    static _spend = function() {
        _spent_key = _seat_key;
        _spent_seen = true;
    };

    /// The seat asked for while a left one was on its way, now that its reply is handled.
    static _send_held = function() {
        if (!is_struct(_held)) return;
        var _next = _held;
        _held = undefined;
        _seat(_next.name, _next.method, _next.path, _next.body, _next.code);
    };

    static _started = function(_status, _data) {
        if (_state == "") return; // the player left before gm48.net answered
        var _session = gm48_field(_data, "data");
        if (_status != 200 || !is_struct(_session)) {
            _fail("start", _status, _data);
            return;
        }
        session = _session;
        if (_state != GM48_MATCH_LOBBY) return;
        _state = GM48_MATCH_PLAYING;
        var _json = json_stringify({ kind: "start" });
        var _payload = buffer_create(string_byte_length(_json) + 1, buffer_fixed, 1);
        buffer_write(_payload, buffer_u8, GM48_MP_CONTROL);
        buffer_write(_payload, buffer_text, _json);
        relay.send_to_all(_payload, buffer_tell(_payload));
        buffer_delete(_payload);
        _client._emit({ type: GM48_EVENT_MATCH_STARTED, match: match() });
    };

    static _session_reply = function(_name, _status, _data) {
        if (_state == "") return; // the player left before gm48.net answered
        var _session = gm48_field(_data, "data");
        if (_status == 200 && is_struct(_session)) {
            session = _session;
            return;
        }
        _fail(_name, _status, _data);
    };

    static _found = function(_status, _data) {
        var _rows = gm48_field(_data, "data");
        if (_status != 200 || !is_array(_rows)) {
            _fail("find", _status, _data);
            return;
        }
        sessions = _rows;
        var _matches = [];
        for (var _i = 0; _i < array_length(_rows); ++_i) {
            var _row = _rows[_i];
            array_push(_matches, {
                id: gm48_field(_row, "id"),
                host_name: string(gm48_field(gm48_field(_row, "host", {}), "name", "")),
                player_count: gm48_field(_row, "player_count", 0),
                max_players: gm48_field(_row, "max_players", 0),
                metadata: gm48_field(_row, "metadata", {}),
            });
        }
        _client._emit({ type: GM48_EVENT_MATCHES, matches: _matches });
    };

    /// A call gm48.net refused, as message and a failed event.
    static _fail = function(_name, _status, _data) {
        if (_status == 403) {
            // A refusal is the setup's fault: the developer hears what to fix, the player a plain sentence.
            _client._problem("multiplayer:refused", "gm48.net refused a multiplayer call. Check that modules.multiplayer is true in gm48_game and that its Game ID and Client ID come from this game's page on gm48.net.");
        }
        message = _failure(_status, _data);
        _client._emit({ type: GM48_EVENT_FAILED, feature: "multiplayer", id: _name, reason: message });
    };

    static _failure = function(_status, _data) {
        if (_status == 403) return "Online play isn't available for this game right now.";
        var _text = gm48_field(_data, "message", "");
        if (is_string(_text) && _text != "") return _text;
        if (_status == 0) return "Could not reach gm48.net. Try again.";
        return "gm48.net couldn't do that right now. Try again.";
    };

    static _path = function(_suffix) {
        return "games/" + string(_client.config.game_id) + "/sessions" + _suffix;
    };

    static _network_event = function(_map) {
        relay.network_event(_map);
    };

    /// Say the events kept for the next Step now.
    static _say_pending = function() {
        var _said = _pending;
        _pending = [];
        for (var _i = 0; _i < array_length(_said); ++_i) _client._emit(_said[_i]);
    };

    static _step = function() {
        // A declined call may open sign-in again once a Step passes without it.
        if (!_declined_seen) _declined_key = "";
        _declined_seen = false;
        if (!_spent_seen) _spent_key = "";
        _spent_seen = false;
        _say_pending();
        relay.step();
        var _events = _take_relay_events();
        for (var _i = 0; _i < array_length(_events); ++_i) _relay_event(_events[_i]);
    };

    /// Host or join now when signed in. Signed out, open sign-in and do it once the player
    /// signs in; without the package's screens, say that sign-in comes first. Safe every Step:
    /// the same call again while sign-in is open changes nothing, and once the player closes
    /// sign-in, that call doesn't open it again until a Step passes without it.
    /// @param {String} _action "host", "join" or "join_code"
    /// @param {Any} _argument What that call takes.
    static _when_signed_in = function(_action, _argument) {
        if (_client.ready) {
            _after_sign_in = undefined;
            return _run(_action, _argument);
        }
        if (!is_struct(_client.ui)) {
            _client._problem("multiplayer:signed_out", "Sign the player in first (gm48_sign_in).");
            return false;
        }
        var _key = _action + " " + json_stringify(_argument);
        if (_key == _declined_key) {
            _declined_seen = true;
            return false;
        }
        if (!is_undefined(_after_sign_in)) {
            if (_after_sign_in.key == _key) return true; // sign-in is already open for it
            var _fn = _action == "host" ? "gm48_host" : "gm48_join";
            _client._problem("multiplayer:waiting_sign_in:" + _fn, _fn + ": waiting for the player to sign in for the last call. Call gm48_leave to cancel it.");
            return false;
        }
        _after_sign_in = { action: _action, argument: _argument, key: _key };
        _client.ui.open_sign_in();
        return true;
    };

    /// Drop the call waiting for sign-in, with a failed event, unless the player signed in.
    static _drop_sign_in_call = function() {
        if (_client.ready || is_undefined(_after_sign_in)) return;
        var _dropped = _after_sign_in;
        _after_sign_in = undefined;
        _declined_key = _dropped.key;
        _declined_seen = true;
        message = "Sign in to play online.";
        _client._emit({ type: GM48_EVENT_FAILED, feature: "multiplayer", id: _dropped.action, reason: message });
    };

    static _run = function(_action, _argument) {
        switch (_action) {
            case "host": return host(_argument);
            case "join": return join(_argument);
            case "join_code": return join_code(_argument);
        }
        return false;
    };

    static _on_signed_in = function() {
        if (is_undefined(_after_sign_in)) return;
        var _next = _after_sign_in;
        _after_sign_in = undefined;
        _run(_next.action, _next.argument);
    };

    static _on_signed_out = function() {
        var _was_in_room = _state == GM48_MATCH_LOBBY || _state == GM48_MATCH_PLAYING;
        if (_state == GM48_MATCH_JOINING) _abandoned = true; // a late seat reply connects nothing
        _held = undefined;
        relay.close();
        _drop_relay_events();
        session = undefined;
        role = "";
        sessions = [];
        busy = false;
        _state = "";
        if (_was_in_room) array_push(_pending, { type: GM48_EVENT_MATCH_ENDED, reason: GM48_REASON_LEFT, message: "You left the match." });
    };

    static retry = function() {};
}
