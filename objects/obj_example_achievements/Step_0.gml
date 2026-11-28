/// @description G earns the achievement, X sends a failed one again, Esc goes back.
var _catalog = global.gm48.catalog;
if (achievement == "" && _catalog.loaded && array_length(_catalog.achievements) > 0) achievement = _catalog.achievements[0].name;
if (gm48_wants_input()) exit; // a gm48 screen is open: it has the keys
if (keyboard_check_pressed(vk_escape)) {
    room_goto(rm_start);
    exit;
}
if (!is_struct(example_module("achievements"))) exit;
// In your game, call gm48_award where the player earns it. It is safe every Step: it sends once.
// The pop-up shows by itself. Signed out, it offers sign-in and the achievement is kept until then.
if (keyboard_check_pressed(ord("G")) && achievement != "") gm48_award(achievement);
// For experts: send again what gm48.net couldn't take, from a Retry button.
if (keyboard_check_pressed(ord("X"))) global.gm48.achievements.retry();
