/// The package's own screens: sign-in, achievement toasts and leaderboards.
///
/// This holds only the screens' options. Your game's own values (address, Game ID, Client ID
/// and modules) live in your gm48_game script, the setup code pasted from your game's dashboard on gm48.net, under gm48.net in your game.
function gm48_config() {
    return {
        // Set draw to false to draw your own screens (copy gm48_ui_draw to start); enabled false turns them off.
        ui: {
            enabled: true,
            draw: true,                    // false keeps the screens working and skips only the drawing; draw them yourself from global.gm48.ui
            sign_in_key: gm48_ui_default_sign_in_key(), // F1, or F2 in browsers (where F1 opens help); opens sign-in from a toast's "Sign in" strip
            toast_corner: "top_right",     // or "top_left", "bottom_right", "bottom_left"
            gui_maximised: undefined,      // true if your game calls display_set_gui_maximise(), false if not; undefined guesses
            scale: 1,                      // 1.25 makes the screens a quarter bigger, for players who want larger text
            reduced_motion: false,         // fades only; tie it to your own accessibility setting
            leaderboard_heading: "Leaderboards",                  // the leaderboard screen's heading
            prompts: { play_again: "Play again", menu: "Menu" }, // the leaderboard's two prompts
            sound: { toast: -1, confirm: -1, back: -1 },          // your sound assets, or -1 for none
        },
    };
}
