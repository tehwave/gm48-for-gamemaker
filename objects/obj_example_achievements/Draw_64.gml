/// @description The achievements screen.
example_screen("Achievements");
global.example_help_open = false;
var _achievements = example_module("achievements");
if (!is_struct(_achievements)) {
    example_message(example_panel(240, 150, 800, 170), "Achievements are off", "Turn on achievements in gm48_game, then sign in again.");
    example_prompts([["Esc", "Back"]]);
    exit;
}
var _catalog = global.gm48.catalog;
var _count = min(array_length(_achievements.items), 8);
if (!_catalog.loaded || _count == 0) {
    var _text = "Add an achievement on your game's GameMaker page on gm48.net.";
    if (!_catalog.loaded) _text = _catalog.failed ? "This game didn't load from gm48.net. GameMaker's Output window says why." : "Loading…";
    example_message(example_panel(240, 150, 800, 170), "Achievements in this game", _text);
    example_prompts([["Esc", "Back"]]);
    exit;
}
// The state shown here is the package's own, for the example; your game needs none of it.
var _found = achievement != "" ? global.gm48.find_achievement(achievement) : undefined;
var _uuid = is_struct(_found) ? _found.uuid : "";
var _failed = _uuid != "" && _achievements.failed(_uuid);
var _inner = example_panel(240, 150, 800, 150 + _count * 44);
var _y = example_message(_inner, gm48_signed_in() ? "Your achievements in this game" : "Achievements in this game", _failed ? global.gm48.last_error : "") + 18;
example_font("body");
draw_set_halign(fa_left);
for (var _i = 0; _i < _count; ++_i) {
    var _item = _achievements.items[_i];
    var _state = _item.earned ? "Earned" : (_achievements.pending(_item.uuid) ? "Sending" : (array_contains(_achievements.held(), _item.uuid) ? "Kept until you sign in" : ""));
    draw_set_colour(_item.earned ? EXAMPLE_COLOUR_ACCENT : EXAMPLE_COLOUR_TEXT);
    draw_text(_inner.x, _y + _i * 44, _item.name);
    draw_set_colour(EXAMPLE_COLOUR_DIM);
    draw_text(_inner.x + 560, _y + _i * 44, _state);
}
var _prompts = [];
if (_uuid != "" && !_achievements.earned(_uuid)) array_push(_prompts, ["G", "Earn " + _found.name]);
if (_failed) array_push(_prompts, ["X", "Retry"]);
array_push(_prompts, ["Esc", "Back"]);
example_prompts(_prompts);
