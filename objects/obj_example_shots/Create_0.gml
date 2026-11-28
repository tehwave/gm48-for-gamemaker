/// @description Visits every example screen in a faked state and saves a screenshot of each.
/// Run with tools/shots.sh. Networking is stubbed: nothing reaches gm48.net or the relay.
exception_unhandled_handler(function(_exception) {
    show_debug_message("GM48SHOTS FAIL unhandled: " + string(_exception.longMessage));
    game_end();
    return 0;
});
var _config = gm48_settings();
_config.game_id = 12;
_config.client_id = "example";
_config.modules = { leaderboards: true, achievements: true, multiplayer: true };
global.gm48 = new GM48(_config);
global.gm48._send_http = function(_url, _method, _headers, _body) { return -1; };
global.gm48.multiplayer.relay._socket_send = function(_buffer, _size) { return _size; };

/// Put the client into a signed-in state without the network.
global.example_ready_as = function(_name) {
    var _gm48 = global.gm48;
    _gm48.ready = true;
    _gm48.phase = "ready";
    _gm48.user = { id: 7, name: _name, avatar: "" };
};

// The catalog, as gm48.net would send it, so achievements and boards have names.
global.gm48._received_catalog(200, { data: {
    id: 12, name: "Lantern Drift",
    achievements: [
        { uuid: "aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee", name: "First Flight", description: "Drift across the first valley", icons: { small: "" } },
        { uuid: "bbbbbbbb-bbbb-4ccc-8ddd-eeeeeeeeeeee", name: "Night Owl", description: "Light every lantern before dawn", icons: { small: "" } },
    ],
    leaderboards: [{ id: 3, name: "High scores", is_sorting_descending: true }],
} });
depth = -16000; // the package's screens draw over the example rooms

/// Set the window and the game's GUI size, as different games would.
global.example_display = function(_win_w, _win_h, _gui_w = -1, _gui_h = -1) {
    window_set_size(_win_w, _win_h);
    display_set_gui_size(_gui_w, _gui_h);
};

/// Reset the screens between scenarios.
global.example_reset_ui = function() {
    global.example_display(1280, 720);
    var _ui = global.gm48.ui;
    _ui.panel = "none";
    _ui.toasts = [];
    _ui._approved_at = -1;
    _ui.best_flash = undefined;
    _ui.notice = undefined;
    global.gm48.last_error = "";
    global.gm48.sign_in_note = "";
};

/// The sign-in screen after its code request failed, with the note that says why to sign in again.
global.example_sign_in_failed = function() {
    global.example_reset_ui();
    var _gm48 = global.gm48;
    _gm48.ready = false;
    _gm48.phase = "signed_out";
    _gm48.code = undefined;
    _gm48.sign_in_note = "This game now has leaderboards. Sign in again to keep your scores.";
    _gm48.last_error = "gm48_game has no Game ID or Client ID. Copy the setup code again from your game's dashboard on gm48.net, under gm48.net in your game."; // the longest failure
    global.example_panel("sign_in");
};

/// A toast that has finished arriving.
global.example_toast = function(_title, _description, _strip) {
    var _ui = global.gm48.ui;
    _ui._toast({ uuid: "", title: _title, description: _description, icon_url: "", strip: _strip });
    var _toast = _ui.toasts[array_length(_ui.toasts) - 1];
    _toast.born = current_time - 1500;
    _toast.state = "shown";
};

/// A board of 20 players, 8 rows on the page asked for, with Ada at _rank.
global.example_board = function(_page, _rank) {
    var _board = global.gm48.leaderboards.board(3);
    var _names = ["mothlight", "kettle_sprite", "pixelrook", "dunewalker", "lumen_ox", "byteharbor", "quietfern", "sundial_jo", "emberwick", "tidecaller", "fennel_dev", "orbweaver", "copperkite", "nightjar", "glimmerbug", "saltmarsh", "ashgrove", "loamwright", "reedpipe", "brightmoss"];
    _board.name = "High scores";
    _board.rows = [];
    for (var _i = 0; _i < 8; ++_i) {
        var _r = (_page - 1) * 8 + _i + 1;
        var _you = _r == _rank;
        array_push(_board.rows, { rank: _r, user_id: _you ? 7 : 100 + _r, player: _you ? "Ada" : _names[_r - 1], value: string(18950 - _r * 640), is_you: _you && global.gm48.ready });
    }
    _board.page = _page;
    _board.pages = 3;
    _board.total = 20;
    _board.rank = global.gm48.ready ? _rank : undefined;
    _board.you = global.gm48.ready ? { rank: _rank, user_id: 7, player: "Ada", value: string(18950 - _rank * 640), is_you: _page == ((_rank - 1) div 8) + 1 } : undefined;
    _board.loading = false;
};

/// Open a panel as if it opened a moment ago.
global.example_panel = function(_panel) {
    var _ui = global.gm48.ui;
    _ui.panel = _panel;
    _ui._panel_born = current_time - 1000;
    _ui.board_id = 3;
};

scenarios = [
    { name: "01-menu-signed-out", room: rm_start, setup: function() { global.example_reset_ui(); }, after: function() { with (obj_example_start) selected = 3; } },
    { name: "02-sign-in-waiting", room: rm_start, setup: function() {
        global.example_reset_ui();
        global.gm48.phase = "waiting";
        global.gm48.code = { user_code: "BCDFGHJK", verification_uri: "https://gm48.net/device", verification_uri_complete: "", expires_at: current_time + 540000 };
        global.example_panel("sign_in");
    }, after: function() { with (obj_example_start) selected = 3; } },
    { name: "03-sign-in-approved", room: rm_start, setup: function() {
        global.example_reset_ui();
        global.gm48.code = undefined;
        global.example_ready_as("Ada");
        global.example_panel("sign_in");
        global.gm48.ui._approved_at = current_time - 1000;
    }, after: function() { with (obj_example_start) selected = 3; } },
    { name: "04-toast", room: rm_achievements, setup: function() {
        global.example_reset_ui();
        global.example_toast("Night Owl", "Light every lantern before dawn", false);
    }, after: function() {} },
    { name: "05-toast-sign-in", room: rm_achievements, setup: function() {
        global.example_reset_ui();
        global.gm48.ready = false;
        global.gm48.phase = "signed_out";
        global.example_toast("First Flight", "Drift across the first valley", true);
    }, after: function() {} },
    { name: "06-leaderboard", room: rm_leaderboard, setup: function() {
        global.example_reset_ui();
        global.example_ready_as("Ada");
        global.example_board(1, 4);
        global.example_panel("leaderboard");
    }, after: function() {} },
    { name: "07-leaderboard-your-place", room: rm_leaderboard, setup: function() {
        global.example_reset_ui();
        global.example_ready_as("Ada");
        global.example_board(1, 23);
        global.gm48.leaderboards.board(3).pages = 6;
        global.example_panel("leaderboard");
    }, after: function() {} },
    { name: "08-leaderboard-signed-out", room: rm_leaderboard, setup: function() {
        global.example_reset_ui();
        global.gm48.ready = false;
        global.gm48.phase = "signed_out";
        global.gm48.leaderboards._held = [{ id: 3, value: 12400, meta: undefined }];
        global.example_board(1, 99);
        global.example_panel("leaderboard");
    }, after: function() {} },
    { name: "12-gui480-leaderboard", room: rm_leaderboard, setup: function() {
        global.example_reset_ui(); global.example_ready_as("Ada"); global.example_board(1, 4); global.example_panel("leaderboard");
        global.example_display(1280, 720, 480, 270);
    }, after: function() {} },
    { name: "13-gui480-sign-in", room: rm_start, setup: function() {
        global.example_reset_ui(); global.gm48.ready = false; global.gm48.phase = "waiting";
        global.gm48.code = { user_code: "BCDFGHJK", verification_uri: "https://gm48.net/device", verification_uri_complete: "", expires_at: current_time + 540000 };
        global.example_panel("sign_in"); global.example_display(1280, 720, 480, 270);
    }, after: function() {} },
    { name: "14-gui480-toast", room: rm_achievements, setup: function() {
        global.example_reset_ui(); global.gm48.ready = false; global.gm48.phase = "signed_out";
        global.example_toast("First Flight", "Drift across the first valley", true); global.example_display(1280, 720, 480, 270);
    }, after: function() {} },
    { name: "15-1080p-gui320-leaderboard", room: rm_leaderboard, setup: function() {
        global.example_reset_ui(); global.example_ready_as("Ada"); global.example_board(1, 23); global.example_panel("leaderboard");
        global.example_display(1920, 1080, 320, 180);
    }, after: function() {} },
    { name: "16-640x360-leaderboard", room: rm_leaderboard, setup: function() {
        global.example_reset_ui(); global.example_ready_as("Ada"); global.example_board(1, 4); global.example_panel("leaderboard");
        global.example_display(640, 360);
    }, after: function() {} },
    { name: "17-4x3-sign-in", room: rm_start, setup: function() {
        global.example_reset_ui(); global.gm48.ready = false; global.gm48.phase = "waiting";
        global.gm48.code = { user_code: "BCDFGHJK", verification_uri: "https://gm48.net/device", verification_uri_complete: "", expires_at: current_time + 540000 };
        global.example_panel("sign_in"); global.example_display(800, 600);
    }, after: function() {} },
    { name: "18-maximised-toast", room: rm_achievements, setup: function() {
        global.example_reset_ui(); global.example_ready_as("Ada"); global.example_toast("Night Owl", "Light every lantern before dawn", false);
        window_set_size(1000, 700); display_set_gui_maximise();
    }, after: function() {} },
    { name: "20-sign-in-note-failed", room: rm_start, setup: function() { global.example_sign_in_failed(); }, after: function() {} },
    { name: "21-gui480-sign-in-note-failed", room: rm_start, setup: function() {
        global.example_sign_in_failed(); global.example_display(1280, 720, 480, 270);
    }, after: function() {} },
    { name: "22-4x3-sign-in-note-failed", room: rm_start, setup: function() {
        global.example_sign_in_failed(); global.example_display(800, 600);
    }, after: function() {} },
    { name: "19-notice", room: rm_achievements, setup: function() {
        global.example_reset_ui();
        global.gm48.ui.notice = { text: "gm48_game has no Game ID or Client ID. Copy the setup code again from your game's dashboard on gm48.net, under gm48.net in your game.", born: current_time - 1000 };
    }, after: function() {} },
    { name: "09-multiplayer-lobby", room: rm_multiplayer, setup: function() { global.example_reset_ui(); global.example_ready_as("Ada"); }, after: function() {} },
    { name: "10-multiplayer-code", room: rm_multiplayer, setup: function() {}, after: function() { with (obj_example_multiplayer) { typing = true; keyboard_string = "K7P"; } } },
    { name: "11-multiplayer-match", room: rm_multiplayer, setup: function() {
        var _multiplayer = global.gm48.multiplayer;
        _multiplayer.session = { id: "s-1", join_code: "K7PQ2M", host: { user_id: 7 } };
        _multiplayer.role = "host";
        _multiplayer._state = GM48_MATCH_PLAYING;
        var _relay = _multiplayer.relay;
        _relay.topology = GM48_TOPOLOGY_HOST;
        _relay.max_players = 4;
        _relay.state = "welcomed";
        _relay.slot = 0;
        _relay._last_receive = current_time + 600000;
        _relay.peers = [{ slot: 0, role: "host", user_id: 7, name: "Ada", avatar: "" }, { slot: 1, role: "peer", user_id: 9, name: "Bo", avatar: "" }];
    }, after: function() { with (obj_example_multiplayer) { players[$ "0"] = { x: 420, y: 360 }; players[$ "1"] = { x: 760, y: 300 }; } } },
];
index = -1;
frames = 0;
show_debug_message("[shots] folder " + game_save_id);
