/// Achievements for global.gm48. Turn on modules.achievements in gm48_config.
///
/// Call award(uuid) from gameplay when the condition is met; it is safe to call every Step
/// while the condition stays true. Show earned(uuid) only after the server confirms it.
/// items lists every achievement: uuid, name, description, earned.
/// Copy each achievement's UUID from your game's dashboard on gm48.net.
///
/// @param {Struct.GM48} _core
function GM48Achievements(_core) constructor {
    _client = _core;
    items = [];
    _pending = [];
    _failed = [];
    _loading = false;
    _retry_after = 0;

    /// @param {String} _uuid
    static find = function(_uuid) {
        for (var _i = 0; _i < array_length(items); ++_i) {
            if (items[_i].uuid == _uuid) return _i;
        }
        return -1;
    };

    /// True only after gm48.net confirmed the award.
    /// @param {String} _uuid
    static earned = function(_uuid) {
        var _index = find(_uuid);
        return _index >= 0 && items[_index].earned;
    };

    /// @param {String} _uuid
    static pending = function(_uuid) {
        return array_contains(_pending, _uuid);
    };

    /// True after a failed award, until retry() or sign-out.
    /// @param {String} _uuid
    static failed = function(_uuid) {
        return array_contains(_failed, _uuid);
    };

    /// Reload the achievements and which ones the player has. Call from a button, not every Step.
    static refresh = function() {
        if (!_client.ready || _loading) return false;
        var _owner = self; // a struct literal's self is the literal, not this module
        _loading = _client._request({
            kind: "achievement_catalog", method: "GET", path: "games/" + string(_client.config.game_id) + "/achievements",
            body: "", content_type: "",
            done: method({ owner: _owner }, function(_status, _data, _text) { owner._catalog(_status, _data); }),
        });
        return _loading;
    };

    /// Award an achievement to the signed-in player. Returns true when it is earned or on its way.
    /// Failures wait for retry(), so a Step event cannot send a failing award every frame.
    /// @param {String} _uuid
    static award = function(_uuid) {
        if (!_client.ready || array_length(items) == 0) return false;
        if (earned(_uuid) || pending(_uuid)) return true;
        if (failed(_uuid)) return false;
        if (find(_uuid) < 0 || !gm48_uuid(_uuid)) {
            _fail(_uuid, "That achievement UUID isn't in this game. Copy it from your game's dashboard on gm48.net.");
            return false;
        }
        var _owner = self;
        var _queued = _client._request({
            kind: "achievement_award", method: "POST", path: "game-achievements/" + _uuid + "/award",
            body: "", content_type: "",
            done: method({ owner: _owner, uuid: _uuid }, function(_status, _data, _text) { owner._awarded(uuid, _status, _data); }),
        });
        if (_queued) array_push(_pending, _uuid);
        return _queued;
    };

    /// Send failed awards again and reload. Call from a Retry button.
    static retry = function() {
        if (_client._now() < _retry_after) return;
        var _previous = _failed;
        _failed = [];
        _client.last_error = "";
        refresh();
        for (var _i = 0; _i < array_length(_previous); ++_i) award(_previous[_i]);
    };

    static _catalog = function(_status, _data) {
        var _rows = gm48_field(_data, "data");
        if (_status != 200 || !is_array(_rows)) {
            _loading = false;
            _client.last_error = "Could not load achievements. Try again.";
            return;
        }
        var _items = [];
        for (var _i = 0; _i < array_length(_rows); ++_i) {
            var _row = _rows[_i];
            var _uuid = gm48_field(_row, "uuid", "");
            if (!gm48_uuid(_uuid)) continue;
            array_push(_items, {
                uuid: _uuid,
                name: string(gm48_field(_row, "name", "")),
                description: string(gm48_field(_row, "description", "")),
                earned: earned(_uuid),
            });
        }
        items = _items;
        var _owner = self;
        _client._request({
            kind: "achievement_owned", method: "GET", path: "games/" + string(_client.config.game_id) + "/achievements/me",
            body: "", content_type: "",
            done: method({ owner: _owner }, function(_status, _data, _text) { owner._owned(_status, _data); }),
        });
    };

    static _owned = function(_status, _data) {
        _loading = false;
        var _rows = gm48_field(_data, "data");
        if (_status != 200 || !is_array(_rows)) {
            _client.last_error = "Could not load your achievements. Try again.";
            return;
        }
        var _owned = [];
        for (var _i = 0; _i < array_length(_rows); ++_i) array_push(_owned, gm48_field(_rows[_i], "uuid", ""));
        for (var _i = 0; _i < array_length(items); ++_i) {
            items[_i].earned = array_contains(_owned, items[_i].uuid);
            if (items[_i].earned) _clear_failed(items[_i].uuid);
        }
    };

    static _awarded = function(_uuid, _status, _data) {
        var _index = array_get_index(_pending, _uuid);
        if (_index >= 0) array_delete(_pending, _index, 1);
        if (_status == 200 || _status == 201 || _status == 409) {
            var _item = find(_uuid);
            if (_item >= 0) {
                items[_item].earned = true;
                _client.message = "Earned: " + items[_item].name;
            }
            _clear_failed(_uuid);
            return;
        }
        var _reason = "Could not reach gm48.net. Retry when you're ready.";
        if (_status == 403) _reason = "gm48.net refused the award. Check that modules.achievements is on and the achievement belongs to this game.";
        if (_status == 404) _reason = "That achievement no longer exists on gm48.net.";
        if (_status == 429) {
            _reason = "Too many requests. Wait ten seconds, then retry.";
            _retry_after = _client._now() + 10000;
        }
        _fail(_uuid, _reason);
    };

    static _fail = function(_uuid, _reason) {
        _client.last_error = _reason;
        if (!array_contains(_failed, _uuid)) array_push(_failed, _uuid);
    };

    static _clear_failed = function(_uuid) {
        var _index = array_get_index(_failed, _uuid);
        if (_index >= 0) array_delete(_failed, _index, 1);
    };

    static _on_signed_in = function() {
        refresh();
    };

    static _on_signed_out = function() {
        items = [];
        _pending = [];
        _failed = [];
        _loading = false;
    };

    static _step = function() {};
}
