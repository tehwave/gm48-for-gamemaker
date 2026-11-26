/// @description Esc goes back when the leaderboard isn't open.
var _ui = global.gm48.ui;
if (is_struct(_ui) && _ui.wants_input()) exit;
if (keyboard_check_pressed(vk_escape)) room_goto(rm_start);
