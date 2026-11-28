/// @description Opens the first leaderboard once the game's boards have loaded. Esc goes back when it isn't open.
var _catalog = global.gm48.catalog;
if (board == "" && _catalog.loaded && array_length(_catalog.leaderboards) > 0) board = _catalog.leaderboards[0].name;
if (!opened && board != "" && is_struct(example_module("leaderboards")) && is_struct(global.gm48.ui)) {
    opened = true;
    // In your game, at game over: send the run's score, then show the board.
    gm48_submit_score(board, irandom_range(100, 9999), { from: "gm48.net for GameMaker example" });
    gm48_show_leaderboard(board);
    // Hear which prompt closed the board: Play again or Menu.
    listener = gm48_on(GM48_EVENT_CLOSED, method({ board: board }, function(_event) {
        if (_event.panel != "leaderboard") return;
        if (_event.choice == "play_again") {
            gm48_submit_score(board, irandom_range(100, 9999), { from: "gm48.net for GameMaker example" });
            gm48_show_leaderboard(board);
            return;
        }
        room_goto(rm_start);
    }));
}
if (gm48_wants_input()) exit; // the board is open: it has the keys
if (keyboard_check_pressed(vk_escape)) room_goto(rm_start);
