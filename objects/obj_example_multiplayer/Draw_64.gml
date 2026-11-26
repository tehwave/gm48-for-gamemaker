/// @description The multiplayer screen.
example_screen("Multiplayer");
global.example_help_open = false;
var _multiplayer = example_module("multiplayer");
if (!is_struct(_multiplayer)) {
    example_message(example_panel(240, 150, 800, 440), "Multiplayer is off", "Turn on modules.multiplayer in gm48_config, then sign in again.");
    example_prompts([["Esc", "Back"]]);
    exit;
}
var _relay = _multiplayer.relay;
if (!global.gm48.ready) {
    example_message(example_panel(240, 150, 800, 440), "Sign in first", "Go back and sign in with your gm48.net account.");
    example_prompts([["Esc", "Back"]]);
    exit;
}

if (_relay.state == "welcomed") {
    // The arena, one square per player, with the join code to share.
    example_panel(140, 170, 1000, 410);
    var _slots = variable_struct_get_names(players);
    example_font("body");
    draw_set_halign(fa_center);
    for (var _i = 0; _i < array_length(_slots); ++_i) {
        var _slot = real(_slots[_i]);
        var _player = players[$ _slots[_i]];
        var _name = "Player " + string(_slot + 1);
        for (var _p = 0; _p < array_length(_relay.peers); ++_p) {
            if (_relay.peers[_p].slot == _slot) _name = _relay.peers[_p].name;
        }
        draw_set_colour(_slot == _relay.slot ? EXAMPLE_COLOUR_ACCENT : EXAMPLE_COLOUR_TEXT);
        draw_rectangle(_player.x - 16, _player.y - 16, _player.x + 16, _player.y + 16, false);
        draw_text(_player.x, _player.y + 24, _name);
    }
    draw_set_halign(fa_left);
    if (is_struct(_multiplayer.session)) {
        example_font("label");
        draw_set_colour(EXAMPLE_COLOUR_DIM);
        draw_text(900, 72, "Join code  ");
        draw_set_colour(EXAMPLE_COLOUR_ACCENT);
        draw_text(900 + string_width("Join code  "), 72, _multiplayer.session.join_code);
    }
    example_prompts([["Arrows", "Move"], ["L", "Leave"]]);
    exit;
}

var _inner = example_panel(240, 150, 800, typing ? 240 : 150);
if (typing) {
    example_message(_inner, "Enter the join code", "Ask the host for the six-character code on their screen.");
    example_font("title");
    draw_set_colour(EXAMPLE_COLOUR_ACCENT);
    var _shown = code;
    while (string_length(_shown) < 6) _shown += "_";
    draw_text(_inner.x, _inner.y + 130, _shown);
    example_prompts([["Enter", "Join"], ["Esc", "Cancel"]]);
    exit;
}
if (_multiplayer.busy || _relay.state == "connecting" || _relay.state == "open") {
    example_message(_inner, "Connecting", "Getting you a seat.");
    exit;
}
var _problem = notice != "" ? notice : _multiplayer.message;
example_message(_inner, "Play online", _problem != "" ? _problem : "Host a match, or join one with the code its host shares.");
example_prompts([["H", "Host"], ["J", "Join with a code"], ["Esc", "Back"]]);
