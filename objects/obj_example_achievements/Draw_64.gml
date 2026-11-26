/// @description The achievements screen.
example_screen("Achievements");
global.example_help_open = false;
var _achievements = example_module("achievements");
var _rows = is_struct(_achievements) ? max(1, min(array_length(_achievements.items), 8)) : 0;
var _inner = example_panel(240, 150, 800, _rows > 0 ? 150 + _rows * 44 : 170);
if (!is_struct(_achievements)) {
    example_message(_inner, "Achievements are off", "Turn on modules.achievements in gm48_config, then sign in again.");
    example_prompts([["Esc", "Back"]]);
    exit;
}
if (!global.gm48.ready) {
    example_message(_inner, "Sign in first", "Go back and sign in with your gm48.net account.");
    example_prompts([["Esc", "Back"]]);
    exit;
}
var _failed = achievement_uuid != "" && _achievements.failed(achievement_uuid);
var _text = achievement_uuid == ""
    ? "Set achievement_uuid in example_config to award one from this screen."
    : (_failed ? global.gm48.last_error : "");
var _y = example_message(_inner, "Your achievements in this game", _text) + 18;
example_font("body");
draw_set_halign(fa_left);
var _count = min(array_length(_achievements.items), 8);
if (_count == 0) {
    draw_set_colour(EXAMPLE_COLOUR_DIM);
    draw_text(_inner.x, _y, "No achievements yet. Create them on your game's dashboard.");
}
for (var _i = 0; _i < _count; ++_i) {
    var _item = _achievements.items[_i];
    var _state = _item.earned ? "Earned" : (_achievements.pending(_item.uuid) ? "Sending" : "");
    draw_set_colour(_item.earned ? EXAMPLE_COLOUR_ACCENT : EXAMPLE_COLOUR_TEXT);
    draw_text(_inner.x, _y + _i * 44, _item.name);
    draw_set_colour(EXAMPLE_COLOUR_DIM);
    draw_text(_inner.x + 560, _y + _i * 44, _state);
}
var _prompts = [];
var _index = achievement_uuid != "" ? _achievements.find(achievement_uuid) : -1;
if (_index >= 0 && !_achievements.items[_index].earned) array_push(_prompts, ["G", "Award " + _achievements.items[_index].name]);
if (_failed) array_push(_prompts, ["X", "Retry"]);
array_push(_prompts, ["Esc", "Back"]);
example_prompts(_prompts);
