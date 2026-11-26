/// @description The leaderboard screen.
example_screen("Leaderboard");
global.example_help_open = false;
var _boards = example_module("leaderboards");
var _rows = is_struct(_boards) && leaderboard_id > 0 ? max(1, min(array_length(_boards.board(leaderboard_id).scores), 10)) : 0;
var _inner = example_panel(240, 150, 800, _rows > 0 ? 150 + _rows * 30 : 170);
if (!is_struct(_boards)) {
    example_message(_inner, "Leaderboards are off", "Turn on modules.leaderboards in gm48_config, then sign in again.");
    example_prompts([["Esc", "Back"]]);
    exit;
}
if (leaderboard_id <= 0) {
    example_message(_inner, "Pick a leaderboard", "Set leaderboard_id in example_config to a leaderboard from your game's dashboard on gm48.net.");
    example_prompts([["Esc", "Back"]]);
    exit;
}
if (!global.gm48.ready) {
    example_message(_inner, "Sign in first", "Go back and sign in with your gm48.net account.");
    example_prompts([["Esc", "Back"]]);
    exit;
}
var _board = _boards.board(leaderboard_id);
var _y = example_message(_inner, _board.name != "" ? _board.name : "Leaderboard " + string(leaderboard_id),
    _board.note != "" ? _board.note : (_board.loading ? "Loading scores." : ""));
_y += 18;
example_font("body");
draw_set_halign(fa_left);
var _count = min(array_length(_board.scores), 10);
if (_count == 0 && !_board.loading) {
    draw_set_colour(EXAMPLE_COLOUR_DIM);
    draw_text(_inner.x, _y, "No scores yet. Press Space to submit the first one.");
}
for (var _i = 0; _i < _count; ++_i) {
    var _score = _board.scores[_i];
    var _yours = gm48_field(_score, "user_id", 0) == global.gm48.user.id;
    draw_set_colour(_yours ? EXAMPLE_COLOUR_ACCENT : EXAMPLE_COLOUR_TEXT);
    draw_text(_inner.x, _y + _i * 30, string(_i + 1) + ".");
    draw_text(_inner.x + 60, _y + _i * 30, string(gm48_field(_score, "value", "")) + (_yours ? "   you" : ""));
}
example_prompts([["Space", "Submit a random score"], ["R", "Reload"], ["Esc", "Back"]]);
