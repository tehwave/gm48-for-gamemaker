/// The gm48_ functions: everything your game calls, in plain functions.
/// The first call creates the gm48 client for you, so there is nothing to set up.
///
///   gm48_award("First Flight");               // an achievement, by its name on gm48.net
///   gm48_submit_score("Fastest run", 42);     // a leaderboard, by its name
///   gm48_show_leaderboard("Fastest run");     // the package's leaderboard screen
///   if (gm48_wants_input()) exit;             // in your own input code, while a screen is open
///
/// A mistake never crashes the game: it is said once in the output log, in plain words, and the
/// function returns false.

/// The gm48 client. Creates it on the first call, so you rarely need this yourself.
/// @return {Struct.GM48}
function gm48_client() {
    if (!variable_global_exists("gm48") || !is_struct(global.gm48)) {
        instance_create_depth(0, 0, -16000, obj_gm48);
    }
    return global.gm48;
}

/// Give the player an achievement. Pass its name as on gm48.net, or its UUID.
/// While the player is signed out it waits and is sent after they sign in.
/// @param {String} _achievement The achievement's name, or its UUID.
/// @return {Bool} True when it is earned, on its way or waiting. False when it can't be given.
function gm48_award(_achievement) {
    var _client = gm48_client();
    if (!is_struct(_client.achievements)) {
        _client._problem("module:achievements", "gm48_award needs achievements: set modules.achievements to true in gm48_game.");
        return false;
    }
    return _client.achievements.award(_achievement);
}

/// Send a score to a leaderboard. Pass the board's name as on gm48.net, or its ID.
/// While the player is signed out it waits and is sent after they sign in.
/// @param {String|Real} _board The leaderboard's name, or its ID.
/// @param {Real|String} _value A number, or text such as a time ("01:23").
/// @param {Struct} [_meta] Optional details saved with the score.
/// @return {Bool} True when it is sent, on its way or waiting. False when it can't be sent.
function gm48_submit_score(_board, _value, _meta = undefined) {
    var _client = gm48_client();
    if (!is_struct(_client.leaderboards)) {
        _client._problem("module:leaderboards", "gm48_submit_score needs leaderboards: set modules.leaderboards to true in gm48_game.");
        return false;
    }
    return _client.leaderboards.submit(_board, _value, _meta);
}

/// Open the package's leaderboard screen.
/// @param {String|Real} _board The leaderboard's name, or its ID.
/// @return {Bool} True when the screen opens (or will, once the game's boards have loaded).
function gm48_show_leaderboard(_board) {
    var _client = gm48_client();
    if (!is_struct(_client.leaderboards)) {
        _client._problem("module:leaderboards", "gm48_show_leaderboard needs leaderboards: set modules.leaderboards to true in gm48_game.");
        return false;
    }
    if (!is_struct(_client.ui)) {
        _client._problem("ui", "gm48_show_leaderboard draws the package's screens, which are off (ui.enabled in gm48_config).");
        return false;
    }
    return _client.ui.show_leaderboard(_board);
}

/// True while one of the package's screens is open. Skip your own input then, so a key isn't
/// used twice. Never creates the client.
/// @return {Bool}
function gm48_wants_input() {
    if (!variable_global_exists("gm48") || !is_struct(global.gm48)) return false;
    if (!is_struct(global.gm48.ui)) return false;
    return global.gm48.ui.wants_input();
}

/// Start signing the player in: opens the sign-in screen, or asks gm48.net for a code when the
/// screens are off.
/// @return {Bool} True when sign-in started.
function gm48_sign_in() {
    var _client = gm48_client();
    if (is_struct(_client.ui)) {
        _client.ui.open_sign_in();
        return true;
    }
    return _client.sign_in();
}

/// Sign the player out.
function gm48_sign_out() {
    gm48_client().sign_out();
}

/// @return {Bool} True while the player is signed in.
function gm48_signed_in() {
    return gm48_client().ready;
}

/// The signed-in player.
/// @return {Struct|Undefined} { id, name, avatar }, or undefined while signed out.
function gm48_player() {
    var _client = gm48_client();
    if (!_client.ready) return undefined;
    return { id: _client.user.id, name: _client.user.name, avatar: _client.user.avatar };
}

/// The text for your menu's account item: "Sign in to gm48" or "Sign out <name>".
/// @return {String}
function gm48_account_label() {
    return gm48_client().account_label();
}

/// Call when your menu's account item is chosen: signs in, or signs the player out.
function gm48_account_pressed() {
    if (gm48_signed_in()) gm48_sign_out();
    else gm48_sign_in();
}

/// Hear an event: gm48_on(GM48_EVENT_EARNED, function(_event) { ... }).
/// @param {String} _type One of the GM48_EVENT_ macros.
/// @param {Function} _fn Called with the event struct.
/// @return {Real} A handle for gm48_off().
function gm48_on(_type, _fn) {
    return gm48_client().on(_type, _fn);
}

/// Stop hearing an event.
/// @param {Real} _handle What gm48_on() returned.
/// @return {Bool} True when a listener was removed.
function gm48_off(_handle) {
    return gm48_client().off(_handle);
}
