/// @description The menu. The account item reads its text from global.gm48.ui.account_label().
global.example_help_open = help;
example_screen("Example");
var _x = 96, _y = 200;
for (var _i = 0; _i < array_length(items); ++_i) {
    var _label = items[_i] == "account" ? global.gm48.ui.account_label() : items[_i];
    var _chosen = _i == selected;
    example_font("title");
    draw_set_halign(fa_left);
    draw_set_valign(fa_middle);
    draw_set_colour(_chosen ? EXAMPLE_COLOUR_ACCENT : EXAMPLE_COLOUR_TEXT);
    if (_chosen) draw_triangle(_x - 28, _y - 9, _x - 28, _y + 9, _x - 14, _y, false);
    draw_text(_x, _y, _label);
    _y += 64;
}
draw_set_valign(fa_top);
example_prompts([["Up/Down", "Choose"], ["Enter", "Select"], ["H", "Help"]]);
if (help) {
    example_help([
        "Fill in your Game ID and Client ID in gm48_config.",
        "Sign in to gm48 is the only gm48 item in this menu: account_label() and account_pressed().",
        "Leaderboard and Achievements also need example_config.",
        "Scores and achievements made while signed out are kept until you sign in.",
    ]);
}
