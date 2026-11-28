/// The gm48_ functions: everything your game calls, in plain functions.
/// The first call creates the gm48 client for you, so there is nothing to set up.
///
///   gm48_award("First Flight");               // an achievement, by its name on gm48.net
///   gm48_submit_score("Fastest run", 42);     // a leaderboard, by its name
///   gm48_show_leaderboard("Fastest run");     // the package's leaderboard screen
///   if (gm48_wants_input()) exit;             // in your own input code, while a screen is open
///   gm48_host({ max_players: 2 });            // an online match; gm48_join("K7PQ2M") joins it
///   gm48_send({ dx: 1, dy: 0 });              // a struct to the others; it arrives as GM48_EVENT_MESSAGE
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
/// screens are off. Signed in, or with sign-in already under way, it does nothing, so a call
/// every Step doesn't start it over. Once the player closes the screen or sign-in fails, a call
/// every Step doesn't open it or ask gm48.net again until a Step passes without the call.
/// @return {Bool} True when sign-in started.
function gm48_sign_in() {
    var _client = gm48_client();
    if (_client.phase != "signed_out") return false;
    if (_client._sign_in_held) {
        _client._sign_in_held_seen = true;
        return false;
    }
    if (is_struct(_client.ui)) {
        _client.ui.open_sign_in();
        return _client.phase != "signed_out";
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

/// The text for your menu's account item: "Sign in to GM48" or "Sign out <name>".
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

/// Stop hearing an event. Never creates the client.
/// @param {Real} _handle What gm48_on() returned.
/// @return {Bool} True when a listener was removed.
function gm48_off(_handle) {
    if (!variable_global_exists("gm48") || !is_struct(global.gm48)) return false;
    return global.gm48.off(_handle);
}

/// The multiplayer module, or undefined after saying it is off.
/// @param {String} _name The gm48_ function asking.
function _gm48_multiplayer(_name) {
    var _client = gm48_client();
    if (!is_struct(_client.multiplayer)) {
        _client._problem("module:multiplayer", "The multiplayer functions need multiplayer: set modules.multiplayer to true in gm48_game.");
        return undefined;
    }
    return _client.multiplayer;
}

/// True when the player hosts the match they are in. Otherwise says why not.
/// @param {Struct.GM48Multiplayer} _multiplayer
/// @param {String} _name
function _gm48_hosting(_multiplayer, _name) {
    var _match = _multiplayer.match();
    if (is_undefined(_match)) {
        global.gm48._problem("multiplayer:no_match:" + _name, _name + " needs a match you host: open one with gm48_host first.");
        return false;
    }
    if (!_match.host) {
        global.gm48._problem("multiplayer:host_only:" + _name, _name + " is for the host only.");
        return false;
    }
    return true;
}

/// Open an online match and take the host seat. Signed out, it opens sign-in first and carries
/// on by itself once the player signs in. What happens next arrives as events. Safe every Step:
/// the same call again sends nothing; a different one while in a match says to leave first.
/// After the call failed or its match ended, it is sent again only after a Step without it.
/// @param {Struct} [_options] { max_players (2 to 16, default 4), topology (GM48_TOPOLOGY_HOST or GM48_TOPOLOGY_MESH), public (default false: friends join by code), metadata (a struct) }
/// @return {Bool} True when the match is on its way.
function gm48_host(_options = {}) {
    var _multiplayer = _gm48_multiplayer("gm48_host");
    if (is_undefined(_multiplayer)) return false;
    if (!is_struct(_options)) _options = {};
    var _settings = {
        topology: gm48_field(_options, "topology", GM48_TOPOLOGY_HOST),
        max_players: gm48_field(_options, "max_players", 4),
        visibility: gm48_field(_options, "public", false) == true ? "public" : "private",
    };
    var _metadata = gm48_field(_options, "metadata");
    if (is_struct(_metadata)) _settings.metadata = _metadata;
    return _multiplayer._when_signed_in("host", _settings);
}

/// Join a match by the six-character code its host shares, or by a match from
/// GM48_EVENT_MATCHES. Signed out, it opens sign-in first and carries on by itself.
/// @param {String|Struct} _code_or_match
/// @return {Bool} True when joining is on its way.
function gm48_join(_code_or_match) {
    var _multiplayer = _gm48_multiplayer("gm48_join");
    if (is_undefined(_multiplayer)) return false;
    if (is_string(_code_or_match) && string_length(_code_or_match) == 6) {
        return _multiplayer._when_signed_in("join_code", string_upper(_code_or_match));
    }
    var _id = is_struct(_code_or_match) ? gm48_field(_code_or_match, "id") : undefined;
    if (!is_undefined(_id)) return _multiplayer._when_signed_in("join", string(_id));
    global.gm48._problem("multiplayer:join_takes", "gm48_join takes the six-character code or a match from gm48_find_matches.");
    return false;
}

/// Ask for the game's public matches. They arrive as GM48_EVENT_MATCHES.
/// @return {Bool} True when the question is on its way.
function gm48_find_matches() {
    var _multiplayer = _gm48_multiplayer("gm48_find_matches");
    if (is_undefined(_multiplayer)) return false;
    if (!global.gm48.ready) {
        global.gm48._problem("multiplayer:signed_out", "Sign the player in first (gm48_sign_in).");
        return false;
    }
    return _multiplayer.find();
}

/// Leave the match. When the host leaves, the match ends for everyone.
/// @return {Bool} True when there was a match (or one on its way) to leave.
function gm48_leave() {
    var _multiplayer = _gm48_multiplayer("gm48_leave");
    if (is_undefined(_multiplayer)) return false;
    if (!is_undefined(_multiplayer._after_sign_in)) {
        _multiplayer._after_sign_in = undefined; // waiting for sign-in: forget the match
        return true;
    }
    return _multiplayer.leave();
}

/// Host only: move the match from the lobby to playing and tell everyone.
/// @return {Bool} True when starting is on its way.
function gm48_start_match() {
    var _multiplayer = _gm48_multiplayer("gm48_start_match");
    if (is_undefined(_multiplayer) || !_gm48_hosting(_multiplayer, "gm48_start_match")) return false;
    return _multiplayer.start();
}

/// Host only: remove a player from the match.
/// @param {Real} _slot The player's slot.
/// @return {Bool} True when the player is being removed.
function gm48_kick(_slot) {
    var _multiplayer = _gm48_multiplayer("gm48_kick");
    if (is_undefined(_multiplayer) || !_gm48_hosting(_multiplayer, "gm48_kick")) return false;
    if (!is_numeric(_slot)) {
        global.gm48._problem("multiplayer:kick_slot", "gm48_kick takes the player's slot, a number from gm48_match().players.");
        return false;
    }
    return _multiplayer.kick(_slot);
}

/// Send a struct, array, string or number to the others. In a host match a player's goes to
/// the host and the host's to everyone; in a mesh match everyone's goes to everyone.
/// @param {Any} _data
/// @param {Real} [_to] A player's slot, to send to one player only.
/// @return {Bool} True when it was sent.
function gm48_send(_data, _to = undefined) {
    var _multiplayer = _gm48_multiplayer("gm48_send");
    if (is_undefined(_multiplayer)) return false;
    return _multiplayer.send(_data, _to);
}

/// The same as gm48_send for a buffer's first _size bytes, for experts.
/// @param {Id.Buffer} _buffer
/// @param {Real} _size
/// @param {Real} [_to] A player's slot, to send to one player only.
/// @return {Bool} True when it was sent.
function gm48_send_bytes(_buffer, _size, _to = undefined) {
    var _multiplayer = _gm48_multiplayer("gm48_send_bytes");
    if (is_undefined(_multiplayer)) return false;
    var _not_buffer = is_undefined(_buffer) || is_string(_buffer) || is_struct(_buffer) || is_array(_buffer) || is_method(_buffer);
    if (_not_buffer || !buffer_exists(_buffer) || !is_numeric(_size) || _size <= 0 || _size > buffer_get_size(_buffer)) {
        global.gm48._problem("multiplayer:send_bytes_args", "gm48_send_bytes takes a buffer that exists and how many of its bytes to send: more than 0 and no more than the buffer holds.");
        return false;
    }
    return _multiplayer.send_bytes(_buffer, _size, _to);
}

/// The match you're in.
/// @return {Struct|Undefined} { id, code, state, topology, max_players, public, host, slot, players }, or undefined.
function gm48_match() {
    var _multiplayer = _gm48_multiplayer("gm48_match");
    if (is_undefined(_multiplayer)) return undefined;
    return _multiplayer.match();
}

/// Host only: store how the match ended on gm48.net.
/// @param {Array<Struct>} _placements [{ user_id, placement, stats }]
/// @param {Struct} [_metadata]
/// @return {Bool} True when the results are on their way.
function gm48_match_results(_placements, _metadata = undefined) {
    var _multiplayer = _gm48_multiplayer("gm48_match_results");
    if (is_undefined(_multiplayer) || !_gm48_hosting(_multiplayer, "gm48_match_results")) return false;
    return _multiplayer.results(_placements, _metadata);
}
