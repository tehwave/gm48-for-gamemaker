/// Drawing for the package's screens. obj_gm48 calls gm48_ui_draw(global.gm48.ui) in Draw
/// GUI. Each function draws one screen and puts back every draw setting it changed.
///
/// Want your own look? Set gm48_config().ui.draw to false, copy this script and
/// gm48_ui_theme into your game, rename them, change what you like, and call your copy from a
/// Draw GUI End event. GM48UI keeps its state (panel, toasts, the leaderboard's board(id)) and
/// input, so you only draw.

/// Draw every open panel and toast, in window pixels. Call it from a Draw GUI End event, so
/// it draws over the game's own GUI.
/// @param {Struct.GM48UI} _ui
function gm48_ui_draw(_ui) {
    if (!is_struct(_ui)) return;
    var _font = draw_get_font(), _colour = draw_get_colour(), _alpha = draw_get_alpha();
    var _halign = draw_get_halign(), _valign = draw_get_valign();
    var _matrix = matrix_get(matrix_world);
    var _saved = gm48_ui_draw_begin();
    _ui.clear_hits();

    // Draw in window pixels: the game's GUI size only stretches its units over the window.
    var _maximised = variable_struct_exists(_ui.config, "gui_maximised") ? _ui.config.gui_maximised : undefined;
    var _view = gm48_ui_view(display_get_gui_width(), display_get_gui_height(), application_get_position(), window_get_width(), window_get_height(), _maximised);
    _ui._view = _view;
    matrix_set(matrix_world, matrix_build(_view.tx * _view.kx, _view.ty * _view.ky, 0, 0, 0, 0, _view.kx, _view.ky, 1));

    var _user_scale = variable_struct_exists(_ui.config, "scale") ? _ui.config.scale : 1;
    var _layout = gm48_ui_layout(_view.w, _view.h, _ui.config.toast_corner, _user_scale);
    if (_ui.panel != "none") {
        var _p = gm48_ui_ease_out(_ui.progress(_ui._panel_born, 180));
        draw_set_alpha(0.7 * _p);
        draw_set_colour(GM48_UI_DIM);
        draw_rectangle(-1, -1, _view.w + 1, _view.h + 1, false);
        var _rect = _ui.panel == "sign_in" ? _layout.sign_in : _layout.leaderboard;
        var _s = _ui.panel == "sign_in" ? _layout.sign_in_scale : _layout.leaderboard_scale;
        if (_ui.motion()) _rect = gm48_ui_grow(_rect, 0.96 + 0.04 * _p);
        draw_set_alpha(_p);
        if (_ui.panel == "sign_in") gm48_ui_draw_sign_in(_ui, _rect, _s);
        else gm48_ui_draw_leaderboard(_ui, _rect, _s);
    }

    var _ts = _layout.toast_scale;
    var _y = _layout.toast.y;
    if (_layout.toast_direction < 0) _y = _layout.toast.y + _layout.toast.h; // bottom edge of the stack
    for (var _i = 0; _i < array_length(_ui.toasts); ++_i) {
        var _toast = _ui.toasts[_i];
        if (_toast.state == "queued") continue;
        var _h = round((_toast.strip ? 170 : 112) * _ts);
        var _top = _layout.toast_direction > 0 ? _y : _y - _h;
        gm48_ui_draw_toast(_ui, _toast, { x: _layout.toast.x, y: _top, w: _layout.toast.w, h: _h }, _ts);
        _y += (_h + round(12 * _ts)) * _layout.toast_direction;
    }

    // The developer's notice waits while a panel is open, so it never covers one.
    if (is_struct(_ui.notice) && _ui.panel == "none") {
        var _notice = gm48_ui_notice_rect(_layout, _view.w, _view.h, _ui.notice.text);
        gm48_ui_draw_notice(_ui, _notice, _notice.scale);
    }

    matrix_set(matrix_world, _matrix);
    draw_set_font(_font);
    draw_set_colour(_colour);
    draw_set_alpha(_alpha);
    draw_set_halign(_halign);
    draw_set_valign(_valign);
    gm48_ui_draw_end(_saved);
}

/// A rectangle scaled around its centre.
function gm48_ui_grow(_rect, _factor) {
    var _w = _rect.w * _factor, _h = _rect.h * _factor;
    return { x: _rect.x + (_rect.w - _w) / 2, y: _rect.y + (_rect.h - _h) / 2, w: _w, h: _h };
}

/// A filled panel with a hairline edge and rounded corners.
function gm48_ui_box(_x, _y, _w, _h, _radius, _fill, _edge = -1) {
    draw_set_colour(_fill);
    draw_roundrect_ext(_x, _y, _x + _w, _y + _h, _radius, _radius, false);
    if (_edge != -1) {
        draw_set_colour(_edge);
        draw_roundrect_ext(_x, _y, _x + _w, _y + _h, _radius, _radius, true);
    }
}

/// Text at a position, in a colour, aligned left/centre/right and top/middle.
function gm48_ui_text(_x, _y, _text, _colour, _halign = fa_left, _valign = fa_top) {
    draw_set_colour(_colour);
    draw_set_halign(_halign);
    draw_set_valign(_valign);
    var _k = gm48_ui_text_scale();
    draw_text_transformed(_x, _y, _text, _k, _k, 0);
}

/// The gm48 logo at a height, top-left at x, y. Falls back to the words when it is missing.
function gm48_ui_logo(_x, _y, _height, _scale) {
    var _logo = gm48_ui_sprites().logo;
    if (_logo >= 0 && sprite_exists(_logo) && sprite_get_height(_logo) > 1) {
        var _s = _height / sprite_get_height(_logo);
        draw_sprite_ext(_logo, 0, _x, _y, _s, _s, 0, c_white, draw_get_alpha());
        return;
    }
    gm48_ui_font("title", _scale);
    gm48_ui_text(_x, _y, "gm48", GM48_UI_TEXT);
}

/// A key cap and its label, registered as clickable. Returns the width drawn.
/// _align is fa_left (x is the left edge) or fa_right (x is the right edge).
/// @param {Struct.GM48UI} _ui
function gm48_ui_draw_prompt(_ui, _action, _label, _x, _y, _align, _scale, _primary = false) {
    var _key = gm48_ui_key_label(_ui, _action);
    gm48_ui_font("key", _scale);
    var _key_w = max(32 * _scale, gm48_ui_width(_key) + 16 * _scale), _key_h = 30 * _scale;
    if (_primary) gm48_ui_font("key", _scale);
    else gm48_ui_font("small", _scale);
    var _label_w = _label == "" ? 0 : gm48_ui_width(_label) + 10 * _scale;
    var _pad = _primary ? 6 * _scale : 0;
    var _w = _pad + _key_w + _label_w + (_primary ? 12 * _scale : 0);
    var _left = _align == fa_right ? _x - _w : _x;
    var _top = _y;
    if (_primary) gm48_ui_box(_left, _top - _pad, _w, _key_h + _pad * 2, 8 * _scale, GM48_UI_PRIMARY);
    gm48_ui_box(_left + _pad, _top, _key_w, _key_h, 6 * _scale, _primary ? GM48_UI_CANVAS : GM48_UI_RAISED, _primary ? -1 : GM48_UI_CONTROL_EDGE);
    gm48_ui_font("key", _scale);
    gm48_ui_text(_left + _pad + _key_w / 2, _top + _key_h / 2, _key, GM48_UI_TEXT, fa_center, fa_middle);
    if (_label != "") {
        if (_primary) gm48_ui_font("key", _scale);
        else gm48_ui_font("small", _scale);
        gm48_ui_text(_left + _pad + _key_w + 10 * _scale, _top + _key_h / 2, _label, _primary ? GM48_UI_ON_PRIMARY : GM48_UI_TEXT, fa_left, fa_middle);
    }
    _ui.hit(_action, _left, _top - _pad, _w, _key_h + _pad * 2);
    return _w;
}

/// The sign-in panel's line under its heading: why the player must sign in again (a module
/// turned on since they last did), or the usual invitation.
/// @param {Struct.GM48} _client
/// @return {String}
function gm48_ui_sign_in_line(_client) {
    if (_client.sign_in_note != "") return _client.sign_in_note;
    return "Sign in with your gm48.net account. Your game stays open while you do.";
}

/// The sign-in panel's status: why sign-in failed (drawn in place of the steps and the code),
/// or what it waits for (beside the dots under the code).
/// @param {Struct.GM48} _client
/// @return {Struct} { text, failed }
function gm48_ui_sign_in_status(_client) {
    if (_client.last_error != "" && _client.phase == "signed_out") return { text: _client.last_error, failed: true };
    return { text: _client.phase == "waiting" ? "Waiting for you to approve it on gm48.net" : "Getting your code", failed: false };
}

/// The sign-in panel: where to go, the code, and a waiting line; then who signed in.
/// @param {Struct.GM48UI} _ui
/// @param {Struct} _rect { x, y, w, h }
/// @param {Real} _s scale
function gm48_ui_draw_sign_in(_ui, _rect, _s) {
    var _client = _ui._client;
    gm48_ui_box(_rect.x, _rect.y, _rect.w, _rect.h, 12 * _s, GM48_UI_PANEL, GM48_UI_HAIRLINE);
    var _x = _rect.x + 48 * _s, _y = _rect.y + 40 * _s, _w = _rect.w - 96 * _s;
    gm48_ui_logo(_x, _y, 28 * _s, _s);
    _y += 56 * _s;

    if (_client.ready) {
        // Approved: a check mark pops in, then the panel closes itself. Centred, since
        // there is less to say than while waiting.
        _y = _rect.y + _rect.h / 2 - 120 * _s;
        var _pop = _ui.motion() ? gm48_ui_ease_back(_ui.progress(_ui._approved_at, 350)) : 1;
        var _r = 28 * _s * max(0, _pop);
        draw_set_colour(GM48_UI_SECONDARY);
        draw_circle(_x + 28 * _s, _y + 28 * _s, _r, true);
        draw_circle(_x + 28 * _s, _y + 28 * _s, _r - 1, true);
        draw_line_width(_x + 16 * _s, _y + 29 * _s, _x + 25 * _s, _y + 38 * _s, 3 * _s);
        draw_line_width(_x + 25 * _s, _y + 38 * _s, _x + 41 * _s, _y + 20 * _s, 3 * _s);
        _y += 76 * _s;
        gm48_ui_font("heading", _s);
        gm48_ui_text(_x, _y, "Signed in as " + _client.user.name, GM48_UI_SECONDARY);
        _y += 48 * _s;
        gm48_ui_font("body", _s);
        draw_set_colour(GM48_UI_MUTED);
        gm48_ui_text_ext(_x, _y, "Your scores and achievements now count. Back to the game in a moment.", 27 * _s, _w);
        return;
    }

    gm48_ui_font("heading", _s);
    draw_set_colour(GM48_UI_SECONDARY);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    gm48_ui_text_ext(_x, _y, "Keep your scores and achievements", 36 * _s, _w);
    _y += gm48_ui_height_ext("Keep your scores and achievements", 36 * _s, _w) + 10 * _s;
    gm48_ui_font("body", _s);
    draw_set_colour(GM48_UI_MUTED);
    var _line = gm48_ui_sign_in_line(_client);
    gm48_ui_text_ext(_x, _y, _line, 27 * _s, _w);
    _y += gm48_ui_height_ext(_line, 27 * _s, _w) + 26 * _s;

    // Failed: there is no code to enter, so why it failed takes the place of the steps, under
    // the line that says why to sign in.
    var _status = gm48_ui_sign_in_status(_client);
    var _fy = _rect.y + _rect.h - 54 * _s;
    if (_status.failed) {
        draw_set_colour(GM48_UI_TEXT);
        gm48_ui_text_ext(_x, _y, _status.text, 27 * _s, _w);
        gm48_ui_draw_prompt(_ui, "back", "Back", _x + _w, _fy, fa_right, _s);
        return;
    }

    // The full address, protocol included, exactly as gm48.net sends it.
    var _address = is_struct(_client.code) ? _client.code.verification_uri : "https://gm48.net";
    var _steps = ["On your device, open " + _address, "Enter this code"];
    for (var _i = 0; _i < 2; ++_i) {
        draw_set_colour(GM48_UI_PRIMARY);
        draw_circle(_x + 17 * _s, _y + 17 * _s, 17 * _s, false);
        gm48_ui_font("title", _s * 0.76);
        gm48_ui_text(_x + 17 * _s, _y + 17 * _s, string(_i + 1), GM48_UI_ON_PRIMARY, fa_center, fa_middle);
        gm48_ui_font("body", _s);
        var _step_h = gm48_ui_height_ext(_steps[_i], 24 * _s, _w - 50 * _s);
        draw_set_colour(GM48_UI_TEXT);
        draw_set_halign(fa_left);
        draw_set_valign(fa_top);
        gm48_ui_text_ext(_x + 50 * _s, _y + 17 * _s - min(_step_h, 24 * _s) / 2, _steps[_i], 24 * _s, _w - 50 * _s);
        _y += max(48 * _s, _step_h + 24 * _s);
    }

    _y += 4 * _s;
    gm48_ui_box(_x, _y, _w, 96 * _s, 8 * _s, GM48_UI_CANVAS, GM48_UI_CONTROL_EDGE);
    gm48_ui_font("code", _s);
    var _code = is_struct(_client.code) ? gm48_ui_format_code(_client.code.user_code) : "····-····";
    gm48_ui_text(_x + _w / 2, _y + 48 * _s, _code, GM48_UI_TEXT, fa_center, fa_middle);
    _y += 96 * _s + 30 * _s;

    // Three dots pulse in turn while gm48.net waits for the player.
    for (var _d = 0; _d < 3; ++_d) {
        var _phase = ((_ui._now() - _d * 200) mod 1200) / 1200;
        var _a = _ui.motion() ? 0.25 + 0.75 * (0.5 - 0.5 * cos(_phase * 2 * pi)) : 1;
        draw_set_alpha(draw_get_alpha() * _a);
        draw_set_colour(GM48_UI_SECONDARY);
        draw_circle(_x + (4 + _d * 14) * _s, _y + 15 * _s, 4 * _s, false);
        draw_set_alpha(draw_get_alpha() / _a);
    }
    gm48_ui_font("body", _s);
    gm48_ui_text(_x + 48 * _s, _y + 15 * _s, _status.text, GM48_UI_MUTED, fa_left, fa_middle);
    // Open the page for them, code filled in; Back stays on the right like every prompt row.
    if (_client.phase == "waiting") gm48_ui_draw_prompt(_ui, "confirm", "Open in browser", _x, _fy, fa_left, _s, true);
    gm48_ui_draw_prompt(_ui, "back", "Back", _x + _w, _fy, fa_right, _s);
}

/// One achievement toast. A held award adds the "Sign in to gm48 to keep it" strip.
/// @param {Struct.GM48UI} _ui
/// @param {Struct} _toast one of _ui.toasts
/// @param {Struct} _rect { x, y, w, h }
/// @param {Real} _s scale
function gm48_ui_draw_toast(_ui, _toast, _rect, _s) {
    var _elapsed = _ui._now() - _toast.born;
    var _alpha = 1, _offset = 0;
    if (_toast.state == "in") {
        var _t = gm48_ui_ease_out(_ui.progress(_toast.born, 200));
        _alpha = _t;
        if (_ui.motion()) _offset = -16 * _s * (1 - _t);
    } else if (_toast.state == "out") {
        _alpha = 1 - _ui.progress(_toast.born + 200 + _toast.duration, 300);
    }
    var _previous_alpha = draw_get_alpha();
    draw_set_alpha(_alpha);
    var _x = _rect.x, _y = _rect.y + _offset, _w = _rect.w;
    gm48_ui_box(_x, _y, _w, _rect.h, 12 * _s, GM48_UI_PANEL, GM48_UI_HAIRLINE);

    // The icon pops in a moment after the toast arrives.
    var _pop = _ui.motion() ? 0.6 + 0.4 * gm48_ui_ease_back(_ui.progress(_toast.born + 100, 350)) : 1;
    if (_elapsed < 100 && _ui.motion()) _pop = 0.6;
    var _icon_size = 60 * _s, _cx = _x + 20 * _s + _icon_size / 2, _cy = _y + 18 * _s + _icon_size / 2;
    var _half = _icon_size / 2 * _pop;
    var _sprite = gm48_ui_icon(_ui, _toast.icon_url);
    if (_sprite >= 0) {
        var _k = _half * 2 / max(sprite_get_width(_sprite), sprite_get_height(_sprite));
        draw_sprite_ext(_sprite, 0, _cx - sprite_get_width(_sprite) * _k / 2, _cy - sprite_get_height(_sprite) * _k / 2, _k, _k, 0, c_white, _alpha);
    } else {
        gm48_ui_box(_cx - _half, _cy - _half, _half * 2, _half * 2, 8 * _s * _pop, GM48_UI_RAISED);
    }

    var _tx = _x + 96 * _s, _tw = _w - 116 * _s;
    gm48_ui_font("label", _s);
    gm48_ui_text(_tx, _y + 18 * _s, "ACHIEVEMENT UNLOCKED", GM48_UI_SECONDARY);
    gm48_ui_logo(_x + _w - 20 * _s - 44 * _s, _y + 18 * _s, 14 * _s, _s);
    gm48_ui_font("title", _s);
    gm48_ui_text(_tx, _y + 38 * _s, _toast.title, GM48_UI_TEXT);
    gm48_ui_font("small", _s);
    draw_set_colour(GM48_UI_MUTED);
    gm48_ui_text_ext(_tx, _y + 66 * _s, _toast.description, 20 * _s, _tw);

    if (_toast.strip) {
        var _sy = _y + 112 * _s;
        draw_set_colour(GM48_UI_STRIP);
        draw_rectangle(_x + 1, _sy, _x + _w - 1, _sy + 55 * _s, false);
        draw_set_colour(GM48_UI_HAIRLINE);
        draw_line(_x + 1, _sy, _x + _w - 1, _sy);
        gm48_ui_font("small", _s);
        gm48_ui_text(_x + 20 * _s, _sy + 28 * _s, "Sign in to gm48 to keep it", GM48_UI_TEXT, fa_left, fa_middle);
        gm48_ui_draw_prompt(_ui, "sign_in", "Sign in", _x + _w - 20 * _s, _sy + 13 * _s, fa_right, _s, true);
    }

    // The timer bar shrinks while the toast is shown.
    var _left = _toast.state == "shown" ? 1 - clamp((_elapsed - 200) / _toast.duration, 0, 1) : (_toast.state == "in" ? 1 : 0);
    draw_set_colour(GM48_UI_PRIMARY);
    draw_rectangle(_x + 1, _y + _rect.h - 3 * _s, _x + 1 + (_w - 2) * _left, _y + _rect.h - 1, false);
    draw_set_alpha(_previous_alpha);
}

/// The developer's notice, in runs from the IDE only: a setup problem in a corner the toasts
/// don't use, under a small "For you, not your players" so nobody mistakes it for game text.
/// @param {Struct.GM48UI} _ui
/// @param {Struct} _rect { x, y, w, h } from gm48_ui_notice_rect
/// @param {Real} _s scale
function gm48_ui_draw_notice(_ui, _rect, _s) {
    var _born = _ui.notice.born;
    var _alpha = _ui.progress(_born, 200) * (1 - _ui.progress(_born + 7700, 300));
    var _previous_alpha = draw_get_alpha();
    draw_set_alpha(_alpha);
    var _x = _rect.x, _y = _rect.y, _w = _rect.w;
    gm48_ui_box(_x, _y, _w, _rect.h, 12 * _s, GM48_UI_PANEL, GM48_UI_HAIRLINE);
    gm48_ui_logo(_x + 20 * _s, _y + 18 * _s, 14 * _s, _s);
    gm48_ui_font("small", _s);
    gm48_ui_text(_x + 20 * _s + 52 * _s, _y + 18 * _s + 7 * _s, "For you, not your players", GM48_UI_FAINT, fa_left, fa_middle);
    gm48_ui_font("body", _s);
    draw_set_colour(GM48_UI_TEXT);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    gm48_ui_text_ext(_x + 20 * _s, _y + 18 * _s + 28 * _s, _ui.notice.text, 24 * _s, _w - 40 * _s);
    draw_set_alpha(_previous_alpha);
}

/// A small trophy cup, for places 1 to 3.
function gm48_ui_trophy(_x, _y, _size, _colour) {
    draw_set_colour(_colour);
    var _u = _size / 12;
    draw_rectangle(_x + 3 * _u, _y + 1 * _u, _x + 9 * _u, _y + 5 * _u, false);
    draw_circle(_x + 6 * _u, _y + 5 * _u, 3 * _u, false);
    draw_rectangle(_x + 1 * _u, _y + 2 * _u, _x + 2 * _u, _y + 5 * _u, false);
    draw_rectangle(_x + 10 * _u, _y + 2 * _u, _x + 11 * _u, _y + 5 * _u, false);
    draw_rectangle(_x + 5.5 * _u, _y + 8 * _u, _x + 6.5 * _u, _y + 10 * _u, false);
    draw_rectangle(_x + 3.5 * _u, _y + 10 * _u, _x + 8.5 * _u, _y + 11 * _u, false);
}

/// The leaderboard panel: your place, a page of 8, your pinned row, and the prompts.
/// @param {Struct.GM48UI} _ui
/// @param {Struct} _rect { x, y, w, h }
/// @param {Real} _s scale
function gm48_ui_draw_leaderboard(_ui, _rect, _s) {
    var _client = _ui._client;
    gm48_ui_box(_rect.x, _rect.y, _rect.w, _rect.h, 12 * _s, GM48_UI_PANEL, GM48_UI_HAIRLINE);
    var _x = _rect.x + 40 * _s, _y = _rect.y + 24 * _s, _w = _rect.w - 80 * _s;
    gm48_ui_logo(_x, _y, 28 * _s, _s);
    _y += 46 * _s;
    gm48_ui_font("heading", _s);
    gm48_ui_text(_x, _y, variable_struct_exists(_ui.config, "leaderboard_heading") ? _ui.config.leaderboard_heading : "Leaderboards", GM48_UI_SECONDARY);
    _y += 52 * _s;

    if (!is_struct(_client.leaderboards)) return;
    var _board = _client.leaderboards.board(_ui.board_id);

    if (_client.ready) {
        if (is_struct(_board.you) && !is_undefined(_board.rank)) {
            var _value = gm48_ui_best_value(_ui, _board.you.value); // a new best counts up
            gm48_ui_font("body", _s);
            gm48_ui_text(_x, _y, "Your best is " + string(_value) + ", " + gm48_ui_ordinal(_board.rank) + " on this board.", GM48_UI_MUTED);
        }
        _y += 40 * _s;
    } else {
        var _held = _client.leaderboards.held();
        var _yours = "";
        for (var _i = 0; _i < array_length(_held); ++_i) if (_held[_i].id == _ui.board_id) _yours = string(_held[_i].value);
        var _line = _yours != "" ? "You scored " + _yours + ". Sign in to gm48 to put it on this board." : "Sign in to gm48 to put your scores on this board.";
        gm48_ui_box(_x, _y - 4 * _s, _w, 56 * _s, 8 * _s, GM48_UI_STRIP, GM48_UI_HAIRLINE);
        gm48_ui_font("small", _s);
        draw_set_colour(GM48_UI_TEXT);
        draw_set_halign(fa_left);
        draw_set_valign(fa_middle);
        gm48_ui_text_ext(_x + 16 * _s, _y + 24 * _s, _line, 20 * _s, _w - 170 * _s);
        gm48_ui_draw_prompt(_ui, "sign_in", "Sign in", _x + _w - 16 * _s, _y + 9 * _s, fa_right, _s, true);
        _y += 70 * _s;
    }

    // Header row.
    var _row_h = 36 * _s;
    gm48_ui_box(_x, _y, _w, _row_h * 9 + 10 * _s, 8 * _s, GM48_UI_CANVAS, GM48_UI_HAIRLINE);
    draw_set_colour(GM48_UI_STRIP);
    draw_rectangle(_x + 1, _y + 1, _x + _w - 1, _y + _row_h, false);
    gm48_ui_font("label", _s);
    gm48_ui_text(_x + 14 * _s, _y + _row_h / 2, "RANK", GM48_UI_MUTED, fa_left, fa_middle);
    gm48_ui_text(_x + 98 * _s, _y + _row_h / 2, "PLAYER", GM48_UI_MUTED, fa_left, fa_middle);
    gm48_ui_text(_x + _w - 14 * _s, _y + _row_h / 2, "SCORE", GM48_UI_MUTED, fa_right, fa_middle);
    _y += _row_h;

    var _rows = array_concat([], _board.rows);
    var _on_page = false;
    for (var _i = 0; _i < array_length(_rows); ++_i) if (_rows[_i].is_you) _on_page = true;
    if (is_struct(_board.you) && !_on_page) {
        var _top = [];
        array_copy(_top, 0, _rows, 0, min(array_length(_rows), 7));
        _rows = array_concat(_top, [{ gap: true }, _board.you]);
    }

    if (array_length(_rows) == 0) {
        gm48_ui_font("body", _s);
        var _empty = _board.failed ? _board.note : (_board.loading ? "Loading scores" : "No scores yet. Be the first.");
        gm48_ui_text(_x + _w / 2, _y + _row_h * 2, _empty, GM48_UI_MUTED, fa_center, fa_middle);
    }

    // Rows slide in the direction of a page change.
    var _slide = _ui.motion() ? 12 * _s * _ui._page_direction * (1 - gm48_ui_ease_out(_ui.progress(_ui._page_born, 150))) : 0;
    var _pointer = _ui.pointer(), _mx = _pointer[0], _my = _pointer[1];
    for (var _i = 0; _i < array_length(_rows) && _i < 9; ++_i) {
        var _row = _rows[_i];
        var _ry = _y + _i * _row_h;
        if (variable_struct_exists(_row, "gap")) {
            gm48_ui_font("small", _s);
            gm48_ui_text(_x + _w / 2, _ry + _row_h / 2, "···", GM48_UI_FAINT, fa_center, fa_middle);
            continue;
        }
        var _you = _row.is_you || (is_struct(_board.you) && _row.user_id == _board.you.user_id && _client.ready);
        var _fill = _i mod 2 == 0 ? GM48_UI_CANVAS : GM48_UI_STRIPE;
        if (point_in_rectangle(_mx, _my, _x, _ry, _x + _w, _ry + _row_h)) _fill = GM48_UI_HOVER;
        if (_you) _fill = GM48_UI_YOU;
        draw_set_colour(_fill);
        draw_rectangle(_x + 1, _ry, _x + _w - 1, _ry + _row_h - 1, false);
        draw_set_colour(GM48_UI_HOVER);
        draw_line(_x + 1, _ry + _row_h - 1, _x + _w - 1, _ry + _row_h - 1);
        if (_you) {
            var _glow = _ui.motion() ? gm48_ui_ease_out(_ui.progress(_ui._panel_born + 150, 150)) : 1;
            var _a = draw_get_alpha();
            draw_set_alpha(_a * _glow);
            draw_set_colour(GM48_UI_SECONDARY);
            draw_rectangle(_x + 1, _ry, _x + _w - 1, _ry + _row_h - 1, true);
            draw_rectangle(_x + 2, _ry + 1, _x + _w - 2, _ry + _row_h - 2, true);
            draw_set_alpha(_a);
        }
        var _medal = _row.rank == 1 ? GM48_UI_GOLD : (_row.rank == 2 ? GM48_UI_SILVER : (_row.rank == 3 ? GM48_UI_BRONZE : GM48_UI_MUTED));
        var _cx = _x + 14 * _s + _slide;
        if (_row.rank <= 3) {
            gm48_ui_trophy(_cx, _ry + 10 * _s, 20 * _s, _medal);
            _cx += 26 * _s;
        }
        gm48_ui_font("title", _s * 0.8);
        gm48_ui_text(_cx, _ry + _row_h / 2, string(_row.rank), _medal, fa_left, fa_middle);
        gm48_ui_font(_you ? "title" : "body", _you ? _s * 0.8 : _s);
        gm48_ui_text(_x + 98 * _s + _slide, _ry + _row_h / 2, _row.player, GM48_UI_TEXT, fa_left, fa_middle);
        if (_you) {
            var _pill_x = _x + 98 * _s + _slide + gm48_ui_width(_row.player) + 10 * _s;
            gm48_ui_font("label", _s);
            var _pill_w = gm48_ui_width("YOU") + 16 * _s;
            gm48_ui_box(_pill_x, _ry + _row_h / 2 - 10 * _s, _pill_w, 20 * _s, 10 * _s, GM48_UI_SECONDARY);
            gm48_ui_text(_pill_x + _pill_w / 2, _ry + _row_h / 2, "YOU", GM48_UI_CANVAS, fa_center, fa_middle);
        }
        var _shown = _you ? gm48_ui_best_value(_ui, _row.value) : _row.value;
        gm48_ui_font(_you ? "title" : "body", _you ? _s * 0.8 : _s);
        gm48_ui_text(_x + _w - 14 * _s + _slide, _ry + _row_h / 2, _shown, GM48_UI_TEXT, fa_right, fa_middle);
    }

    // Footer: paging on the left, the two prompts on the right.
    var _fy = _rect.y + _rect.h - 54 * _s;
    var _px = _x;
    _px += gm48_ui_draw_prompt(_ui, "page_prev", "", _px, _fy, fa_left, _s) + 10 * _s;
    gm48_ui_font("small", _s);
    var _pages = "Page " + string(max(1, _board.page)) + " of " + string(_board.pages);
    gm48_ui_text(_px, _fy + 15 * _s, _pages, GM48_UI_MUTED, fa_left, fa_middle);
    _px += gm48_ui_width(_pages) + 10 * _s;
    gm48_ui_draw_prompt(_ui, "page_next", "", _px, _fy, fa_left, _s);
    var _rx = _x + _w;
    _rx -= gm48_ui_draw_prompt(_ui, "back", _ui.config.prompts.menu, _rx, _fy, fa_right, _s) + 28 * _s;
    gm48_ui_draw_prompt(_ui, "confirm", _ui.config.prompts.play_again, _rx, _fy, fa_right, _s);
}

/// Start drawing the screens with plain settings, whatever the game left set: no shader
/// (the SDF text needs GameMaker's own) and normal blending. Returns what to give
/// gm48_ui_draw_end to put the game's settings back.
/// @return {Real} the game's shader, or -1
function gm48_ui_draw_begin() {
    var _shader = shader_current();
    gpu_push_state();
    shader_reset();
    gpu_set_blendmode(bm_normal);
    return _shader;
}

/// Put back the shader and GPU settings gm48_ui_draw_begin found.
/// @param {Real} _shader what gm48_ui_draw_begin returned
function gm48_ui_draw_end(_shader) {
    gpu_pop_state();
    if (_shader != -1) shader_set(_shader);
}
