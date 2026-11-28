/// @description Host or join a match, then move a square around together.
// The host is the authority: peers send their input, the host moves everyone and sends
// every position back. That keeps the example short; your game can choose differently.
typing = false;
code = "";
players = {};       // slot (as a string) => { x, y }
send_timer = 0;
notice = "";

// What happens in the match arrives as events. A message's buffer lives only for the call.
var _multiplayer = example_module("multiplayer");
if (is_struct(_multiplayer)) {
    var _owner = { owner: id };
    global.gm48.on(GM48_EVENT_PLAYER_LEFT, method(_owner, function(_event) {
        if (instance_exists(owner)) variable_struct_remove(owner.players, string(_event.player.slot));
    }));
    global.gm48.on(GM48_EVENT_MATCH_ENDED, method(_owner, function(_event) {
        if (!instance_exists(owner)) return;
        owner.notice = _event.message;
        owner.players = {};
    }));
    global.gm48.on(GM48_EVENT_BYTES, method(_owner, function(_event) {
        if (!instance_exists(owner)) return;
        with (owner) {
            var _match = global.gm48.multiplayer.match();
            if (is_undefined(_match)) return;
            if (_match.host && _event.size >= 2) {
                // Host: a player's input, two signed bytes.
                var _player = players[$ string(_event.from)];
                if (is_struct(_player)) {
                    _player.x = clamp(_player.x + buffer_peek(_event.buffer, 0, buffer_s8) * 4, 160, 1120);
                    _player.y = clamp(_player.y + buffer_peek(_event.buffer, 1, buffer_s8) * 4, 190, 560);
                }
            } else if (!_match.host && _event.size >= 1) {
                // Player: every position from the host.
                var _count = buffer_peek(_event.buffer, 0, buffer_u8);
                for (var _p = 0; _p < _count && 1 + _p * 5 + 5 <= _event.size; ++_p) {
                    var _offset = 1 + _p * 5;
                    players[$ string(buffer_peek(_event.buffer, _offset, buffer_u8))] = {
                        x: buffer_peek(_event.buffer, _offset + 1, buffer_u16),
                        y: buffer_peek(_event.buffer, _offset + 3, buffer_u16),
                    };
                }
            }
        }
    }));
}
