/// @description Submit a score and see the leaderboard.
leaderboard_id = example_config().leaderboard_id;
was_sending = false;
var _boards = example_module("leaderboards");
if (is_struct(_boards) && leaderboard_id > 0) {
    _boards.load(leaderboard_id);
    _boards.load_mine(leaderboard_id);
}
