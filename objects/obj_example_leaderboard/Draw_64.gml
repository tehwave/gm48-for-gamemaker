/// @description Behind the leaderboard: what to set up when it can't open.
example_screen("Leaderboard");
global.example_help_open = false;
if (is_struct(global.gm48.ui) && global.gm48.ui.panel == "leaderboard") exit;
var _inner = example_panel(240, 150, 800, 170);
if (!is_struct(example_module("leaderboards"))) {
    example_message(_inner, "Leaderboards are off", "Turn on modules.leaderboards in gm48_config.");
} else if (leaderboard_id <= 0) {
    example_message(_inner, "Pick a leaderboard", "Set leaderboard_id in example_config to a leaderboard from your game's dashboard on gm48.net.");
} else {
    example_message(_inner, "Leaderboard closed", "Go back to the menu to open it again.");
}
example_prompts([["Esc", "Back"]]);
