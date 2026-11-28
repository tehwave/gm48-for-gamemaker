/// @description Lobby keys, the join code, and the match.
var _multiplayer = example_module("multiplayer");
if (!is_struct(_multiplayer)) {
    if (keyboard_check_pressed(vk_escape)) room_goto(rm_start);
    exit;
}
var _relay = _multiplayer.relay;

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
            _multiplayer.send_bytes(_buffer, buffer_tell(_buffer));
            buffer_delete(_buffer);
        }
    } else if (_dx != 0 || _dy != 0) {
        var _input = buffer_create(2, buffer_fixed, 1);
        buffer_write(_input, buffer_s8, _dx);
        buffer_write(_input, buffer_s8, _dy);
        _multiplayer.send_bytes(_input, 2);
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
