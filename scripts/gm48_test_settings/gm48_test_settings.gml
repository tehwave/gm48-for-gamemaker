/// Checks for gm48_settings: the team's gm48_game merged with the screens' gm48_config.
function gm48_test_settings() {
    var _merged = gm48_settings_merge({ base_url: "https://gm48.test", game_id: 7, client_id: "c", modules: { achievements: true, leaderboards: false, multiplayer: false } }, gm48_config());
    gm48_check(_merged.game_id == 7 && _merged.client_id == "c" && _merged.modules.achievements && !_merged.modules.leaderboards, "the game's values come from gm48_game");
    gm48_check(_merged.ui.leaderboard_heading == "Leaderboards" && _merged.has_game_script, "the screens' options come from gm48_config");
    var _none = gm48_settings_merge(undefined, gm48_config());
    gm48_check(!_none.has_game_script && _none.game_id == 0 && _none.client_id == "" && _none.base_url == "https://gm48.net", "no gm48_game gives empty IDs");
    gm48_check(!_none.modules.achievements && !_none.modules.leaderboards && !_none.modules.multiplayer, "no gm48_game turns every module off");
    var _partial = gm48_settings_merge({ game_id: 7, client_id: "c" }, gm48_config());
    gm48_check(_partial.base_url == "https://gm48.net" && !_partial.modules.multiplayer, "missing fields fall back to defaults");
    gm48_check(!variable_struct_exists(gm48_config(), "game_id"), "gm48_config holds no game values");
}
