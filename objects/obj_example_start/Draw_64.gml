/// @description The start screen.
var _gm48 = global.gm48;
global.example_help_open = help;
example_screen("Example");
var _panel_x = (display_get_gui_width() - 640) / 2;
var _inner = example_panel(_panel_x, 190, 640, _gm48.phase == "waiting" ? 330 : 170);
switch (_gm48.phase) {
    case "signed_out":
        example_message(_inner, "Sign in to try it",
            _gm48.last_error != "" ? _gm48.last_error : "Sign in with your gm48.net account to try leaderboards, achievements and multiplayer.");
        example_prompts([["Enter", "Sign in"], ["H", "Help"]]);
        break;
    case "requesting_code":
    case "loading_profile":
        example_message(_inner, "One moment", _gm48.message);
        example_prompts([["Esc", "Cancel"]]);
        break;
    case "waiting":
        example_message(_inner, "Approve the code on gm48.net", "");
        gm48_sign_in_panel(_panel_x + 32, 260, 576);
        example_prompts([["Enter", "Open gm48.net"], ["Esc", "Cancel"]]);
        break;
    case "ready":
        example_message(_inner, "Signed in as " + _gm48.user.name, "Pick something to try. Each one needs its module turned on in gm48_config.");
        example_prompts([["1", "Leaderboard"], ["2", "Achievements"], ["3", "Multiplayer"], ["O", "Sign out"], ["H", "Help"]]);
        break;
}
if (help) {
    example_help([
        "Fill in your Game ID and Client ID in gm48_config.",
        "Turn on the modules you want in gm48_config.modules.",
        "Leaderboard and Achievements also need example_config.",
        "Sign-in opens gm48.net with your code filled in.",
    ]);
}
