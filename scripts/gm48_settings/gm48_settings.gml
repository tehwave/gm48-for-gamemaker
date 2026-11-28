/// Everything the package needs to know about your game, in one struct:
/// { base_url, game_id, client_id, modules: { achievements, leaderboards, multiplayer }, ui, has_game_script }.
///
/// Your game's values come from your gm48_game script (the setup code pasted from your game's dashboard on gm48.net, under gm48.net in your game). The screens' options come from gm48_config. Without a gm48_game script the
/// IDs are empty and every module is off.
function gm48_settings() {
    var _script = asset_get_index("gm48_game");
    var _game = script_exists(_script) ? script_execute(_script) : undefined;
    return gm48_settings_merge(_game, gm48_config());
}

/// The merge behind gm48_settings, with both sides passed in.
/// @param {Struct|Undefined} _game What gm48_game returned, or undefined when there is no such script.
/// @param {Struct} _config What gm48_config returned.
/// @returns {Struct}
function gm48_settings_merge(_game, _config) {
    var _modules = gm48_field(_game, "modules", undefined);
    return {
        base_url: gm48_field(_game, "base_url", "https://gm48.net"),
        game_id: gm48_field(_game, "game_id", 0),
        client_id: gm48_field(_game, "client_id", ""),
        modules: {
            achievements: gm48_field(_modules, "achievements", false) == true,
            leaderboards: gm48_field(_modules, "leaderboards", false) == true,
            multiplayer: gm48_field(_modules, "multiplayer", false) == true,
        },
        ui: gm48_field(_config, "ui", {}),
        has_game_script: is_struct(_game),
    };
}
