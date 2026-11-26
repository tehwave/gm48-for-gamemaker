/// @description Visits every example screen in a faked state and saves a screenshot of each.
/// Run with tools/shots.sh. Networking is stubbed: nothing reaches gm48.net or the relay.
exception_unhandled_handler(function(_exception) {
    show_debug_message("GM48SHOTS FAIL unhandled: " + string(_exception.longMessage));
    game_end();
    return 0;
});
var _config = gm48_config();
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

scenarios = [
    { name: "01-start-signed-out", room: rm_start, setup: function() {}, after: function() {} },
    { name: "02-start-waiting", room: rm_start, setup: function() {
        global.gm48.phase = "waiting";
        global.gm48.code = { user_code: "BCDFGHJK", verification_uri: "https://gm48.net/oauth/device", verification_uri_complete: "", expires_at: current_time + 540000 };
    }, after: function() {} },
    { name: "03-start-ready", room: rm_start, setup: function() { global.gm48.code = undefined; global.example_ready_as("Ada"); }, after: function() {} },
    { name: "04-start-help", room: rm_start, setup: function() {}, after: function() { with (obj_example_start) help = true; } },
    { name: "05-leaderboard", room: rm_leaderboard, setup: function() {
        var _board = global.gm48.leaderboards.board(3);
        _board.name = "High scores";
        _board.scores = [{ user_id: 8, value: "9120" }, { user_id: 7, value: "7480" }, { user_id: 9, value: "6900" }, { user_id: 4, value: "4410" }];
    }, after: function() { with (obj_example_leaderboard) leaderboard_id = 3; } },
    { name: "06-achievements", room: rm_achievements, setup: function() {
        global.gm48.achievements.items = [
            { uuid: "aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee", name: "First Steps", description: "Move.", earned: true },
            { uuid: "bbbbbbbb-bbbb-4ccc-8ddd-eeeeeeeeeeee", name: "Open the Chest", description: "Find it.", earned: false },
        ];
    }, after: function() { with (obj_example_achievements) achievement_uuid = "bbbbbbbb-bbbb-4ccc-8ddd-eeeeeeeeeeee"; } },
    { name: "07-multiplayer-lobby", room: rm_multiplayer, setup: function() {}, after: function() {} },
    { name: "08-multiplayer-code", room: rm_multiplayer, setup: function() {}, after: function() { with (obj_example_multiplayer) { typing = true; keyboard_string = "K7P"; } } },
    { name: "09-multiplayer-match", room: rm_multiplayer, setup: function() {
        var _multiplayer = global.gm48.multiplayer;
        _multiplayer.session = { id: "s-1", join_code: "K7PQ2M", host: { user_id: 7 } };
        _multiplayer.role = "host";
        var _relay = _multiplayer.relay;
        _relay.state = "welcomed";
        _relay.slot = 0;
        _relay._last_receive = current_time + 600000;
        _relay.peers = [{ slot: 0, role: "host", user_id: 7, name: "Ada", avatar: "" }, { slot: 1, role: "peer", user_id: 9, name: "Bo", avatar: "" }];
    }, after: function() { with (obj_example_multiplayer) { players[$ "0"] = { x: 420, y: 360 }; players[$ "1"] = { x: 760, y: 300 }; } } },
];
index = -1;
frames = 0;
show_debug_message("[shots] folder " + game_save_id);
