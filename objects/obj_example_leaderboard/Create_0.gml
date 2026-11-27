/// @description Game over: show the leaderboard, and play again with a new random score.
leaderboard_id = example_config().leaderboard_id;
var _ui = global.gm48.ui;
if (leaderboard_id > 0 && is_struct(_ui) && is_struct(example_module("leaderboards"))) {
    // In your game: submit the run's score, then show the board.
    global.gm48.leaderboards.submit(leaderboard_id, irandom_range(100, 9999), { from: "gm48.net for GameMaker example" });
    _ui.show_leaderboard(leaderboard_id);
    _ui.on_close = method({ board: leaderboard_id }, function(_info) {
        if (_info.panel != "leaderboard") return;
        if (_info.choice == "play_again") {
            global.gm48.leaderboards.submit(board, irandom_range(100, 9999), { from: "gm48.net for GameMaker example" });
            global.gm48.ui.show_leaderboard(board);
            return;
        }
        room_goto(rm_start);
    });
}
