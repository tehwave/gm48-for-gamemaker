/// @description G awards, X retries a failure, Esc goes back.
var _catalog = global.gm48.catalog;
if (achievement_uuid == "" && _catalog.loaded && array_length(_catalog.achievements) > 0) achievement_uuid = _catalog.achievements[0].uuid;
if (is_struct(global.gm48.ui) && global.gm48.ui.wants_input()) exit;
if (keyboard_check_pressed(vk_escape)) {
    room_goto(rm_start);
    exit;
}
var _achievements = example_module("achievements");
if (!is_struct(_achievements)) exit;
// In your game, call award() when the player does the thing; it is safe every Step.
// A toast shows by itself; signed out, it offers sign-in and the award waits for it.
if (keyboard_check_pressed(ord("G")) && achievement_uuid != "") _achievements.award(achievement_uuid);
if (keyboard_check_pressed(ord("X"))) _achievements.retry();
