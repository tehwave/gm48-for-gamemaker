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
    };
}
