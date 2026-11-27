/// @description Opens the first leaderboard once the catalog has loaded. Esc goes back when it isn't open.
var _catalog = global.gm48.catalog;
if (leaderboard_id <= 0 && _catalog.loaded && array_length(_catalog.leaderboards) > 0) leaderboard_id = _catalog.leaderboards[0].id;
var _ui = global.gm48.ui;
if (!opened && leaderboard_id > 0 && is_struct(_ui) && is_struct(example_module("leaderboards"))) {
    opened = true;
    // In your game: submit the run's score, then show the board.
    global.gm48.leaderboards.submit(leaderboard_id, irandom_range(100, 9999), { from: "gm48.net for GameMaker example" });
    _ui.show_leaderboard(leaderboard_id);
    listener = global.gm48.on(GM48_EVENT_CLOSED, method({ board: leaderboard_id }, function(_info) {
        if (_info.panel != "leaderboard") return;
        if (_info.choice == "play_again") {
            global.gm48.leaderboards.submit(board, irandom_range(100, 9999), { from: "gm48.net for GameMaker example" });
            global.gm48.ui.show_leaderboard(board);
            return;
        }
        room_goto(rm_start);
    }));
}
if (is_struct(_ui) && _ui.wants_input()) exit;
if (keyboard_check_pressed(vk_escape)) room_goto(rm_start);
