/// The example's own copy. In your game, create a script named gm48_game and paste the setup
/// code from your game's dashboard on gm48.net, under gm48.net in your game. You paste it once.
function gm48_game() {
    return {
        base_url: "https://gm48.net",
        game_id: 0,
        client_id: "",
        modules: {
            achievements: true,
            leaderboards: true,
            multiplayer: true,
        },
    };
}
