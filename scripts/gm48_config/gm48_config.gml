/// Your game's gm48.net settings. Fill these in, then restart the game.
///
/// On gm48.net, open Dashboard, your game, then Leaderboards (or Achievements) and choose
/// "Set up sign-in". Copy the Game ID and Client ID here. Neither is a secret, so it is fine
/// for them to ship in your build.
function gm48_config() {
    return {
        base_url: "https://gm48.net", // Keep HTTPS.
        game_id: 0,                  // Game ID, a number without quotes.
        client_id: "",               // Client ID, in quotes.

        // Turn on what your game uses. Players are asked only for what is on.
        modules: {
            leaderboards: false,
            achievements: false,
            multiplayer: false,
        },

        // The package's own screens: sign-in, achievement toasts and leaderboards.
        // Set enabled to false to draw your own (copy gm48_ui_draw to start).
        ui: {
            enabled: true,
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
