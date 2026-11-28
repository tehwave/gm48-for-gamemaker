/// @description Behind the leaderboard: what to set up when it can't open.
example_screen("Leaderboard");
global.example_help_open = false;
if (is_struct(global.gm48.ui) && global.gm48.ui.panel == "leaderboard") exit;
var _inner = example_panel(240, 150, 800, 170);
var _catalog = global.gm48.catalog;
if (!is_struct(example_module("leaderboards"))) {
    example_message(_inner, "Leaderboards are off", "Turn on leaderboards in gm48_game, then sign in again.");
} else if (!_catalog.loaded) {
    example_message(_inner, "Leaderboard", _catalog.failed ? "This game didn't load from gm48.net. GameMaker's Output window says why." : "Loading…");
} else if (board == "") {
    example_message(_inner, "Leaderboard", "Add a leaderboard on your game's GameMaker page on gm48.net.");
} else {
    example_message(_inner, "Leaderboard closed", "Go back to the menu to open it again.");
}
example_prompts([["Esc", "Back"]]);
