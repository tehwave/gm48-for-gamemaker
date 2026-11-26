/// @description One action per state, so the next key is always obvious.
var _gm48 = global.gm48;
if (keyboard_check_pressed(ord("H"))) help = !help;
if (help) {
    if (keyboard_check_pressed(vk_escape)) help = false;
    exit;
}
switch (_gm48.phase) {
    case "signed_out":
        if (keyboard_check_pressed(vk_enter)) _gm48.sign_in();
        break;
    case "requesting_code":
    case "loading_profile":
        if (keyboard_check_pressed(vk_escape)) _gm48.cancel_sign_in();
        break;
    case "waiting":
        if (keyboard_check_pressed(vk_enter)) _gm48.open_sign_in_page();
        if (keyboard_check_pressed(vk_escape)) _gm48.cancel_sign_in();
        break;
    case "ready":
        if (keyboard_check_pressed(ord("1"))) room_goto(rm_leaderboard);
        if (keyboard_check_pressed(ord("2"))) room_goto(rm_achievements);
        if (keyboard_check_pressed(ord("3"))) room_goto(rm_multiplayer);
        if (keyboard_check_pressed(ord("O"))) _gm48.sign_out();
        break;
}
