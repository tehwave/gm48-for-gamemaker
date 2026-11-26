/// Where the package's screens sit for a GUI size. Everything is designed at 1280x720 and
/// scaled to fit, with a 40 px safe margin (scaled too) so toasts stay clear of TV edges.
/// Copy it with gm48_ui_draw if you build your own screens.
///
/// @param {Real} _gui_w display_get_gui_width()
/// @param {Real} _gui_h display_get_gui_height()
/// @param {String} _corner "top_right", "top_left", "bottom_right" or "bottom_left"
/// @return {Struct} { scale, margin, sign_in, leaderboard, toast, toast_direction }, where each
///   rectangle is { x, y, w, h }. toast is the first toast slot; toast_direction is 1 when
///   toasts stack downwards and -1 when they stack upwards from the bottom.
function gm48_ui_layout(_gui_w, _gui_h, _corner = "top_right") {
    var _scale = min(_gui_w / 1280, _gui_h / 720);
    var _margin = 40 * _scale;
    var _panel = function(_w, _h, _scale, _gui_w, _gui_h) {
        return { x: (_gui_w - _w * _scale) / 2, y: (_gui_h - _h * _scale) / 2, w: _w * _scale, h: _h * _scale };
    };
    var _toast_w = 440 * _scale;
    var _right = string_pos("right", _corner) > 0;
    var _bottom = string_pos("bottom", _corner) == 1;
    var _tallest = 170 * _scale; // a toast with the sign-in strip
    return {
        scale: _scale,
        margin: _margin,
        sign_in: _panel(600, 600, _scale, _gui_w, _gui_h),
        leaderboard: _panel(640, 688, _scale, _gui_w, _gui_h),
        toast: {
            x: _right ? _gui_w - _margin - _toast_w : _margin,
            y: _bottom ? _gui_h - _margin - _tallest : _margin,
            w: _toast_w,
            h: _tallest,
        },
        toast_direction: _bottom ? -1 : 1,
    };
}

/// Cubic ease-out: fast start, gentle stop. For things that arrive and settle.
/// @param {Real} _t 0 to 1
function gm48_ui_ease_out(_t) {
    var _u = 1 - clamp(_t, 0, 1);
    return 1 - _u * _u * _u;
}

/// Back ease-out: overshoots a little past 1, then settles. For a pop.
/// @param {Real} _t 0 to 1
function gm48_ui_ease_back(_t) {
    var _c1 = 1.70158, _c3 = _c1 + 1;
    var _u = clamp(_t, 0, 1) - 1;
    return 1 + _c3 * _u * _u * _u + _c1 * _u * _u;
}
