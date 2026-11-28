/// Leaderboards for global.gm48. Turn on modules.leaderboards in gm48_game.
///
/// Read global.gm48.leaderboards.board(id) to draw a leaderboard. Its fields:
///   name; rows, one page of [{ rank, user_id, player, value, is_you }] in the board's order;
///   page, pages, total; rank (the signed-in player's place, or undefined); you (their row,
///   even when it is on another page, or undefined); loading, sending, failed, and note (a
///   sentence to show the player, or "").
/// Pages load without a sign-in. Your game calls gm48_submit_score("Name", value), and
/// gm48_show_leaderboard("Name") draws all of this for you.
///
/// @param {Struct.GM48} _core
function GM48Leaderboards(_core) constructor {
    _client = _core;
    _boards = {};
    _from_hold = false; // the next submit comes from _held
    _held = []; // [{ id, value, meta }] the best score per board made while signed out
    _early = []; // [{ key, value, meta }] scores made before the catalog loaded, replayed when it arrives

    /// The state of one leaderboard. Safe to call every frame.
    /// @param {Real} _id
    static board = function(_id) {
        var _key = string(_id);
        if (!variable_struct_exists(_boards, _key)) {
            _boards[$ _key] = { id: _id, name: "", rows: [], page: 0, pages: 1, total: 0, rank: undefined, you: undefined, last_value: undefined, last_at: 0, loading: false, sending: false, failed: false, note: "" };
        }
        return _boards[$ _key];
    };

    /// Load one page of 8 scores. _page is a number from 1, or "me" for the page that holds
    /// the signed-in player (page 1 when signed out). Call it when a screen opens or the
    /// page changes, not every Step.
    /// @param {Real} _id
    /// @param {Real|String} _page
    /// @return {Bool}
    static load_page = function(_id, _page) {
        var _board = board(_id);
        _board.loading = _queue_page(_id, _page, false);
        return _board.loading;
    };

    static _queue_page = function(_id, _page, _for_you) {
        var _owner = self; // a struct literal's self is the literal, not this module
        var _job = {
            kind: "leaderboard_page", method: "GET", body: "", content_type: "",
            path: "games/" + string(_client.config.game_id) + "/leaderboards/" + string(_id) + "?page=" + string(_page),
            done: method({ owner: _owner, id: _id, for_you: _for_you }, function(_status, _data, _text) { owner._loaded(id, _status, _data, for_you); }),
        };
        return _client.ready ? _client._request(_job) : _client._request_public(_job);
    };

    /// Submit a score for the signed-in player. _board is the leaderboard's name as on
    /// gm48.net, or its ID. A value can be a number or text such as a time ("01:23"). Meta is
    /// an optional struct saved with the score. The same score again is sent once while the calls
    /// keep coming less than two seconds apart, so calling this every Step is safe. Before the catalog loads, the latest score per
    /// board waits and is sent when it arrives.
    /// @param {String|Real} _board
    /// @param {Real|String} _value
    /// @param {Struct|Undefined} [_meta]
    static submit = function(_board, _value, _meta = undefined) {
        var _was_held = _from_hold;
        _from_hold = false;
        if (!_client.catalog.loaded) {
            var _wanted = gm48_name_key(_board);
            var _entry = { key: _board, value: _value, meta: _meta };
            for (var _i = 0; _i < array_length(_early); ++_i) {
                if (gm48_name_key(_early[_i].key) == _wanted) {
                    _early[_i] = _entry;
                    return true;
                }
            }
            array_push(_early, _entry);
            return true;
        }
        var _found = _client.find_leaderboard(_board);
        if (!is_struct(_found)) {
            _client._unknown_name("gm48_submit_score", "leaderboard", _board);
            return false;
        }
        var _id = _found.id;
        // The same score again less than two seconds after the last call is the same run: safe to
        // call every Step. Each ignored call moves the window on, so a call every Step sends once.
        var _last = board(_id);
        var _now = _client._now();
        if (!_was_held && !is_undefined(_last.last_value) && string(_value) == _last.last_value && _now - _last.last_at < 2000) {
            _last.last_at = _now;
            return true;
        }
        _last.last_value = string(_value);
        _last.last_at = _now;
        if (!_client.ready) return _hold(_id, _value, _meta);
        var _owner = self; // a struct literal's self is the literal, not this module
        var _body = "value=" + gm48_url_encode(string(_value));
        if (is_struct(_meta)) _body += "&meta=" + gm48_url_encode(json_stringify(_meta));
        var _state = board(_id);
        var _queued = _client._request({
            kind: "leaderboard_submit", method: "POST", path: "leaderboards/" + string(_id) + "/scores", body: _body, content_type: "form",
            done: method({ owner: _owner, id: _id, value: _value, from_hold: _was_held }, function(_status, _data, _text) { owner._submitted(id, _status, _data, value, from_hold); }),
        });
        if (_queued) {
            _state.sending = true;
            _state.failed = false;
            _state.note = "";
        }
        return _queued;
    };

    /// The catalog arrived: send the scores made before it did.
    static _on_catalog = function() {
        var _waiting = _early;
        _early = [];
        for (var _i = 0; _i < array_length(_waiting); ++_i) submit(_waiting[_i].key, _waiting[_i].value, _waiting[_i].meta);
    };

    static _loaded = function(_id, _status, _data, _for_you) {
        var _board = board(_id);
        var _leaderboard = gm48_field(_data, "data");
        var _meta = gm48_field(_data, "meta");
        if (_status != 200 || !is_struct(_leaderboard) || !is_struct(_meta)) {
            if (!_for_you) {
                _board.loading = false;
                _fail(_board, _status, _data);
            }
            return;
        }
        var _rows = [];
        var _scores = gm48_field(_leaderboard, "scores", []);
        for (var _i = 0; is_array(_scores) && _i < array_length(_scores); ++_i) {
            var _user = gm48_field(_scores[_i], "user_id", 0);
            array_push(_rows, {
                rank: gm48_field(_scores[_i], "rank", 0),
                user_id: _user,
                player: string(gm48_field(_scores[_i], "player", "")),
                value: string(gm48_field(_scores[_i], "value", "")),
                is_you: _client.ready && _user == _client.user.id,
            });
        }
        var _yours = undefined;
        for (var _i = 0; _i < array_length(_rows); ++_i) if (_rows[_i].is_you) _yours = _rows[_i];
        if (_for_you) {
            // Only the player's row was wanted from this page.
            _board.you = _yours;
            return;
        }
        _board.loading = false;
        _board.failed = false;
        _board.name = string(gm48_field(_leaderboard, "name", _board.name));
        _board.rows = _rows;
        _board.page = gm48_field(_meta, "page", 1);
        _board.pages = max(1, gm48_field(_meta, "pages", 1));
        _board.total = gm48_field(_meta, "total", array_length(_rows));
        var _rank = gm48_field(_meta, "rank");
        _board.rank = is_real(_rank) || is_int64(_rank) ? _rank : undefined;
        _board.you = _yours;
        if (is_undefined(_yours) && !is_undefined(_board.rank)) {
            // The player is on another page: fetch it once and pin their row.
            var _per_page = max(1, gm48_field(_meta, "per_page", 8));
            _queue_page(_id, ((_board.rank - 1) div _per_page) + 1, true);
        }
    };

    /// Scores made while signed out, waiting for the player to sign in.
    /// @return {Array<Struct>} [{ id, value, meta }]
    static held = function() {
        return array_concat([], _held);
    };

    /// Keep the player's best signed-out score for a board in the catalog.
    static _hold = function(_id, _value, _meta) {
        var _board = _client.find_leaderboard(_id);
        if (is_undefined(_board)) return false;
        for (var _i = 0; _i < array_length(_held); ++_i) {
            if (_held[_i].id != _id) continue;
            var _new = gm48_score_number(_value), _old = gm48_score_number(_held[_i].value);
            // Text that isn't a number or a time can't be compared: the latest is kept.
            var _better = is_undefined(_new) || is_undefined(_old) || (_board.descending ? _new > _old : _new < _old);
            if (!_better) return true; // the better score already waits
            _held[_i] = { id: _id, value: _value, meta: _meta };
            _client._emit({ type: GM48_EVENT_SCORED, id: _id, name: _board.name, value: _value, held: true, from_hold: false });
            return true;
        }
        array_push(_held, { id: _id, value: _value, meta: _meta });
        _client._emit({ type: GM48_EVENT_SCORED, id: _id, name: _board.name, value: _value, held: true, from_hold: false });
        return true;
    };

    /// Send the held scores. The core calls this after sign-in, after held awards.
    static _send_held = function() {
        var _waiting = _held;
        _held = [];
        for (var _i = 0; _i < array_length(_waiting); ++_i) {
            _from_hold = true;
            submit(_waiting[_i].id, _waiting[_i].value, _waiting[_i].meta);
        }
    };

    static _submitted = function(_id, _status, _data, _value = undefined, _was_held = false) {
        var _board = board(_id);
        _board.sending = false;
        if (_status == 200) {
            _board.failed = false;
            if (is_struct(gm48_field(_data, "data"))) {
                var _entry = _client.find_leaderboard(_id);
                _client._emit({ type: GM48_EVENT_SCORED, id: _id, name: is_struct(_entry) ? _entry.name : "", value: _value, held: false, from_hold: _was_held });
            }
            // A kept better score answers 200 with no data and a message: show the player's best.
            _board.note = is_struct(gm48_field(_data, "data")) ? "" : string(gm48_field(_data, "message", ""));
            load_page(_id, "me");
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
        } else {
            switch (_status) {
                case 403: _board.note = "gm48.net refused this score."; break;
                case 404: _board.note = "That leaderboard doesn't exist on gm48.net."; break;
                case 422: _board.note = "The score is outside this leaderboard's limits."; break;
                case 429: _board.note = "Too many scores. Try again in a minute."; break;
                default: _board.note = "Could not reach gm48.net. Try again.";
            }
        }
        _client._emit({ type: GM48_EVENT_FAILED, feature: "leaderboards", id: _board.id, reason: _board.note });
    };

    static _on_signed_out = function() {
        var _keys = variable_struct_get_names(_boards);
        for (var _i = 0; _i < array_length(_keys); ++_i) {
            var _board = _boards[$ _keys[_i]];
            _board.rank = undefined;
            _board.you = undefined;
            _board.loading = false; // a reply from the ended session is dropped, so nothing would clear these
            _board.sending = false;
            _board.last_value = undefined; // the next player's same score is theirs to send
            _board.last_at = 0;
            for (var _r = 0; _r < array_length(_board.rows); ++_r) _board.rows[_r].is_you = false;
        }
    };

    // Hooks the core calls on every module. Leaderboards load only when your game asks.
    static _on_signed_in = function() {};
    static retry = function() {};
    static _step = function() {};
}
