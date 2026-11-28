/// @description Up and Down choose, Enter selects, H opens help.
if (gm48_wants_input()) exit; // the sign-in panel is open: it has the keys
if (keyboard_check_pressed(ord("H"))) help = !help;
if (help) {
    if (keyboard_check_pressed(vk_escape)) help = false;
    exit;
}
if (keyboard_check_pressed(vk_down)) selected = (selected + 1) mod array_length(items);
if (keyboard_check_pressed(vk_up)) selected = (selected + array_length(items) - 1) mod array_length(items);
if (!keyboard_check_pressed(vk_enter)) exit;
switch (items[selected]) {
    case "Leaderboard": room_goto(rm_leaderboard); break;
    case "Achievements": room_goto(rm_achievements); break;
    case "Multiplayer": room_goto(rm_multiplayer); break;
    case "account": gm48_account_pressed(); break; // sign in, or sign out
    case "Exit": game_end(); break;
}
