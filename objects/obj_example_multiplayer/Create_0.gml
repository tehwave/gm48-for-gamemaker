/// @description Host or join a match, then move a square around together.
// The host is the authority: players send their input as { dx, dy }, the host moves everyone
// and sends every position back as { players: [{ slot, x, y }] }. That keeps the example
// short; your game can choose differently.
typing = false;
code = "";
players = {};       // slot (as a string) => { x, y }
send_timer = 0;
notice = "";
listeners = [];     // gm48_on handles, removed in Clean Up

/// A square for a player who has none yet.
place = function(_slot) {
    var _key = string(_slot);
    if (!variable_struct_exists(players, _key)) players[$ _key] = { x: 320 + _slot * 120, y: 380 };
};

if (!is_struct(example_module("multiplayer"))) exit;

// What happens in the match arrives as events.
array_push(listeners, gm48_on(GM48_EVENT_MATCH_JOINED, function(_event) {
    notice = "";
    players = {};
    for (var _i = 0; _i < array_length(_event.match.players); ++_i) place(_event.match.players[_i].slot);
}));
array_push(listeners, gm48_on(GM48_EVENT_PLAYER_JOINED, function(_event) {
    place(_event.player.slot);
}));
array_push(listeners, gm48_on(GM48_EVENT_PLAYER_LEFT, function(_event) {
    variable_struct_remove(players, string(_event.player.slot));
}));
array_push(listeners, gm48_on(GM48_EVENT_MATCH_ENDED, function(_event) {
    notice = _event.message;
    players = {};
}));
array_push(listeners, gm48_on(GM48_EVENT_FAILED, function(_event) {
    if (_event.feature == "multiplayer") notice = _event.reason;
}));
array_push(listeners, gm48_on(GM48_EVENT_MESSAGE, function(_event) {
    var _match = gm48_match();
    if (is_undefined(_match) || !is_struct(_event.data)) return;
    var _data = _event.data;
    if (_match.host) {
        // A player's input.
        var _player = players[$ string(_event.from)];
        var _dx = _data[$ "dx"];
        var _dy = _data[$ "dy"];
        if (is_struct(_player) && is_numeric(_dx) && is_numeric(_dy)) {
            _player.x = clamp(_player.x + clamp(_dx, -1, 1) * 4, 160, 1120);
            _player.y = clamp(_player.y + clamp(_dy, -1, 1) * 4, 190, 560);
        }
    } else if (is_array(_data[$ "players"])) {
        // Every position, from the host.
        var _list = _data.players;
        players = {};
        for (var _i = 0; _i < array_length(_list); ++_i) {
            var _each = _list[_i];
            if (is_struct(_each) && is_numeric(_each[$ "slot"]) && is_numeric(_each[$ "x"]) && is_numeric(_each[$ "y"])) {
                players[$ string(_each.slot)] = { x: _each.x, y: _each.y };
            }
        }
    }
}));
