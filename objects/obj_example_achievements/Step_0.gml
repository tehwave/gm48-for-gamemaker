/// @description G awards, X retries a failure, Esc goes back.
if (keyboard_check_pressed(vk_escape)) {
    room_goto(rm_start);
    exit;
}
var _achievements = example_module("achievements");
if (!is_struct(_achievements)) exit;
// In your game, call award() when the player does the thing; it is safe every Step.
if (keyboard_check_pressed(ord("G")) && achievement_uuid != "") _achievements.award(achievement_uuid);
if (keyboard_check_pressed(ord("X"))) _achievements.retry();
