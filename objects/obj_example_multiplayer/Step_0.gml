/// @description Lobby keys, the join code, and the match.
var _multiplayer = example_module("multiplayer");
if (!is_struct(_multiplayer)) {
    if (keyboard_check_pressed(vk_escape)) room_goto(rm_start);
    exit;
}
var _relay = _multiplayer.relay;

// Relay events: who is here and what they sent.
var _events = _multiplayer.poll();
for (var _i = 0; _i < array_length(_events); ++_i) {
    var _event = _events[_i];
    switch (_event.type) {
        case "leave":
            variable_struct_remove(players, string(_event.slot));
            break;
        case "message":
            if (_relay.slot == 0 && _event.size >= 2) {
                // Host: a peer's input, two signed bytes.
                var _player = players[$ string(_event.slot)];
                if (is_struct(_player)) {
                    _player.x = clamp(_player.x + buffer_peek(_event.buffer, 0, buffer_s8) * 4, 160, 1120);
                    _player.y = clamp(_player.y + buffer_peek(_event.buffer, 1, buffer_s8) * 4, 190, 560);
                }
            } else if (_relay.slot != 0 && _event.size >= 1) {
                // Peer: every position from the host.
                var _count = buffer_peek(_event.buffer, 0, buffer_u8);
                for (var _p = 0; _p < _count && 1 + _p * 5 + 5 <= _event.size; ++_p) {
                    var _offset = 1 + _p * 5;
                    players[$ string(buffer_peek(_event.buffer, _offset, buffer_u8))] = {
                        x: buffer_peek(_event.buffer, _offset + 1, buffer_u16),
                        y: buffer_peek(_event.buffer, _offset + 3, buffer_u16),
                    };
                }
            }
            break;
        case "closed":
            notice = _event.message;
            players = {};
            break;
    }
}

// Everyone the relay lists gets a square.
for (var _i = 0; _i < array_length(_relay.peers); ++_i) {
    var _key = string(_relay.peers[_i].slot);
    if (!variable_struct_exists(players, _key)) players[$ _key] = { x: 320 + _relay.peers[_i].slot * 120, y: 380 };
}

if (typing) {
    code = string_upper(string_copy(string_lettersdigits(keyboard_string), 1, 6));
    if (keyboard_check_pressed(vk_enter) && string_length(code) == 6) {
        _multiplayer.join_code(code);
        typing = false;
        notice = "";
    }
    if (keyboard_check_pressed(vk_escape)) typing = false;
    exit;
}

if (_relay.state == "welcomed") {
    var _dx = keyboard_check(vk_right) - keyboard_check(vk_left);
    var _dy = keyboard_check(vk_down) - keyboard_check(vk_up);
    if (_relay.slot == 0) {
        var _me = players[$ "0"];
        if (is_struct(_me)) {
            _me.x = clamp(_me.x + _dx * 4, 160, 1120);
            _me.y = clamp(_me.y + _dy * 4, 190, 560);
        }
        send_timer += 1;
        if (send_timer >= 2) {
            send_timer = 0;
            var _slots = variable_struct_get_names(players);
            var _buffer = buffer_create(1 + array_length(_slots) * 5, buffer_fixed, 1);
            buffer_write(_buffer, buffer_u8, array_length(_slots));
            for (var _i = 0; _i < array_length(_slots); ++_i) {
                var _player = players[$ _slots[_i]];
                buffer_write(_buffer, buffer_u8, real(_slots[_i]));
                buffer_write(_buffer, buffer_u16, round(_player.x));
                buffer_write(_buffer, buffer_u16, round(_player.y));
            }
            _relay.send_to_all(_buffer, buffer_tell(_buffer));
            buffer_delete(_buffer);
        }
    } else if (_dx != 0 || _dy != 0) {
        var _input = buffer_create(2, buffer_fixed, 1);
        buffer_write(_input, buffer_s8, _dx);
        buffer_write(_input, buffer_s8, _dy);
        _relay.send_to_host(_input, 2);
        buffer_delete(_input);
    }
    if (keyboard_check_pressed(ord("L"))) {
        _multiplayer.leave();
        players = {};
    }
    exit;
}

if (is_undefined(_multiplayer.session) && !_multiplayer.busy) {
    if (keyboard_check_pressed(ord("H"))) {
        _multiplayer.host({ topology: "host", max_players: 4 });
        notice = "";
    }
    if (keyboard_check_pressed(ord("J"))) {
        typing = true;
        keyboard_string = "";
        code = "";
    }
    if (keyboard_check_pressed(vk_escape)) room_goto(rm_start);
}
