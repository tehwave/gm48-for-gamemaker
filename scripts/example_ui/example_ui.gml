/// Drawing helpers for the example rooms only. Your own game draws its own interface.
///
/// Every example screen follows the same rule: one panel says what the screen is for,
/// at most five key prompts sit at the bottom, and everything else waits behind H for help.

#macro EXAMPLE_COLOUR_BACKGROUND make_colour_rgb(28, 28, 28)
#macro EXAMPLE_COLOUR_PANEL make_colour_rgb(40, 40, 40)
#macro EXAMPLE_COLOUR_BORDER make_colour_rgb(64, 64, 64)
#macro EXAMPLE_COLOUR_TEXT make_colour_rgb(243, 243, 243)
#macro EXAMPLE_COLOUR_DIM make_colour_rgb(176, 176, 176)
#macro EXAMPLE_COLOUR_ACCENT make_colour_rgb(140, 210, 72)

/// Pick a font: "title", "label" or "body". Falls back to GameMaker's default font when the
/// included Montserrat files cannot be loaded (some browser builds).
function example_font(_kind) {
    if (!variable_global_exists("example_fonts")) {
        global.example_fonts = {
            title: font_add("Montserrat-SemiBold.ttf", 30, false, false, 32, 255),
            label: font_add("Montserrat-SemiBold.ttf", 18, false, false, 32, 255),
            body: font_add("Montserrat-Regular.ttf", 18, false, false, 32, 255),
        };
    }
    var _font = global.example_fonts[$ _kind];
    draw_set_font((is_real(_font) || is_handle(_font)) && font_exists(_font) ? _font : -1);
}

/// Fill the screen and draw the screen's name at the top left.
function example_screen(_title) {
    var _width = display_get_gui_width();
    var _height = display_get_gui_height();
    draw_set_alpha(1);
    draw_set_colour(EXAMPLE_COLOUR_BACKGROUND);
    draw_rectangle(0, 0, _width, _height, false);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    example_font("label");
    draw_set_colour(EXAMPLE_COLOUR_ACCENT);
    draw_text(48, 36, "gm48.net for GameMaker");
    example_font("title");
    draw_set_colour(EXAMPLE_COLOUR_TEXT);
    draw_text(48, 64, _title);
}

/// A padded panel. Returns the inner left and top, so text never touches the edge.
function example_panel(_x, _y, _width, _height) {
    draw_set_colour(EXAMPLE_COLOUR_PANEL);
    draw_rectangle(_x, _y, _x + _width, _y + _height, false);
    draw_set_colour(EXAMPLE_COLOUR_BORDER);
    draw_rectangle(_x, _y, _x + _width, _y + _height, true);
    return { x: _x + 32, y: _y + 28, width: _width - 64 };
}

/// A heading and a wrapped paragraph inside a panel. Returns the y below the paragraph.
function example_message(_inner, _heading, _text) {
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    example_font("label");
    draw_set_colour(EXAMPLE_COLOUR_TEXT);
    draw_text_ext(_inner.x, _inner.y, _heading, 26, _inner.width);
    var _y = _inner.y + string_height_ext(_heading, 26, _inner.width) + 14;
    if (_text != "") {
        example_font("body");
        draw_set_colour(EXAMPLE_COLOUR_DIM);
        draw_text_ext(_inner.x, _y, _text, 26, _inner.width);
        _y += string_height_ext(_text, 26, _inner.width);
    }
    return _y;
}

/// Up to five key prompts along the bottom: [["Enter", "Sign in"], ["H", "Help"]].
/// Hidden while help is open, so they never sit under the help's own prompt.
function example_prompts(_prompts, _from_help = false) {
    if (!_from_help && variable_global_exists("example_help_open") && global.example_help_open) return;
    var _count = min(array_length(_prompts), 5);
    if (_count == 0) return;
    var _y = display_get_gui_height() - 64;
    example_font("label");
    var _widths = [];
    var _total = 0;
    for (var _i = 0; _i < _count; ++_i) {
        var _width = string_width(_prompts[_i][0]) + 24 + 10 + string_width(_prompts[_i][1]);
        array_push(_widths, _width);
        _total += _width + (_i > 0 ? 40 : 0);
    }
    var _x = (display_get_gui_width() - _total) / 2;
    draw_set_valign(fa_middle);
    draw_set_halign(fa_left);
    for (var _i = 0; _i < _count; ++_i) {
        var _key = _prompts[_i][0];
        var _key_width = string_width(_key) + 24;
        draw_set_colour(EXAMPLE_COLOUR_BORDER);
        draw_roundrect(_x, _y - 18, _x + _key_width, _y + 18, false);
        draw_set_colour(EXAMPLE_COLOUR_TEXT);
        draw_text(_x + 12, _y, _key);
        draw_set_colour(EXAMPLE_COLOUR_DIM);
        draw_text(_x + _key_width + 10, _y, _prompts[_i][1]);
        _x += _widths[_i] + 40;
    }
    draw_set_valign(fa_top);
}

/// The help panel over everything, closed with H or Esc.
function example_help(_lines) {
    var _width = 760;
    example_font("body");
    var _text_height = 0;
    for (var _i = 0; _i < array_length(_lines); ++_i) _text_height += string_height_ext(_lines[_i], 26, _width - 64) + 10;
    var _height = 100 + _text_height;
    var _x = (display_get_gui_width() - _width) / 2;
    var _y = (display_get_gui_height() - _height) / 2 - 20;
    draw_set_alpha(0.75);
    draw_set_colour(c_black);
    draw_rectangle(0, 0, display_get_gui_width(), display_get_gui_height(), false);
    draw_set_alpha(1);
    var _inner = example_panel(_x, _y, _width, _height);
    example_font("label");
    draw_set_colour(EXAMPLE_COLOUR_TEXT);
    draw_text(_inner.x, _inner.y, "Help");
    example_font("body");
    draw_set_colour(EXAMPLE_COLOUR_DIM);
    var _line_y = _inner.y + 44;
    for (var _i = 0; _i < array_length(_lines); ++_i) {
        draw_text_ext(_inner.x, _line_y, _lines[_i], 26, _inner.width);
        _line_y += string_height_ext(_lines[_i], 26, _inner.width) + 10;
    }
    example_prompts([["H", "Close help"]], true);
}

/// The module a screen needs, or undefined when it is turned off or gm48 is missing.
function example_module(_name) {
    if (!variable_global_exists("gm48") || !is_struct(global.gm48)) return undefined;
    return global.gm48[$ _name];
}
