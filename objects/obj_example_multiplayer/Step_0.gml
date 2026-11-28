/// @description Lobby keys, the join code, and the match.
if (!is_struct(example_module("multiplayer"))) {
    if (keyboard_check_pressed(vk_escape)) room_goto(rm_start);
    exit;
}
if (gm48_wants_input()) exit; // the sign-in screen is open

if (typing) {
    code = string_upper(string_copy(string_lettersdigits(keyboard_string), 1, 6));
    if (keyboard_check_pressed(vk_enter) && string_length(code) == 6) {
        // Signed out, this opens sign-in and joins once the player has signed in.
        gm48_join(code);
        typing = false;
        notice = "";
    }
    if (keyboard_check_pressed(vk_escape)) typing = false;
    exit;
}

var _match = gm48_match();
if (is_undefined(_match)) {
    if (keyboard_check_pressed(ord("H"))) {
        gm48_host({ max_players: 4 }); // friends join with the code it shows
        notice = "";
    }
    if (keyboard_check_pressed(ord("J"))) {
        typing = true;
        keyboard_string = "";
        code = "";
    }
    if (keyboard_check_pressed(vk_escape)) room_goto(rm_start);
    exit;
}
if (_match.state == GM48_MATCH_JOINING) {
    if (keyboard_check_pressed(vk_escape)) gm48_leave();
    exit;
}

// In the match.
var _dx = keyboard_check(vk_right) - keyboard_check(vk_left);
var _dy = keyboard_check(vk_down) - keyboard_check(vk_up);
if (_match.host) {
    var _me = players[$ string(_match.slot)];
    if (is_struct(_me)) {
        _me.x = clamp(_me.x + _dx * 4, 160, 1120);
        _me.y = clamp(_me.y + _dy * 4, 190, 560);
    }
    send_timer += 1;
    if (send_timer >= 2) {
        send_timer = 0;
        var _slots = variable_struct_get_names(players);
        var _list = [];
        for (var _i = 0; _i < array_length(_slots); ++_i) {
            var _player = players[$ _slots[_i]];
            array_push(_list, { slot: real(_slots[_i]), x: round(_player.x), y: round(_player.y) });
        }
        gm48_send({ players: _list });
    }
} else if (_dx != 0 || _dy != 0) {
    gm48_send({ dx: _dx, dy: _dy });
}
if (keyboard_check_pressed(ord("L"))) {
    gm48_leave();
    players = {};
}
