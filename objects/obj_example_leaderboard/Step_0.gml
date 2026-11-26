/// @description Space submits, R reloads, Esc goes back.
if (keyboard_check_pressed(vk_escape)) {
    room_goto(rm_start);
    exit;
}
var _boards = example_module("leaderboards");
if (!is_struct(_boards) || leaderboard_id <= 0) exit;
var _board = _boards.board(leaderboard_id);
if (keyboard_check_pressed(vk_space)) _boards.submit(leaderboard_id, irandom_range(100, 9999), { from: "gm48 for GameMaker example" });
if (keyboard_check_pressed(ord("R"))) {
    _boards.load(leaderboard_id);
    _boards.load_mine(leaderboard_id);
}
// Reload the top scores once a submission finishes.
if (was_sending && !_board.sending) _boards.load(leaderboard_id);
was_sending = _board.sending;
