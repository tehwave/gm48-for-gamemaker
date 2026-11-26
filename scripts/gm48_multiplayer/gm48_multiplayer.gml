/// Online multiplayer for global.gm48. Turn on modules.multiplayer in gm48_config.
///
/// Host with host({ topology: "host", max_players: 4 }) or join with join_code("K7PQ2M").
/// gm48.net answers with a seat and the relay connects at once. Then call poll() every
/// Step and send through relay (see gm48_relay). session holds the lobby: join_code,
/// players, status. message explains the last failure in a sentence.
///
/// @param {Struct.GM48} _core
function GM48Multiplayer(_core) constructor {
    _client = _core;
    sessions = [];          // open sessions from list()
    session = undefined;    // the session you are in
    relay = new GM48Relay();
    busy = false;           // true while gm48.net answers host, join or join_code
    role = "";              // "host" or "peer", from gm48.net's reply
    message = "";
    _ticket_retried = false;

    /// List the game's open sessions into sessions.
    static list = function() {
        var _owner = self;
        return _client._request({
            kind: "sessions", method: "GET", path: _path(""), body: "", content_type: "",
            done: method({ owner: _owner }, function(_status, _data, _text) { owner._listed(_status, _data); }),
        });
    };

    /// Create a session and take the host seat.
    /// @param {Struct} _options { topology: "host" or "mesh", max_players (2 to 16), visibility: "public" or "private", metadata }
    static host = function(_options) {
        var _body = {
            topology: gm48_field(_options, "topology", "host"),
            client_version: "gm48-for-gamemaker/" + GM48_VERSION,
        };
        if (variable_struct_exists(_options, "max_players")) _body.max_players = _options.max_players;
        if (variable_struct_exists(_options, "visibility")) _body.visibility = _options.visibility;
        if (variable_struct_exists(_options, "metadata")) _body.metadata = _options.metadata;
        return _seat("POST", _path(""), json_stringify(_body), true);
    };

    /// Join a session from sessions by its ID.
    /// @param {String} _session_id
    static join = function(_session_id) {
        return _seat("POST", _path("/" + _session_id + "/join"), "{}", true);
    };

    /// Join a session by the six-character code its host shares.
    /// @param {String} _code
    static join_code = function(_code) {
        if (!is_string(_code) || string_length(_code) != 6) {
            message = "Join codes have six characters.";
            return false;
        }
        return _seat("POST", _path("/join"), json_stringify({ join_code: string_upper(_code) }), true);
    };

    /// Host only: change the session, such as { status: "playing" } when the match starts.
    /// @param {Struct} _fields
    static update = function(_fields) {
        if (is_undefined(session)) return false;
        var _owner = self;
        return _client._request({
            kind: "session_update", method: "PATCH", path: _path("/" + session.id), body: json_stringify(_fields), content_type: "json",
            done: method({ owner: _owner }, function(_status, _data, _text) { owner._session_reply(_status, _data); }),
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
            done: method({ owner: _owner }, function(_status, _data, _text) { owner._session_reply(_status, _data); }),
        });
    };

    /// Leave the session. The host closes it for everyone. gm48.net hears first, then the
    /// relay socket closes: GameMaker sends no WebSocket close frame, so the order matters.
    static leave = function() {
        if (is_undefined(session)) return false;
        _tell_left();
        relay.close();
        return true;
    };

    /// Tell gm48.net this player is out (the host closes the session), then forget it.
    static _tell_left = function() {
        var _hosting = role == "host";
        _client._request({
            kind: "session_leave", method: _hosting ? "DELETE" : "POST",
            path: _path("/" + session.id + (_hosting ? "" : "/leave")), body: "", content_type: "",
            done: function(_status, _data, _text) {},
        });
        session = undefined;
        role = "";
    };

    /// Take the relay's events. Call once per Step. A connection refused before WELCOME (most
    /// often an expired ticket) gets one fresh ticket quietly; anything else reaches your game.
    static poll = function() {
        var _events = relay.poll();
        for (var _i = array_length(_events) - 1; _i >= 0; --_i) {
            var _event = _events[_i];
            if (_event.type != "closed" || is_undefined(session)) continue;
            // GameMaker does not report the relay's close code, so a connection that dies
            // before WELCOME is treated like an expired ticket too.
            var _refused = _event.code == 4002 || _event.code == 4003 || _event.code == 4005 || !gm48_field(_event, "welcomed", true);
            if (_refused && !_ticket_retried) {
                _ticket_retried = true;
                array_delete(_events, _i, 1);
                _seat("POST", _path("/" + session.id + "/join"), "{}", false);
                continue;
            }
            // The match is over for this player: say so on gm48.net and free the lobby.
            _tell_left();
        }
        return _events;
    };

    static _seat = function(_method, _path_text, _body, _fresh) {
        if (!_client.ready) return false;
        if (_fresh) _ticket_retried = false;
        var _owner = self;
        var _queued = _client._request({
            kind: "session_seat", method: _method, path: _path_text, body: _body, content_type: "json",
            done: method({ owner: _owner }, function(_status, _data, _text) { owner._seated(_status, _data); }),
        });
        if (_queued) {
            busy = true;
            message = "";
        }
        return _queued;
    };

    static _seated = function(_status, _data) {
        busy = false;
        var _reply = gm48_field(_data, "data");
        var _relay = gm48_field(_reply, "relay");
        if ((_status == 200 || _status == 201) && is_struct(gm48_field(_reply, "session")) && is_struct(_relay)) {
            session = _reply.session;
            role = string(gm48_field(_relay, "role", "peer"));
            relay.connect(_relay.url, _relay.ticket);
            return;
        }
        message = _failure(_status, _data);
    };

    static _session_reply = function(_status, _data) {
        var _session = gm48_field(_data, "data");
        if (_status == 200 && is_struct(_session)) {
            session = _session;
            return;
        }
        message = _failure(_status, _data);
    };

    static _listed = function(_status, _data) {
        var _rows = gm48_field(_data, "data");
        if (_status == 200 && is_array(_rows)) {
            sessions = _rows;
            return;
        }
        message = _failure(_status, _data);
    };

    static _failure = function(_status, _data) {
        var _text = gm48_field(_data, "message", "");
        if (is_string(_text) && _text != "") return _text;
        if (_status == 0) return "Could not reach gm48.net. Try again.";
        if (_status == 403) return "This game can't use multiplayer yet. Turn on modules.multiplayer in gm48_config.";
        return "gm48.net couldn't do that right now. Try again.";
    };

    static _path = function(_suffix) {
        return "games/" + string(_client.config.game_id) + "/sessions" + _suffix;
    };

    static _network_event = function(_map) {
        relay.network_event(_map);
    };

    static _step = function() {
        relay.step();
    };

    static _on_signed_in = function() {};

    static _on_signed_out = function() {
        relay.close();
        session = undefined;
        sessions = [];
        busy = false;
    };

    static retry = function() {};
}
