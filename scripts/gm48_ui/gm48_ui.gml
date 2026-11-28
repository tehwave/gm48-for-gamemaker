/// The package's own screens: the sign-in panel, achievement toasts and the leaderboard.
/// global.gm48.ui exists when gm48_config().ui.enabled is true (the default). obj_gm48
/// steps it and draws it, so you only call the gm48_ functions:
///
///   gm48_show_leaderboard("High Score");   // at game over
///   label = gm48_account_label();          // your menu item's text
///   gm48_account_pressed();                // when that item is chosen
///   if (gm48_wants_input()) exit;          // in your own input code
///
/// Hear panels with gm48_on(GM48_EVENT_OPENED, fn) and gm48_on(GM48_EVENT_CLOSED, fn):
/// { panel: "sign_in" or "leaderboard" } and { panel, choice: "back", "signed_in", "play_again" or "menu" }.
/// To draw the screens yourself, set ui.draw to false in gm48_config: the toasts, panels and
/// input keep working, and you draw from this struct (copy gm48_ui_draw to start). Add your
/// clickable areas with hit(), in the window pixels pointer() uses. ui.enabled false turns the
/// screens off altogether.
///
/// @param {Struct.GM48} _core
function GM48UI(_core) constructor {
    _client = _core;
    config = _core.config.ui;
    panel = "none";       // "none", "sign_in" or "leaderboard"
    board_id = -1;        // the leaderboard on screen
    toasts = [];          // [{ uuid, title, description, icon_url, strip, duration, born, state }]
    device = "keyboard";  // "keyboard", "gamepad" or "mouse": the prompts follow the last one used
    best_flash = undefined; // { id, from, to, born } while a new best counts up
    icons = {};           // achievement icon sprites by URL; -1 when one could not load
    notice = undefined;   // { text, born }: a setup problem on screen, in runs from the IDE only

    // Internal state.
    _panel_born = 0;
    _approved_at = -1;
    _strip_shown = false;   // only the first signed-out award in a session gets the strip
    _strip_session = -1;    // the client's session_generation when the strip was shown
    _gap_until = 0;
    _waiting_board = undefined; // a leaderboard asked for by name before the catalog loaded: { board, at }
    _return_board = -1;     // reopen this board after signing in from it
    _page_born = 0;
    _page_direction = 0;
    _hits = [];             // clickable prompts from the last Draw GUI, in window pixels: [{ action, x, y, w, h }]
    _view = { w: 1280, h: 720, kx: 1, ky: 1, tx: 0, ty: 0 }; // how the game's GUI maps onto the window, from the last draw
    _steps = 0;             // counts Steps, so the Step a panel closes still keeps the input
    _closed_step = -1;
    _closed_board = -1;     // the board the player closed: a call every Step doesn't reopen it...
    _closed_board_seen = false; // ...until a Step passes without that call

    // Seams that tests replace.
    _now = function() {
        return current_time;
    };
    _play_sound = function(_sound) {
        audio_play_sound(_sound, 1, false);
    };
    /// True in a run started from the IDE, where setup problems also show on screen.
    _dev_run = function() {
        return GM_build_type == "run";
    };
    _input = gm48_ui_default_input(config);

    #region Public

    /// For your own drawing: add a clickable area. Call clear_hits() once at the start of each draw.
    /// @param {String} _action "sign_in", "back", "confirm", "page_prev" or "page_next"
    /// @param {Real} _x Left edge, in the same pixels as pointer()
    /// @param {Real} _y Top edge
    /// @param {Real} _w Width
    /// @param {Real} _h Height
    static hit = function(_action, _x, _y, _w, _h) {
        array_push(_hits, { action: _action, x: _x, y: _y, w: _w, h: _h });
    };

    /// For your own drawing: forget the clickable areas, once at the start of each draw.
    static clear_hits = function() {
        _hits = [];
    };

    /// The text for your menu item: "Sign in to gm48" or "Sign out <name>".
    /// @return {String}
    static account_label = function() {
        return _client.account_label();
    };

    /// Call when your menu item is chosen: opens the sign-in panel, or signs the player out.
    static account_pressed = function() {
        if (_client.ready) {
            _client.sign_out();
            return;
        }
        open_sign_in();
    };

    /// Open the sign-in panel and ask gm48.net for a code.
    /// @param {Bool} [_from_board] true when opened from the leaderboard, which reopens after
    static open_sign_in = function(_from_board = false) {
        if (!_from_board) _return_board = -1;
        _open("sign_in");
        _approved_at = -1;
        if (_client.phase == "signed_out") _client.sign_in();
    };

    /// Open a leaderboard, on the signed-in player's page (page 1 when signed out). Before the
    /// catalog loads, a name waits and opens once it has. Safe every Step: once the player
    /// closes the board, the same call doesn't reopen it until a Step passes without it.
    /// @param {String|Real} _board The leaderboard's name as on gm48.net, or its ID.
    /// @return {Bool} False when the name is unknown, or while the player's closing holds.
    static show_leaderboard = function(_board) {
        var _same = is_struct(_waiting_board) && is_string(_board) && is_string(_waiting_board.board) && gm48_name_key(_board) == gm48_name_key(_waiting_board.board);
        if (!_same) _waiting_board = undefined; // a newer call replaces one that waits; the same one keeps its clock
        var _id = _board;
        if (_client.catalog.loaded) {
            _waiting_board = undefined;
            var _found = _client.find_leaderboard(_board);
            if (!is_struct(_found)) {
                _client._unknown_name("gm48_show_leaderboard", "leaderboard", _board);
                return false;
            }
            _id = _found.id;
        } else if (is_string(_board)) {
            if (!gm48_digits(gm48_name_key(_board))) {
                if (!_same) _waiting_board = { board: _board, at: _now() }; // a name can't be found before the catalog loads
                return true;
            }
            _id = real(gm48_name_key(_board));
        }
        if (panel == "leaderboard" && board_id == _id) return true; // already showing it: safe every Step
        if (_id == _closed_board) {
            _closed_board_seen = true; // the player closed it: a call every Step leaves it closed
            return false;
        }
        _open("leaderboard");
        board_id = _id;
        if (is_struct(_client.leaderboards)) _client.leaderboards.load_page(_id, _client.ready ? "me" : 1);
        return true;
    };

    /// Close whatever panel is open.
    /// @param {String} [_choice] reported in the closed event
    static close = function(_choice = "back") {
        _waiting_board = undefined;
        if (panel == "none") return;
        if (panel == "sign_in" && !_client.ready) {
            _client.cancel_sign_in();
            _client._hold_sign_in(); // the player closed it: a call every Step doesn't reopen it
        }
        var _closed = panel;
        panel = "none";
        if (_closed == "leaderboard") {
            _closed_board = board_id;
            _closed_board_seen = true;
        }
        _closed_step = _steps; // the key that closed it must not reach the game this Step
        _sound(config.sound.back);
        _client._emit({ type: GM48_EVENT_CLOSED, panel: _closed, choice: _choice });
        if (_closed == "sign_in" && _return_board >= 0) {
            // Sign-in opened from the board goes back to it, signed in or not.
            var _board = _return_board;
            _return_board = -1;
            show_leaderboard(_board);
        }
    };

    /// The mouse in the window pixels the screens are drawn in.
    /// @return {Array<Real>} [x, y]
    static pointer = function() {
        return [_input.mouse_x() / _view.kx - _view.tx, _input.mouse_y() / _view.ky - _view.ty];
    };

    /// True while a panel is open: skip your own input so a key isn't used twice.
    /// @return {Bool}
    static wants_input = function() {
        return panel != "none" || _closed_step == _steps;
    };

    /// How far an animation started at _start has run, 0 to 1. With reduced motion every
    /// animation is a 200 ms fade, so callers ask motion() before moving or scaling.
    /// @param {Real} _start
    /// @param {Real} _duration in ms
    /// @return {Real}
    static progress = function(_start, _duration) {
        if (config.reduced_motion) _duration = 200;
        if (_duration <= 0) return 1;
        return clamp((_now() - _start) / _duration, 0, 1);
    };

    /// False when the player asked for reduced motion: fade only, no slides or pops.
    /// @return {Bool}
    static motion = function() {
        return !config.reduced_motion;
    };

    /// obj_gm48's Async Image Loaded event passes async_load here, so an achievement icon
    /// that cannot load becomes the plain square instead of being asked for again.
    static image_loaded = function(_map) {
        if (!ds_exists(_map, ds_type_map) || !ds_map_exists(_map, "id")) return;
        var _id = _map[? "id"];
        var _status = ds_map_exists(_map, "status") ? _map[? "status"] : 0;
        if (_status >= 0) return;
        var _urls = variable_struct_get_names(icons);
        for (var _i = 0; _i < array_length(_urls); ++_i) {
            if (icons[$ _urls[_i]] == _id) icons[$ _urls[_i]] = -1;
        }
    };

    /// obj_gm48's Step calls this through global.gm48.step().
    static step = function() {
        _steps += 1;
        if (!_closed_board_seen) _closed_board = -1;
        _closed_board_seen = false;
        var _now_ms = _now();
        var _device = _input.last_device();
        if (_device != "") device = _device;

        if (_client.ready) {
            for (var _i = 0; _i < array_length(toasts); ++_i) toasts[_i].strip = false;
        }

        // The approved sign-in panel says who signed in, then closes itself.
        if (panel == "sign_in" && _client.ready) {
            if (_approved_at < 0) {
                _approved_at = _now_ms;
                _sound(config.sound.confirm);
            } else if (_now_ms - _approved_at >= 1500) {
                close("signed_in");
            }
        }

        _step_toasts(_now_ms);
        _step_input();

        if (is_struct(best_flash) && _now_ms - best_flash.born > 1200) best_flash = undefined;

        // A notice waits while a panel covers the screen, then shows for eight seconds.
        if (is_struct(notice)) {
            if (panel != "none") notice.born = _now_ms;
            else if (_now_ms - notice.born >= 8000) notice = undefined;
        }
    };

    #endregion

    #region For the core

    /// The catalog arrived: open the leaderboard that was asked for by name before it did.
    static _on_catalog = function() {
        if (is_undefined(_waiting_board)) return;
        var _waiting = _waiting_board;
        _waiting_board = undefined;
        // A panel that pops up much later, in the middle of play, would be a surprise.
        if (_now() - _waiting.at <= 5000) show_leaderboard(_waiting.board);
    };

    /// The catalog failed: a leaderboard waiting for it is dropped.
    static _on_catalog_failed = function() {
        _waiting_board = undefined;
    };

    /// The core passes every award and score event here before any listener.
    static _on_event = function(_event) {
        if (_event.type == "earned") {
            if (_event.from_hold) return; // its toast showed when it was held
            var _achievement = _client.find_achievement(_event.uuid);
            if (is_undefined(_achievement)) return;
            var _fields = { uuid: _event.uuid, title: _achievement.name, description: _achievement.description, icon_url: _achievement.icon_url, strip: false };
            // A saved sign-in that is still restoring sends the award by itself: no strip.
            if (_event.held && _client.phase == "signed_out") {
                // A sign-in that ended since (signed out or cancelled) starts a new session.
                if (_strip_shown && _strip_session != _client.session_generation) _strip_shown = false;
                if (_strip_shown) {
                    _fields.description = "Sign in to keep it";
                } else {
                    _fields.strip = true;
                    _strip_shown = true;
                    _strip_session = _client.session_generation;
                }
            }
            _toast(_fields);
            return;
        }
        if (_event.type == "scored" && !_event.held && !_event.from_hold && panel == "leaderboard" && _event.id == board_id && is_struct(_client.leaderboards)) {
            var _you = _client.leaderboards.board(board_id).you;
            var _info = _client.find_leaderboard(board_id);
            if (!is_struct(_you) || is_undefined(_info)) return;
            var _old = gm48_score_number(_you.value), _new = gm48_score_number(_event.value);
            if (is_undefined(_old) || is_undefined(_new)) return;
            if (_info.descending ? _new > _old : _new < _old) best_flash = { id: board_id, from: _you.value, to: _event.value, born: _now() };
        }
    };

    /// Show a setup problem on screen, for the developer, in runs from the IDE. It replaces
    /// any notice already showing. A built game never shows one.
    /// @param {String} _text
    static _notice = function(_text) {
        if (!_dev_run()) return;
        notice = { text: _text, born: _now() };
    };

    /// Queue a toast. The fields are { uuid, title, description, icon_url, strip }.
    static _toast = function(_fields) {
        _fields.duration = _fields.strip ? 8000 : 4000;
        _fields.born = -1;
        _fields.state = "queued";
        array_push(toasts, _fields);
    };

    #endregion

    #region Internal

    static _open = function(_panel) {
        _waiting_board = undefined;
        panel = _panel;
        _panel_born = _now();
        _client._emit({ type: GM48_EVENT_OPENED, panel: _panel });
    };

    static _sound = function(_sound) {
        if (is_real(_sound) && _sound >= 0) _play_sound(_sound);
    };

    static _step_toasts = function(_now_ms) {
        // Retire finished toasts; each one leaving opens a 500 ms gap before the next.
        for (var _i = array_length(toasts) - 1; _i >= 0; --_i) {
            var _toast = toasts[_i];
            if (_toast.state == "queued") continue;
            var _elapsed = _now_ms - _toast.born;
            if (_elapsed >= 200 + _toast.duration + 300) {
                array_delete(toasts, _i, 1);
                _gap_until = _now_ms + 500;
            } else {
                _toast.state = _elapsed < 200 ? "in" : (_elapsed < 200 + _toast.duration ? "shown" : "out");
            }
        }
        // Show waiting toasts, at most two at a time.
        var _visible = 0;
        for (var _i = 0; _i < array_length(toasts); ++_i) if (toasts[_i].state != "queued") _visible += 1;
        for (var _i = 0; _i < array_length(toasts) && _visible < 2 && _now_ms >= _gap_until; ++_i) {
            if (toasts[_i].state != "queued") continue;
            toasts[_i].born = _now_ms;
            toasts[_i].state = "in";
            _visible += 1;
            _sound(config.sound.toast);
        }
    };

    static _step_input = function() {
        if (_input.clicked()) {
            var _pointer = pointer(), _mx = _pointer[0], _my = _pointer[1];
            for (var _i = 0; _i < array_length(_hits); ++_i) {
                var _hit = _hits[_i];
                if (point_in_rectangle(_mx, _my, _hit.x, _hit.y, _hit.x + _hit.w, _hit.y + _hit.h)) {
                    _act(_hit.action);
                    return;
                }
            }
        }
        var _actions = ["sign_in", "back", "confirm", "page_prev", "page_next"];
        for (var _i = 0; _i < array_length(_actions); ++_i) {
            if (_input.pressed(_actions[_i])) {
                _act(_actions[_i]);
                return;
            }
        }
    };

    static _act = function(_action) {
        switch (_action) {
            case "sign_in":
                if (_client.ready) return;
                if (panel == "leaderboard") {
                    _return_board = board_id;
                    open_sign_in(true);
                    return;
                }
                if (panel != "none") return;
                for (var _i = 0; _i < array_length(toasts); ++_i) {
                    if (toasts[_i].strip && toasts[_i].state != "queued") {
                        open_sign_in();
                        return;
                    }
                }
                return;
            case "back":
                if (panel == "leaderboard") close("menu");
                else close("back");
                return;
            case "confirm":
                // On the sign-in panel: open gm48.net in the player's browser, code filled in.
                if (panel == "sign_in" && _client.phase == "waiting") {
                    _sound(config.sound.confirm);
                    _client.open_sign_in_page();
                    return;
                }
                if (panel == "leaderboard") {
                    _sound(config.sound.confirm);
                    close("play_again");
                }
                return;
            case "page_prev":
            case "page_next":
                if (panel != "leaderboard" || !is_struct(_client.leaderboards)) return;
                var _board = _client.leaderboards.board(board_id);
                var _step = _action == "page_next" ? 1 : -1;
                var _page = _board.page + _step;
                if (_board.loading || _page < 1 || _page > _board.pages) return;
                _client.leaderboards.load_page(board_id, _page);
                _page_born = _now();
                _page_direction = _step;
                return;
        }
    };

    #endregion
}

/// The keys and buttons the screens listen to. Keyboard: Enter, Esc, Left, Right and your
/// sign-in key (F1 by default). Gamepad: A, B, LB/RB or the d-pad, and View (Select).
/// @param {Struct} _config gm48_settings().ui
function gm48_ui_default_input(_config) {
    return {
        sign_in_key: _config.sign_in_key,
        _mouse: [-1, -1],
        pressed: function(_action) {
            var _pad = false;
            for (var _d = 0; _d < 4; ++_d) {
                if (!gamepad_is_connected(_d)) continue;
                switch (_action) {
                    case "confirm": _pad = _pad || gamepad_button_check_pressed(_d, gp_face1); break;
                    case "back": _pad = _pad || gamepad_button_check_pressed(_d, gp_face2); break;
                    case "sign_in": _pad = _pad || gamepad_button_check_pressed(_d, gp_select); break;
                    case "page_prev": _pad = _pad || gamepad_button_check_pressed(_d, gp_shoulderl) || gamepad_button_check_pressed(_d, gp_padl); break;
                    case "page_next": _pad = _pad || gamepad_button_check_pressed(_d, gp_shoulderr) || gamepad_button_check_pressed(_d, gp_padr); break;
                }
            }
            switch (_action) {
                case "confirm": return _pad || keyboard_check_pressed(vk_enter);
                case "back": return _pad || keyboard_check_pressed(vk_escape);
                case "sign_in": return _pad || keyboard_check_pressed(sign_in_key);
                case "page_prev": return _pad || keyboard_check_pressed(vk_left);
                case "page_next": return _pad || keyboard_check_pressed(vk_right);
            }
            return false;
        },
        last_device: function() {
            for (var _d = 0; _d < 4; ++_d) {
                if (!gamepad_is_connected(_d)) continue;
                for (var _b = gp_face1; _b <= gp_padr; ++_b) if (gamepad_button_check_pressed(_d, _b)) return "gamepad";
            }
            if (keyboard_check_pressed(vk_anykey)) return "keyboard";
            var _mx = device_mouse_x_to_gui(0), _my = device_mouse_y_to_gui(0);
            var _moved = _mouse[0] >= 0 && (_mx != _mouse[0] || _my != _mouse[1]);
            _mouse[0] = _mx;
            _mouse[1] = _my;
            if (_moved || mouse_check_button_pressed(mb_left)) return "mouse";
            return "";
        },
        mouse_x: function() { return device_mouse_x_to_gui(0); },
        mouse_y: function() { return device_mouse_y_to_gui(0); },
        clicked: function() { return mouse_check_button_pressed(mb_left); },
    };
}
