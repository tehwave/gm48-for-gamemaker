/// @description The menu. The account item reads its text from gm48_account_label().
global.example_help_open = help;
example_screen("Example");
var _x = 96, _y = 200;
for (var _i = 0; _i < array_length(items); ++_i) {
    var _label = items[_i] == "account" ? gm48_account_label() : items[_i];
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
        "Paste the setup code from gm48.net in your game into gm48_game.",
        "Sign in to gm48 is the only gm48 item in this menu: gm48_account_label() and gm48_account_pressed().",
        "Scores and achievements made while signed out are kept until you sign in.",
    ]);
}
