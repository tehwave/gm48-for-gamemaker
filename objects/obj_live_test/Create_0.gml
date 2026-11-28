/// @description Live check against a local gm48.net and relay: two real clients sign in,
/// submit scores, award an achievement, play a match (a leave, a rejoin and a kick) and
/// restore a saved sign-in.
/// Run with tools/live-test.sh, which approves each sign-in code in the local database.
exception_unhandled_handler(function(_exception) {
    show_debug_message("GM48LIVE FAIL unhandled: " + string(_exception.longMessage));
    game_end();
    return 0;
});

live = gm48_live_config();
if (live.base_url == "") {
    show_debug_message("GM48LIVE FAIL no config: run tools/live-test.sh");
    game_end();
    exit;
}

/// A client for this check, with every module on.
make_client = function() {
    var _config = gm48_settings();
    _config.base_url = live.base_url;
    _config.game_id = live.game_id;
    _config.client_id = live.client_id;
    _config.modules = { leaderboards: true, achievements: true, multiplayer: true };
    return new GM48(_config);
};

host = make_client();         // desktop rules: its tokens are saved, to check restoring them
peer = make_client();
peer._is_browser = function() { return true; }; // browser rules: memory only, no shared ini
restored = undefined;

step = "catalog";
step_started = current_time;
printed_codes = false;
host_joined = false;
peer_joined = false;
host_heard_peer = false;
host_saw_leave = false;
host_saw_rejoin = false;
host_saw_kick = false;
peer_heard_kick = false;
match_code = "";

// The match is heard through events, as a game hears it.
host.on(GM48_EVENT_MATCH_JOINED, function(_event) { host_joined = true; });
peer.on(GM48_EVENT_MATCH_JOINED, function(_event) { peer_joined = true; });
host.on(GM48_EVENT_MESSAGE, function(_event) {
    if (_event.from == 1 && is_struct(_event.data) && gm48_field(_event.data, "ping") == 42) host_heard_peer = true;
});
host.on(GM48_EVENT_PLAYER_LEFT, function(_event) {
    if (_event.player.slot == 1 && _event.reason == GM48_REASON_LEFT) host_saw_leave = true;
    if (_event.reason == GM48_REASON_KICKED) host_saw_kick = true;
});
host.on(GM48_EVENT_PLAYER_JOINED, function(_event) { host_saw_rejoin = host_saw_leave; });
peer.on(GM48_EVENT_MATCH_ENDED, function(_event) {
    if (_event.reason == GM48_REASON_KICKED) peer_heard_kick = true;
});
results = [];
last_http_error = "";

/// Move on, noting what passed.
advance = function(_next, _note) {
    array_push(results, _note);
    show_debug_message("[GM48LIVE] ok " + _note);
    step = _next;
    step_started = current_time;
};

/// Stop with the step, a reason, and what each client said last.
fail = function(_reason) {
    show_debug_message("GM48LIVE FAIL at " + step + ": " + _reason
        + " | host: " + host.message + " " + host.last_error
        + " | peer: " + peer.message + " " + peer.last_error);
    step = "failed: " + _reason;
    if (!host._is_browser()) game_end();
};
