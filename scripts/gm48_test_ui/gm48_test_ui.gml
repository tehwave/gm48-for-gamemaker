/// Fake input for GM48UI: press actions and move or click the mouse from a test.
function gm48_test_ui_input() {
    return {
        pressed_now: [], device_now: "", mouse: [0, 0], click: false,
        pressed: function(_action) { return array_contains(pressed_now, _action); },
        last_device: function() { return device_now; },
        mouse_x: function() { return mouse[0]; },
        mouse_y: function() { return mouse[1]; },
        clicked: function() { return click; },
    };
}

/// A signed-out test client with the catalog, a fake clock and fake input on its screens.
function gm48_test_ui_client() {
    var _client = gm48_test_client_with_catalog({ leaderboards: true, achievements: true, multiplayer: false });
    var _ui = _client.ui;
    _ui._now = function() { return global.gm48_fake_time; };
    _ui._input = gm48_test_ui_input();
    global.gm48_test_sounds = [];
    _ui._play_sound = function(_sound) { array_push(global.gm48_test_sounds, _sound); };
    return _client;
}

/// Press one action for one Step.
function gm48_test_ui_press(_client, _action) {
    _client.ui._input.pressed_now = [_action];
    _client.ui.step();
    _client.ui._input.pressed_now = [];
}

/// Let time pass, stepping the screens.
function gm48_test_ui_wait(_client, _ms) {
    global.gm48_fake_time += _ms;
    _client.ui.step();
}

/// How many toasts are on screen.
function gm48_test_ui_visible(_ui) {
    var _count = 0;
    for (var _i = 0; _i < array_length(_ui.toasts); ++_i) if (_ui.toasts[_i].state != "queued") _count += 1;
    return _count;
}

/// Checks for GM48UI: the package's own screens, toasts and input.
function gm48_test_ui() {
    // Custom drawing: hit areas come from ui.hit, and draw is on by default.
    var _d = gm48_test_ui_client();
    _d.ui.show_leaderboard(3);
    _d.ui.clear_hits();
    _d.ui.hit("back", 10, 10, 50, 20);
    _d.ui._input.mouse = [20, 15];
    _d.ui._input.click = true;
    _d.ui.step();
    gm48_check(_d.ui.panel == "none", "a custom hit area closes the board");
    gm48_check(gm48_config().ui.draw == true, "the package draws its screens by default");
    _d.dispose();

    var _first = "aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee";
    var _second = "bbbbbbbb-bbbb-4ccc-8ddd-eeeeeeeeeeee";

    // Turned off, there are no screens.
    var _config = gm48_settings();
    _config.ui.enabled = false;
    var _off = new GM48(_config);
    gm48_check(is_undefined(_off.ui), "ui.enabled false creates no ui");
    _off.dispose();

    var _client = gm48_test_ui_client();
    var _ui = _client.ui;

    // The menu item.
    gm48_check(_ui.account_label() == "Sign in to GM48", "account_label signed out");
    gm48_check(!_ui.wants_input(), "no panel, no input wanted");

    // A held award shows a long toast with the sign-in strip; only the first gets it.
    _client.achievements.award(_first);
    _ui.step();
    gm48_check(array_length(_ui.toasts) == 1 && _ui.toasts[0].strip && _ui.toasts[0].title == "First Flight", "a held award toasts with the strip");
    gm48_check(_ui.toasts[0].duration == 8000 && _ui.toasts[0].icon_url == "https://gm48.test/l1.png", "the strip toast lasts 8 s and carries the icon");
    _client.achievements.award(_second);
    _ui.step();
    gm48_check(!_ui.toasts[1].strip && _ui.toasts[1].description == "Sign in to keep it", "only the first held award gets the strip");
    gm48_check(gm48_test_ui_visible(_ui) == 2, "two toasts can show at once");
    gm48_check(array_length(global.gm48_test_sounds) == 0, "no sound is set, so none plays");

    // F1 opens sign-in while a strip is on screen.
    gm48_test_ui_press(_client, "sign_in");
    gm48_check(_ui.panel == "sign_in" && _ui.wants_input() && _client.phase == "requesting_code", "sign_in input opens the panel and starts sign-in");

    // Signing in removes the strip and sends each held award once.
    var _count = array_length(global.gm48_sent);
    gm48_test_reply(_client, 200, gm48_test_code_reply());
    gm48_test_reply_after_poll(_client, 5000, { token_type: "Bearer", access_token: "access-1", refresh_token: "refresh-1", expires_in: 3600 });
    gm48_test_reply(_client, 200, { data: { id: 7, name: "Ada", avatar_asset: "" } });
    _ui.step();
    gm48_check(!_ui.toasts[0].strip, "signing in removes the strip");
    gm48_check(_ui.account_label() == "Sign out Ada", "account_label signed in");
    gm48_test_reply(_client, 200, { data: [] });
    var _toasts_before = array_length(_ui.toasts);
    gm48_test_reply(_client, 201, {});
    gm48_test_reply(_client, 201, {});
    var _awards = 0;
    for (var _i = _count; _i < array_length(global.gm48_sent); ++_i) if (string_pos("/award", global.gm48_sent[_i].url) > 0) _awards += 1;
    gm48_check(_awards == 2, "each held award is sent once (sent " + string(_awards) + ")");
    gm48_check(array_length(_client.achievements.held()) == 0 && _client.achievements.earned(_first) && _client.achievements.earned(_second), "each held award is sent and lands");
    gm48_check(array_length(_ui.toasts) == _toasts_before, "confirming held awards shows no second toast");

    // The approved panel closes itself after 1500 ms.
    var _closed = [];
    _client.on(GM48_EVENT_CLOSED, method({ closed: _closed }, function(_info) { array_push(closed, _info); }));
    gm48_check(_ui.panel == "sign_in", "the approved panel stays a moment");
    gm48_test_ui_wait(_client, 1499);
    gm48_check(_ui.panel == "sign_in", "still open just before 1500 ms");
    gm48_test_ui_wait(_client, 2);
    gm48_check(_ui.panel == "none" && array_length(_closed) == 1 && _closed[0].panel == "sign_in" && _closed[0].choice == "signed_in", "the approved panel closes itself");

    // Toasts leave after their time, then the queue moves on with a gap.
    gm48_test_ui_wait(_client, 9000);
    gm48_check(array_length(_ui.toasts) == 0, "toasts leave after in, shown and out");
    gm48_test_ui_wait(_client, 500);

    // At most two visible; the third waits for the gap.
    _ui._toast({ uuid: "x1", title: "A", description: "", icon_url: "", strip: false });
    _ui._toast({ uuid: "x2", title: "B", description: "", icon_url: "", strip: false });
    _ui._toast({ uuid: "x3", title: "C", description: "", icon_url: "", strip: false });
    _ui.step();
    gm48_check(gm48_test_ui_visible(_ui) == 2 && _ui.toasts[2].state == "queued", "a third toast waits");
    gm48_test_ui_wait(_client, 200 + 4000 + 300);
    gm48_check(_ui.toasts[0].state == "queued" && _ui.toasts[0].title == "C", "the waiting toast holds for the gap");
    gm48_test_ui_wait(_client, 500);
    gm48_check(_ui.toasts[0].state != "queued", "after the gap the next toast shows");
    gm48_test_ui_wait(_client, 6000);

    // A confirmed award toasts for 4 s with no strip.
    _ui._on_event({ type: "earned", uuid: _first, held: false, from_hold: false });
    _ui.step();
    gm48_check(_ui.toasts[0].duration == 4000 && !_ui.toasts[0].strip && _ui.toasts[0].description == "Drift across the first valley", "a confirmed award toasts for 4 s");
    gm48_test_ui_wait(_client, 6000);

    // The leaderboard opens on the player's page and pages with left and right.
    _ui.show_leaderboard(3);
    gm48_check(_ui.panel == "leaderboard" && string_pos("leaderboards/3?page=me", gm48_test_last_sent().url) > 0, "show_leaderboard opens on the player's page");
    gm48_test_reply(_client, 200, gm48_test_page_reply(2, 3, 20, 11, 9, 8, 11));
    gm48_test_ui_press(_client, "page_next");
    gm48_check(string_pos("?page=3", gm48_test_last_sent().url) > 0, "right asks for the next page");
    gm48_test_reply(_client, 200, gm48_test_page_reply(3, 3, 20, 11, 17, 4));
    _count = array_length(global.gm48_sent);
    gm48_test_ui_press(_client, "page_next");
    gm48_check(array_length(global.gm48_sent) == _count, "there is no page after the last");
    gm48_test_ui_press(_client, "page_prev");
    gm48_check(string_pos("?page=2", gm48_test_last_sent().url) > 0, "left asks for the previous page");

    // A new best on the open board sets best_flash.
    _client._active = undefined;
    _client._queue = [];
    _client.leaderboards.board(3).you = { rank: 11, user_id: 7, player: "Ada", value: "3900", is_you: true };
    _ui._on_event({ type: "scored", id: 3, value: 3500, held: false, from_hold: false }); // board 3 is lower-is-better
    gm48_check(is_struct(_ui.best_flash) && _ui.best_flash.from == "3900" && _ui.best_flash.to == 3500, "a new best on an open board sets best_flash");

    // Enter and Esc close the board with the player's choice.
    gm48_test_ui_press(_client, "confirm");
    gm48_check(_ui.panel == "none" && _closed[array_length(_closed) - 1].choice == "play_again", "the closed event reports play_again");
    _ui.step(); _ui.step(); // a Step without the call lets the closed board open again
    _ui.show_leaderboard(3);
    _client._active = undefined;
    _client._queue = [];
    gm48_test_ui_press(_client, "back");
    gm48_check(_closed[array_length(_closed) - 1].choice == "menu" && _closed[array_length(_closed) - 1].panel == "leaderboard", "Esc on the board reports menu");

    // A click on a prompt's rectangle counts as its action and switches to the mouse.
    _ui.step(); _ui.step(); // a Step without the call lets the closed board open again
    _ui.show_leaderboard(3);
    _client._active = undefined;
    _client._queue = [];
    _ui._hits = [{ action: "confirm", x: 100, y: 100, w: 80, h: 30 }];
    _ui._input.mouse = [120, 110];
    _ui._input.click = true;
    _ui._input.device_now = "mouse";
    _ui.step();
    _ui._input.click = false;
    gm48_check(_ui.panel == "none" && _ui.device == "mouse" && _closed[array_length(_closed) - 1].choice == "play_again", "a click on a prompt counts as its action");

    // Signing out from the menu item.
    _ui.account_pressed();
    gm48_check(!_client.ready && _ui.account_label() == "Sign in to GM48", "account_pressed signs out when signed in");

    // Esc on the sign-in panel cancels sign-in.
    _ui.account_pressed();
    gm48_check(_ui.panel == "sign_in" && _client.phase == "requesting_code", "account_pressed opens sign-in when signed out");
    gm48_test_ui_press(_client, "back");
    gm48_check(_ui.panel == "none" && _client.phase == "signed_out" && _closed[array_length(_closed) - 1].choice == "back", "Esc cancels sign-in");
    gm48_check(_client.catalog.loaded, "cancelling sign-in keeps the catalog");

    // The sign-in key does nothing without a strip on screen.
    gm48_test_ui_press(_client, "sign_in");
    gm48_check(_ui.panel == "none", "sign_in input needs a strip on screen");

    // A configured toast sound plays once per toast.
    _ui.config.sound.toast = 1234;
    _ui._toast({ uuid: "s1", title: "S", description: "", icon_url: "", strip: false });
    _ui.step();
    _ui.step();
    gm48_check(array_length(global.gm48_test_sounds) == 1 && global.gm48_test_sounds[0] == 1234, "a configured toast sound plays once");

    // Timing helpers and reduced motion.
    var _start = global.gm48_fake_time;
    global.gm48_fake_time += 100;
    gm48_check(abs(_ui.progress(_start, 200) - 0.5) < 0.001, "progress is the share of the duration");
    gm48_check(_ui.progress(_start, 50) == 1, "progress stops at 1");
    gm48_check(abs(gm48_ui_ease_out(0.5) - 0.875) < 0.001, "ease_out is a cubic ease-out");
    gm48_check(gm48_ui_ease_back(1) == 1 && gm48_ui_ease_back(0.7) > 1, "ease_back overshoots, then settles");
    _ui.config.reduced_motion = true;
    gm48_check(abs(_ui.progress(_start, 600) - 0.5) < 0.001 && !_ui.motion(), "reduced motion turns every progress into a 200 ms fade");
    _client.dispose();

    // The view: how the game's GUI maps onto the window.
    var _view = gm48_ui_view(480, 270, [0, 0, 1280, 720], 1280, 720);
    gm48_check(_view.w == 1280 && _view.h == 720 && abs(_view.kx - 0.375) < 0.0001 && abs(_view.ky - 0.375) < 0.0001 && _view.tx == 0 && _view.ty == 0, "a 480x270 GUI on a 1280x720 window draws in 1280x720 window pixels");
    _view = gm48_ui_view(480, 270, [0, 68.75, 1000, 631.25], 1000, 700);
    gm48_check(_view.w == 1000 && abs(_view.kx - 0.48) < 0.0001 && abs(_view.ty - 0.25) < 0.0001, "a letterboxed window snaps the canvas to a whole pixel");
    _view = gm48_ui_view(1000, 700, [0, 68.75, 1000, 631.25], 1000, 700);
    gm48_check(_view.w == 1000 && _view.h == 562.5 && _view.kx == 1 && _view.ky == 1 && _view.tx == 0 && _view.ty == 69, "with a maximised GUI the screens still stay inside the game's area");
    _view = gm48_ui_view(500, 350, [0, 68.75, 1000, 631.25], 1000, 700);
    gm48_check(abs(_view.kx - 0.5) < 0.0001 && abs(_view.ky - 0.5) < 0.0001 && _view.ty == 69, "a maximised GUI at half scale maps half a unit per pixel");
    _view = gm48_ui_view(1280, 720, [0, 0, 1636, 1227], 1636, 1218);
    gm48_check(_view.w == 1636 && _view.h == 1218 && _view.ty == 0, "a game area reported larger than the window is clipped to the window");
    _view = gm48_ui_view(1920, 1080, [0, 0, 1280, 720], 1280, 720);
    gm48_check(abs(_view.kx - 1.5) < 0.0001, "a GUI bigger than the window scales down");
    // A GUI shaped unlike the game's area is stretched by a different amount on each axis.
    _view = gm48_ui_view(640, 480, [0, 0, 1280, 720], 1280, 720);
    gm48_check(abs(_view.kx - 0.5) < 0.0001 && abs(_view.ky - 480 / 720) < 0.0001, "a 4:3 GUI on a 16:9 window maps each axis on its own");
    // A GUI sized like the window on purpose, while the game area is letterboxed, is not
    // maximised when the game says so: it starts at the game area's corner.
    _view = gm48_ui_view(1600, 1000, [0, 50, 1600, 950], 1600, 1000, false);
    gm48_check(_view.ty == 0 && abs(_view.ky - 1000 / 900) < 0.0001, "gui_maximised false measures from the game's area");
    _view = gm48_ui_view(1600, 1000, [0, 50, 1600, 950], 1600, 1000, true);
    gm48_check(_view.ty == 50 && _view.ky == 1, "gui_maximised true measures from the window's corner");

    // The pointer follows the view.
    _client = gm48_test_ui_client();
    _client.ui._view = gm48_ui_view(480, 270, [0, 0, 1280, 720], 1280, 720);
    _client.ui._input.mouse = [48, 27];
    var _pointer = _client.ui.pointer();
    gm48_check(abs(_pointer[0] - 128) < 0.001 && abs(_pointer[1] - 72) < 0.001, "the mouse is read in window pixels");
    _client.ui._view = gm48_ui_view(1000, 700, [0, 68.75, 1000, 631.25], 1000, 700);
    _client.ui._input.mouse = [100, 169];
    _pointer = _client.ui.pointer();
    gm48_check(abs(_pointer[0] - 100) < 0.001 && abs(_pointer[1] - 100) < 0.001, "with a maximised GUI the mouse is measured from the game's area");
    _client.ui._view = gm48_ui_view(640, 480, [0, 0, 1280, 720], 1280, 720);
    _client.ui._input.mouse = [320, 240];
    _pointer = _client.ui.pointer();
    gm48_check(abs(_pointer[0] - 640) < 0.001 && abs(_pointer[1] - 360) < 0.001, "with a 4:3 GUI on a 16:9 window the mouse lands where it points");
    _client.dispose();

    // Layout: one scale from the shortest side, panels fitted inside the safe margin.
    var _layout = gm48_ui_layout(1280, 720, "top_right");
    gm48_check(abs(_layout.scale - 0.9) < 0.0001 && _layout.margin == 36, "720 px tall: scale 0.9, a 36 px safe margin");
    gm48_check(abs(gm48_ui_layout(1280, 800).scale - 1) < 0.0001 && abs(gm48_ui_layout(1920, 1080).scale - 1.35) < 0.0001 && abs(gm48_ui_layout(3840, 2160).scale - 2.7) < 0.0001, "the scale follows the shortest side");
    gm48_check(abs(gm48_ui_layout(480, 270).scale - 0.7) < 0.0001, "small windows keep text readable");
    gm48_check(abs(gm48_ui_layout(1280, 720, "top_right", 1.25).scale - 1.125) < 0.0001, "ui.scale multiplies the scale");
    var _sizes = [[1280, 720], [1920, 1080], [3840, 2160], [1280, 800], [640, 360], [480, 270], [800, 600], [2560, 1080], [720, 1280], [390, 844]];
    for (var _i = 0; _i < array_length(_sizes); ++_i) {
        var _w = _sizes[_i][0], _h = _sizes[_i][1];
        _layout = gm48_ui_layout(_w, _h, "top_right");
        var _m = _layout.margin;
        var _inside = function(_r, _w, _h, _m) { return _r.x >= _m - 1 && _r.y >= _m - 1 && _r.x + _r.w <= _w - _m + 1 && _r.y + _r.h <= _h - _m + 1; };
        var _centred = abs(_layout.sign_in.x + _layout.sign_in.w / 2 - _w / 2) <= 1 && abs(_layout.leaderboard.y + _layout.leaderboard.h / 2 - _h / 2) <= 1;
        var _toast_ok = _layout.toast.x >= _m && _layout.toast.x + _layout.toast.w <= _w - _m && _layout.toast.y >= _m;
        gm48_check(_inside(_layout.sign_in, _w, _h, _m) && _inside(_layout.leaderboard, _w, _h, _m) && _centred && _toast_ok, "at " + string(_w) + "x" + string(_h) + " every screen fits inside the safe margin, centred");
    }
    var _corners = ["top_left", "top_right", "bottom_left", "bottom_right"];
    for (var _c = 0; _c < array_length(_corners); ++_c) {
        _layout = gm48_ui_layout(1280, 720, _corners[_c]);
        var _bottom = string_pos("bottom", _corners[_c]) == 1;
        var _m = _layout.margin;
        var _ok = _layout.toast.x >= _m && _layout.toast.x + _layout.toast.w <= 1280 - _m && (_bottom ? _layout.toast.y + _layout.toast.h <= 720 - _m && _layout.toast_direction == -1 : _layout.toast.y == _m && _layout.toast_direction == 1);
        gm48_check(_ok, "the " + _corners[_c] + " toast stays inside the margin");
    }
}

/// Checks for the review fixes: the closing key stays with the package, and sign-in from a board returns to it.
function gm48_test_ui_review() {
    var _client = gm48_test_ui_client();
    var _ui = _client.ui;
    var _closed = [];
    _client.on(GM48_EVENT_CLOSED, method({ closed: _closed }, function(_info) { array_push(closed, _info); }));

    // The key that closes a panel is not handed to the game in the same Step.
    _ui.show_leaderboard(3);
    gm48_test_reply(_client, 200, gm48_test_page_reply(1, 1, 3, undefined, 1, 3));
    gm48_test_ui_press(_client, "confirm");
    gm48_check(_ui.panel == "none" && _ui.wants_input(), "wants_input stays true in the Step a panel closes");
    _ui.step();
    gm48_check(!_ui.wants_input(), "and is false from the next Step");

    // Sign-in opened from the board returns to the board when it is left.
    _ui.step(); // a Step without the call lets the closed board open again
    _ui.show_leaderboard(3);
    gm48_test_reply(_client, 200, gm48_test_page_reply(1, 1, 3, undefined, 1, 3));
    gm48_test_ui_press(_client, "sign_in");
    gm48_check(_ui.panel == "sign_in", "Sign in on the board opens sign-in");
    _client._active = undefined;
    _client._queue = [];
    gm48_test_ui_press(_client, "back");
    gm48_check(_ui.panel == "leaderboard" && _ui.board_id == 3, "Back from that sign-in returns to the board");
    _client._active = undefined;
    _client._queue = [];
    gm48_test_ui_press(_client, "back");
    gm48_check(_ui.panel == "none" && _closed[array_length(_closed) - 1].panel == "leaderboard", "the board then closes as usual");

    // A later sign-in from the menu does not bring back an old board.
    _ui.step();
    _ui.account_pressed();
    gm48_test_reply(_client, 200, gm48_test_code_reply());
    gm48_test_reply_after_poll(_client, 5000, { token_type: "Bearer", access_token: "access-1", refresh_token: "refresh-1", expires_in: 3600 });
    gm48_test_reply(_client, 200, { data: { id: 7, name: "Ada", avatar_asset: "" } });
    _ui.step();
    gm48_test_ui_wait(_client, 1600);
    gm48_check(_ui.panel == "none", "signing in from the menu closes to the game, not to an old board");
    _client.dispose();
}

/// Checks for opening the sign-in page from the panel.
function gm48_test_ui_open_page() {
    var _client = gm48_test_ui_client();
    var _ui = _client.ui;
    global.gm48_test_opened = [];
    _client._open_url = function(_url) { array_push(global.gm48_test_opened, _url); };
    _ui.account_pressed();
    gm48_test_ui_press(_client, "confirm");
    gm48_check(array_length(global.gm48_test_opened) == 0 && _ui.panel == "sign_in", "confirm opens nothing before there is a code");
    gm48_test_reply(_client, 200, gm48_test_code_reply());
    gm48_test_ui_press(_client, "confirm");
    gm48_check(array_length(global.gm48_test_opened) == 1 && global.gm48_test_opened[0] == "https://gm48.test/device?user_code=BCDFGHJK", "confirm opens the sign-in page with the code filled in");
    gm48_check(_ui.panel == "sign_in", "the panel stays open, waiting for the approval");
    _client.dispose();
}

/// Checks for the drawing helpers that need no screen.
function gm48_test_ui_draw() {
    var _client = gm48_test_ui_client();
    var _ui = _client.ui;

    // A failed icon load keeps the square, and is never asked for again.
    _ui.icons[$ "https://gm48.test/s1.png"] = -1;
    gm48_check(gm48_ui_icon(_ui, "https://gm48.test/s1.png") == -1, "a failed icon stays the square");
    gm48_check(_ui.icons[$ "https://gm48.test/s1.png"] == -1, "a failed icon is not retried");
    gm48_check(gm48_ui_icon(_ui, "") == -1, "no URL, no icon");
    _ui.image_loaded(ds_map_create());
    var _map = ds_map_create();
    _map[? "id"] = 4321;
    _map[? "status"] = -1;
    _ui.icons[$ "https://gm48.test/s9.png"] = 4321;
    _ui.image_loaded(_map);
    ds_map_destroy(_map);
    gm48_check(_ui.icons[$ "https://gm48.test/s9.png"] == -1, "an icon that fails to load becomes the square");

    // Words and keys the screens print.
    gm48_check(gm48_ui_ordinal(1) == "1st" && gm48_ui_ordinal(2) == "2nd" && gm48_ui_ordinal(3) == "3rd" && gm48_ui_ordinal(4) == "4th", "ordinals 1 to 4");
    gm48_check(gm48_ui_ordinal(11) == "11th" && gm48_ui_ordinal(12) == "12th" && gm48_ui_ordinal(13) == "13th" && gm48_ui_ordinal(21) == "21st" && gm48_ui_ordinal(23) == "23rd" && gm48_ui_ordinal(112) == "112th", "ordinals in the teens and beyond");
    gm48_check(gm48_ui_key_label(_ui, "sign_in") == "F1" && gm48_ui_key_label(_ui, "back") == "Esc" && gm48_ui_key_label(_ui, "page_next") == ">", "keyboard key caps");
    _ui.device = "gamepad";
    gm48_check(gm48_ui_key_label(_ui, "confirm") == "A" && gm48_ui_key_label(_ui, "back") == "B" && gm48_ui_key_label(_ui, "sign_in") == "View" && gm48_ui_key_label(_ui, "page_prev") == "LB", "gamepad buttons");
    gm48_check(gm48_ui_format_code("bcdfghjk") == "BCDF-GHJK", "the code is grouped in fours");

    // In browsers F1 opens the browser's help, so the sign-in key is F2 there.
    gm48_check(gm48_ui_default_sign_in_key(browser_not_a_browser) == vk_f1 && gm48_ui_default_sign_in_key(browser_chrome) == vk_f2, "the sign-in key is F1 on desktop, F2 in browsers");
    _ui.device = "keyboard";
    _ui.config.sign_in_key = vk_f2;
    gm48_check(gm48_ui_key_label(_ui, "sign_in") == "F2", "the F2 key cap");

    // The screens draw with plain blending and no shader, whatever the game left set, and put
    // the game's settings back afterwards.
    gpu_set_blendmode(bm_add);
    var _saved = gm48_ui_draw_begin();
    gm48_check(gpu_get_blendmode() == bm_normal && shader_current() == -1, "the screens draw with normal blending and no shader");
    gm48_ui_draw_end(_saved);
    gm48_check(gpu_get_blendmode() == bm_add, "the game's blend mode is put back");
    gpu_set_blendmode(bm_normal);
    _client.dispose();
}

/// Showing the open board every Step does nothing.
function gm48_test_ui_every_step() {
    var _u = gm48_test_ui_client();
    global.gm48_test_opens = 0;
    _u.on(GM48_EVENT_OPENED, function(_e) { global.gm48_test_opens += 1; });
    repeat (60) _u.ui.show_leaderboard("Fastest run");
    gm48_check(global.gm48_test_opens == 1, "showing the open board every Step opens it once");
    var _before = array_length(global.gm48_sent);
    gm48_check(_u.ui.show_leaderboard(3), "showing the open board by ID answers true");
    gm48_check(array_length(global.gm48_sent) == _before && global.gm48_test_opens == 1, "the open board is not reloaded or reopened");
    _u.ui.close();
    gm48_check(!_u.ui.show_leaderboard(3) && global.gm48_test_opens == 1, "right after the player closes it, the same call doesn't reopen it");
    _u.ui.step();
    _u.ui.step();
    _u.ui.show_leaderboard(3);
    gm48_check(global.gm48_test_opens == 2, "after closing and a Step without the call, the board opens again");
    _u.dispose();
}

/// In runs from the IDE, setup problems also show on screen; built games never show them.
function gm48_test_ui_notice() {
    var _n = gm48_test_ui_client();
    _n.ui._dev_run = function() { return true; };
    _n._log = function(_line) {};
    _n._problem("x", "First.");
    _n._problem("y", "Second.");
    gm48_check(_n.ui.notice.text == "Second.", "the newest notice shows, one at a time");
    _n._problem("x", "First.");
    gm48_check(_n.ui.notice.text == "Second.", "a problem already said does not show again");
    gm48_test_ui_wait(_n, 8100);
    gm48_check(is_undefined(_n.ui.notice), "a notice leaves after eight seconds");
    _n.dispose();
    var _p = gm48_test_ui_client();
    _p.ui._dev_run = function() { return false; };
    _p._log = function(_line) {};
    _p._problem("x", "First.");
    gm48_check(is_undefined(_p.ui.notice), "a built game never shows notices");
    _p.dispose();
    var _b = gm48_ui_notice_rect(gm48_ui_layout(1280, 720, "bottom_left"), 1280, 720);
    var _r = gm48_ui_notice_rect(gm48_ui_layout(1280, 720, "top_right"), 1280, 720);
    gm48_check(_b.x > 640 && _r.x < 640, "the notice sits in the bottom corner away from the toasts");
    var _small = gm48_ui_notice_rect(gm48_ui_layout(320, 180, "top_right"), 320, 180);
    gm48_check(_small.x >= 0 && _small.x + _small.w <= 320 && _small.y + _small.h <= 180, "the notice fits a small window");
}
