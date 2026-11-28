/// How the game's GUI maps onto the window, so the package can draw in real window pixels
/// whatever GUI size the game chose (pixel-art games often use 320x180 or 480x270).
/// The GUI layer is drawn straight onto the window, so a small GUI only stretches its units;
/// drawing through a world matrix of scale k undoes that stretch for the package alone.
/// The game's own GUI settings are never changed.
///
/// @param {Real} _gui_w display_get_gui_width()
/// @param {Real} _gui_h display_get_gui_height()
/// @param {Array<Real>} _app application_get_position(): [x1, y1, x2, y2] in window pixels
/// @param {Real} _win_w window_get_width()
/// @param {Real} _win_h window_get_height()
/// @param {Bool|Undefined} [_maximised_setting] gm48_config().ui.gui_maximised: true when the
///   game calls display_set_gui_maximise(), false when it doesn't, undefined to guess.
/// @return {Struct} { w, h, kx, ky, tx, ty }: the canvas (the game's area, inside any letterbox
///   bars) in window pixels, GUI units per window pixel on each axis, and the offset in window
///   pixels from the GUI's origin to the canvas, rounded so text lands on whole pixels. A point
///   p on the canvas is drawn at GUI ((px + tx) * kx, (py + ty) * ky).
function gm48_ui_view(_gui_w, _gui_h, _app, _win_w, _win_h, _maximised_setting = undefined) {
    var _app_w = max(1, _app[2] - _app[0]), _app_h = max(1, _app[3] - _app[1]);
    // The part of the game's area inside the window: browser builds can report an area larger
    // than the canvas, and the screens must never be centred on space nobody can see.
    var _x1 = max(_app[0], 0), _y1 = max(_app[1], 0);
    var _x2 = min(_app[2], _win_w), _y2 = min(_app[3], _win_h);
    // The canvas is always the game's area, so the screens never sit in letterbox bars
    // (which GameMaker does not always clear). Where the GUI starts depends on its mode:
    // display_set_gui_maximise() starts it at the window's corner and shapes it like the
    // window; otherwise it starts at the game area's corner and is stretched over it.
    // GameMaker has no way to ask which, so unless the game says, a GUI shaped like the window
    // but not like the game's area is taken as maximised.
    var _maximised = _maximised_setting;
    if (!is_bool(_maximised)) {
        var _gui_aspect = _gui_w / max(1, _gui_h);
        _maximised = abs(_gui_aspect - _win_w / max(1, _win_h)) < 0.01 && abs(_gui_aspect - _app_w / _app_h) >= 0.01;
    }
    var _origin_x = _maximised ? 0 : _app[0], _origin_y = _maximised ? 0 : _app[1];
    // Each axis on its own: a GUI shaped unlike the area it covers is stretched unevenly.
    var _kx = _maximised ? _gui_w / max(1, _win_w) : _gui_w / _app_w;
    var _ky = _maximised ? _gui_h / max(1, _win_h) : _gui_h / _app_h;
    return { w: max(1, _x2 - _x1), h: max(1, _y2 - _y1), kx: _kx, ky: _ky, tx: round(_x1) - _origin_x, ty: round(_y1) - _origin_y };
}

/// Where the package's screens sit on a canvas of window pixels, and how big they are.
/// One scale comes from the canvas's shortest side (1 at 800 px, so 18 px body text on a
/// Steam Deck, 24 px at 1080p), clamped so text never falls below about 12 px. A panel that
/// would not fit inside the safe margin is drawn smaller. Copy it with gm48_ui_draw if you
/// build your own screens.
///
/// @param {Real} _w canvas width in window pixels
/// @param {Real} _h canvas height in window pixels
/// @param {String} _corner "top_right", "top_left", "bottom_right" or "bottom_left"
/// @param {Real} [_user_scale] gm48_config().ui.scale, 1 by default
/// @return {Struct} { scale, margin, sign_in, sign_in_scale, leaderboard, leaderboard_scale,
///   toast, toast_scale, toast_direction, toast_corner }. Each rectangle is { x, y, w, h }; toast is the
///   first toast slot, and toast_direction is 1 when toasts stack down, -1 when up.
function gm48_ui_layout(_w, _h, _corner = "top_right", _user_scale = 1) {
    var _short = min(_w, _h);
    var _scale = median(0.7, _short / 800, 3) * _user_scale;
    var _margin = max(12, round(_short * 0.05)); // the safe area: clear of TV and phone edges
    var _fit = function(_base_w, _base_h, _scale, _w, _h, _margin) {
        return min(_scale, (_w - 2 * _margin) / _base_w, (_h - 2 * _margin) / _base_h);
    };
    var _sign_in_scale = _fit(600, 600, _scale, _w, _h, _margin);
    var _board_scale = _fit(640, 640, _scale, _w, _h, _margin);
    var _toast_scale = min(_scale, (_w - 2 * _margin) / 440);
    var _panel = function(_base_w, _base_h, _scale, _w, _h) {
        var _pw = round(_base_w * _scale), _ph = round(_base_h * _scale);
        return { x: floor((_w - _pw) / 2), y: floor((_h - _ph) / 2), w: _pw, h: _ph };
    };
    var _toast_w = round(440 * _toast_scale);
    var _tallest = round(170 * _toast_scale); // a toast with the sign-in strip
    var _right = string_pos("right", _corner) > 0;
    var _bottom = string_pos("bottom", _corner) == 1;
    return {
        scale: _scale,
        margin: _margin,
        sign_in: _panel(600, 600, _sign_in_scale, _w, _h),
        sign_in_scale: _sign_in_scale,
        leaderboard: _panel(640, 640, _board_scale, _w, _h),
        leaderboard_scale: _board_scale,
        toast: {
            x: _right ? _w - _margin - _toast_w : _margin,
            y: _bottom ? _h - _margin - _tallest : _margin,
            w: _toast_w,
            h: _tallest,
        },
        toast_scale: _toast_scale,
        toast_direction: _bottom ? -1 : 1,
        toast_corner: _corner,
    };
}

/// Where the developer's notice sits: a bottom corner the toasts don't use (bottom-left, or
/// bottom-right when toasts are in the bottom-left), as tall as its text. It is narrower than a
/// toast so it stays clear of the prompt row many games centre along the bottom.
/// @param {Struct} _layout from gm48_ui_layout
/// @param {Real} _w canvas width in window pixels
/// @param {Real} _h canvas height in window pixels
/// @param {String} [_text] the sentence the notice shows
/// @return {Struct} { x, y, w, h, scale }
function gm48_ui_notice_rect(_layout, _w, _h, _text = "") {
    var _s = _layout.toast_scale;
    var _nw = min(round(320 * _s), _layout.toast.w);
    gm48_ui_font("body", _s);
    var _text_h = _text == "" ? 24 * _s : gm48_ui_height_ext(_text, 24 * _s, _nw - 40 * _s);
    var _nh = round(18 * _s + 16 * _s + 12 * _s + _text_h + 20 * _s);
    var _x = _layout.toast_corner == "bottom_left" ? _w - _layout.margin - _nw : _layout.margin;
    return { x: _x, y: max(_layout.margin, _h - _layout.margin - _nh), w: _nw, h: _nh, scale: _s };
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
