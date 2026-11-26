/// Draw the sign-in code on one padded panel while global.gm48 waits for the player.
/// Call it from a Draw GUI event. It draws nothing unless global.gm48.phase is "waiting".
///
/// The panel shows where to go, the code to enter and how long it lasts. Open the page for
/// the player with global.gm48.open_sign_in_page() (from a key or button of your choice):
/// it fills the code in for them.
///
/// @param {Real} _x Left edge of the panel.
/// @param {Real} _y Top edge of the panel.
/// @param {Real} _width Panel width in pixels.
function gm48_sign_in_panel(_x, _y, _width) {
    var _client = global.gm48;
    if (!is_struct(_client) || _client.phase != "waiting" || is_undefined(_client.code)) return;

    var _code = string_upper(string_replace_all(_client.code.user_code, "-", ""));
    if (string_length(_code) > 4) {
        _code = string_copy(_code, 1, 4) + "-" + string_delete(_code, 1, 4);
    }
    var _address = string_replace(string_replace(_client.code.verification_uri, "https://", ""), "http://", "");
    var _left = max(0, ceil((_client.code.expires_at - _client._now()) / 1000));
    var _minutes = _left div 60;
    var _seconds = _left mod 60;
    var _time = string(_minutes) + ":" + (_seconds < 10 ? "0" : "") + string(_seconds);

    var _padding = 24;
    var _line = string_height("M");
    var _height = _padding * 2 + _line * 6;

    var _previous_colour = draw_get_colour();
    var _previous_alpha = draw_get_alpha();
    var _previous_halign = draw_get_halign();
    var _previous_valign = draw_get_valign();

    draw_set_alpha(0.92);
    draw_set_colour(make_colour_rgb(28, 28, 28));
    draw_rectangle(_x, _y, _x + _width, _y + _height, false);
    draw_set_alpha(1);
    draw_set_halign(fa_center);
    draw_set_valign(fa_top);

    var _centre = _x + _width / 2;
    var _row = _y + _padding;
    draw_set_colour(make_colour_rgb(190, 190, 190));
    draw_text(_centre, _row, "Go to " + _address + " and enter");
    _row += _line * 1.5;
    draw_set_colour(make_colour_rgb(140, 210, 72));
    draw_text_transformed(_centre, _row, _code, 2, 2, 0);
    _row += _line * 2.5;
    draw_set_colour(make_colour_rgb(190, 190, 190));
    draw_text(_centre, _row, "The code works for " + _time + ".");

    draw_set_colour(_previous_colour);
    draw_set_alpha(_previous_alpha);
    draw_set_halign(_previous_halign);
    draw_set_valign(_previous_valign);
}
