/// Leaderboards for global.gm48. Turn on modules.leaderboards in gm48_config.
///
/// Read global.gm48.leaderboards.board(id) to draw a leaderboard. Its fields:
///   name, scores (in the leaderboard's order), mine (the player's scores),
///   loading, sending, failed, and note (a sentence to show the player, or "").
/// The leaderboard ID is on your game's dashboard on gm48.net.
///
/// @param {Struct.GM48} _core
function GM48Leaderboards(_core) constructor {
    _client = _core;
    _boards = {};

    /// The state of one leaderboard. Safe to call every frame.
    /// @param {Real} _id
    static board = function(_id) {
        var _key = string(_id);
        if (!variable_struct_exists(_boards, _key)) {
            _boards[$ _key] = { id: _id, name: "", scores: [], mine: [], loading: false, sending: false, failed: false, note: "" };
        }
        return _boards[$ _key];
    };

    /// Load a leaderboard's scores. Call it from a button or when a screen opens, not every Step.
    /// @param {Real} _id
    static load = function(_id) {
        var _owner = self; // a struct literal's self is the literal, not this module
        var _board = board(_id);
        _board.loading = _client._request({
            kind: "leaderboard", method: "GET", path: "leaderboards/" + string(_id), body: "", content_type: "",
            done: method({ owner: _owner, id: _id }, function(_status, _data, _text) { owner._loaded(id, _status, _data, false); }),
        });
        return _board.loading;
    };

    /// Load the signed-in player's own scores on a leaderboard.
    /// @param {Real} _id
    static load_mine = function(_id) {
        var _owner = self; // a struct literal's self is the literal, not this module
        var _board = board(_id);
        _board.loading = _client._request({
            kind: "leaderboard_mine", method: "GET", path: "leaderboards/" + string(_id) + "/me", body: "", content_type: "",
            done: method({ owner: _owner, id: _id }, function(_status, _data, _text) { owner._loaded(id, _status, _data, true); }),
        });
        return _board.loading;
    };

    /// Submit a score for the signed-in player. A value can be a number or text such as a
    /// time ("01:23"). Meta is an optional struct saved with the score.
    /// @param {Real} _id
    /// @param {Real|String} _value
    /// @param {Struct|Undefined} [_meta]
    static submit = function(_id, _value, _meta = undefined) {
        var _owner = self; // a struct literal's self is the literal, not this module
        var _body = "value=" + gm48_url_encode(string(_value));
        if (is_struct(_meta)) _body += "&meta=" + gm48_url_encode(json_stringify(_meta));
        var _board = board(_id);
        var _queued = _client._request({
            kind: "leaderboard_submit", method: "POST", path: "leaderboards/" + string(_id) + "/scores", body: _body, content_type: "form",
            done: method({ owner: _owner, id: _id }, function(_status, _data, _text) { owner._submitted(id, _status, _data); }),
        });
        if (_queued) {
            _board.sending = true;
            _board.failed = false;
            _board.note = "";
        }
        return _queued;
    };

    static _loaded = function(_id, _status, _data, _mine) {
        var _board = board(_id);
        _board.loading = false;
        var _leaderboard = gm48_field(_data, "data");
        if (_status == 200 && is_struct(_leaderboard)) {
            _board.name = string(gm48_field(_leaderboard, "name", _board.name));
            var _scores = gm48_field(_leaderboard, "scores", []);
            if (!is_array(_scores)) _scores = [];
            if (_mine) {
                _board.mine = _scores;
            } else {
                _board.scores = _scores;
            }
            _board.failed = false;
            return;
        }
        _fail(_board, _status, _data);
    };

    static _submitted = function(_id, _status, _data) {
        var _board = board(_id);
        _board.sending = false;
        if (_status == 200) {
            _board.failed = false;
            // A kept better score answers 200 with no data and a message: show the player's best.
            _board.note = is_struct(gm48_field(_data, "data")) ? "" : string(gm48_field(_data, "message", ""));
            load_mine(_id);
            return;
        }
        _fail(_board, _status, _data);
    };

    static _fail = function(_board, _status, _data) {
        _board.failed = true;
        // Prefer gm48.net's own sentence. Browser builds get refusals without a body, so the
        // status picks a sentence instead.
        var _message = gm48_field(_data, "message", "");
        if (is_string(_message) && _message != "" && (_status == 403 || _status == 422 || _status == 429)) {
            _board.note = _message;
            return;
        }
        switch (_status) {
            case 403: _board.note = "gm48.net refused this score."; break;
            case 404: _board.note = "That leaderboard doesn't exist. Check its ID on your game's dashboard."; break;
            case 422: _board.note = "The score is outside this leaderboard's limits."; break;
            case 429: _board.note = "Too many scores. Try again in a minute."; break;
            default: _board.note = "Could not reach gm48.net. Try again.";
        }
    };

    static _on_signed_out = function() {
        _boards = {};
    };

    // Hooks the core calls on every module. Leaderboards load only when your game asks.
    static _on_signed_in = function() {};
    static retry = function() {};
    static _step = function() {};
}
