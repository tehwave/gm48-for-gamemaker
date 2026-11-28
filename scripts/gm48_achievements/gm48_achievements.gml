/// Achievements for global.gm48. Turn on modules.achievements in gm48_game.
///
/// Your game calls gm48_award("Name"), which calls award() here. Pass the name (or the UUID)
/// when the player earns it; it is safe to call every Step while the condition stays true.
/// earned(uuid) is true only after gm48.net confirms it.
/// items lists every achievement from global.gm48.catalog: uuid, name, description, earned.
/// Use the name as it is on your game's gm48.net page; case and spacing do not matter.
///
/// @param {Struct.GM48} _core
function GM48Achievements(_core) constructor {
    _client = _core;
    items = [];
    _pending = [];
    _failed = [];
    _held = [];      // awarded while signed out, sent after sign-in
    _from_hold = []; // sent from _held, so the confirmation is not a new moment
    _early = [];     // awarded by name before the catalog loaded, replayed when it arrives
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

    /// Achievements awarded while signed out, waiting for the player to sign in.
    /// @return {Array<String>}
    static held = function() {
        return array_concat([], _held);
    };

    /// True after a failed award, until retry() or sign-out.
    /// @param {String} _uuid
    static failed = function(_uuid) {
        return array_contains(_failed, _uuid);
    };

    /// Reload which achievements the player has. Signing in calls this; call it from a
    /// button, not every Step. The achievements themselves come from global.gm48.catalog.
    static refresh = function() {
        if (!_client.ready || _loading) return false;
        var _owner = self; // a struct literal's self is the literal, not this module
        _loading = _client._request({
            kind: "achievement_owned", method: "GET", path: "games/" + string(_client.config.game_id) + "/achievements/me",
            body: "", content_type: "",
            done: method({ owner: _owner }, function(_status, _data, _text) { owner._owned(_status, _data); }),
        });
        return _loading;
    };

    /// Award an achievement to the signed-in player. Pass its name as on gm48.net, or its UUID.
    /// Returns true when it is earned, on its way, or waiting for the catalog to load.
    /// Failures wait for retry(), so a Step event cannot send a failing award every frame.
    /// @param {String} _achievement
    static award = function(_achievement) {
        var _key = string(_achievement);
        if (!_client.catalog.loaded) {
            // Wait for the catalog, once per achievement: it can't be told which one this is yet.
            var _wanted = gm48_name_key(_key);
            for (var _i = 0; _i < array_length(_early); ++_i) {
                if (gm48_name_key(_early[_i]) == _wanted) return true;
            }
            array_push(_early, _key);
            return true;
        }
        var _found = _client.find_achievement(_key);
        if (!is_struct(_found)) {
            _client._unknown_name("gm48_award", "achievement", _key);
            return false;
        }
        var _uuid = _found.uuid;
        if (!_client.ready) {
            // Signed out: keep it for this session and send it once the player signs in.
            if (!array_contains(_held, _uuid)) {
                array_push(_held, _uuid);
                _client._emit({ type: GM48_EVENT_EARNED, uuid: _uuid, name: _found.name, held: true, from_hold: false });
            }
            return true;
        }
        if (earned(_uuid) || pending(_uuid)) return true;
        if (failed(_uuid)) return false;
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

    /// The catalog arrived: list every achievement, keeping what is already known as earned.
    static _on_catalog = function() {
        var _items = [];
        var _rows = _client.catalog.achievements;
        for (var _i = 0; _i < array_length(_rows); ++_i) {
            array_push(_items, {
                uuid: _rows[_i].uuid,
                name: _rows[_i].name,
                description: _rows[_i].description,
                earned: earned(_rows[_i].uuid),
            });
        }
        items = _items;
        var _waiting = _early;
        _early = [];
        for (var _i = 0; _i < array_length(_waiting); ++_i) award(_waiting[_i]);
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
        // A held award stays marked as held until it lands, so a retry after a failure
        // doesn't show its toast a second time.
        var _hold_index = array_get_index(_from_hold, _uuid);
        var _was_held = _hold_index >= 0;
        if (_status == 200 || _status == 201 || _status == 409) {
            if (_was_held) array_delete(_from_hold, _hold_index, 1);
            var _item = find(_uuid);
            if (_item >= 0) {
                items[_item].earned = true;
                _client.message = "Earned: " + items[_item].name;
            }
            _clear_failed(_uuid);
            // 409 means the player already had it: nothing new to show, unless it was held,
            // whose held: true announcement waits for this one.
            if (_status != 409 || _was_held) _client._emit({ type: GM48_EVENT_EARNED, uuid: _uuid, name: _item >= 0 ? items[_item].name : "", held: false, from_hold: _was_held });
            return;
        }
        var _reason = "Could not reach gm48.net. Retry when you're ready.";
        if (_status == 403) {
            // A refusal is the setup's fault: the developer hears what to fix, the player a plain sentence.
            _client._problem("achievements:refused", "gm48.net refused an award. Check that modules.achievements is true in gm48_game and that the achievement belongs to this game.");
            _reason = "gm48.net couldn't save this achievement.";
        }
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
        _client._emit({ type: GM48_EVENT_FAILED, feature: "achievements", id: _uuid, reason: _reason });
    };

    static _clear_failed = function(_uuid) {
        var _index = array_get_index(_failed, _uuid);
        if (_index >= 0) array_delete(_failed, _index, 1);
    };

    static _on_signed_in = function() {
        refresh();
    };

    /// Send what was awarded while signed out. The core calls this after sign-in.
    static _send_held = function() {
        var _waiting = _held;
        _held = [];
        for (var _i = 0; _i < array_length(_waiting); ++_i) {
            array_push(_from_hold, _waiting[_i]);
            award(_waiting[_i]);
        }
    };

    static _on_signed_out = function() {
        for (var _i = 0; _i < array_length(items); ++_i) items[_i].earned = false;
        _pending = [];
        _failed = [];
        _loading = false;
    };

    static _step = function() {};
}
