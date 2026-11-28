/// gm48.net for GameMaker: the client that obj_gm48 creates as global.gm48.
///
/// START HERE: paste your setup code into a script named gm48_game, then call the gm48_
/// functions (gm48_award, gm48_submit_score, gm48_show_leaderboard; see gm48_api). The first
/// call creates obj_gm48 and this client for you. global.gm48 is for experts.
/// Every call returns at once; replies arrive in obj_gm48's Async events, so your game keeps
/// running while gm48.net answers.
///
/// Sign-in uses a short code the player approves on gm48.net (the OAuth device grant).
/// It works the same in desktop and browser builds, and your build carries no secrets.
/// Members that start with an underscore are internal; you do not need them.

#macro GM48_VERSION "0.1.0"

// Event types for global.gm48.on(type, fn). Compare event.type with these, never with text.
#macro GM48_EVENT_EARNED "earned"               // { uuid, name, held }
#macro GM48_EVENT_SCORED "scored"               // { id, name, value, held }
#macro GM48_EVENT_FAILED "failed"               // { feature, id, reason }
#macro GM48_EVENT_SIGNED_IN "signed_in"         // { user }
#macro GM48_EVENT_SIGNED_OUT "signed_out"       // {}
#macro GM48_EVENT_CATALOG "catalog"             // { loaded, failed }
#macro GM48_EVENT_OPENED "opened"               // { panel }
#macro GM48_EVENT_CLOSED "closed"               // { panel, choice }
#macro GM48_EVENT_MATCH_JOINED "match_joined"   // { match }
#macro GM48_EVENT_PLAYER_JOINED "player_joined" // { player }
#macro GM48_EVENT_PLAYER_LEFT "player_left"     // { player, reason }
#macro GM48_EVENT_MATCH_STARTED "match_started" // { match }
#macro GM48_EVENT_MATCH_ENDED "match_ended"     // { reason, message }
#macro GM48_EVENT_MESSAGE "message"             // { from, player, data }
#macro GM48_EVENT_BYTES "bytes"                 // { from, player, buffer, size }
#macro GM48_EVENT_MATCHES "matches"             // { matches }

/// @param {Struct} _config The struct from gm48_settings().
function GM48(_config) constructor {
    config = _config;

    // What your game reads.
    phase = "signed_out";   // signed_out, requesting_code, waiting, loading_profile, ready
    ready = false;          // true once the player is signed in and their profile is loaded
    message = "Sign in with your gm48.net account.";
    last_error = "";
    sign_in_note = "";      // why the player must sign in again (a module turned on); shown on the sign-in screen until they do
    session_generation = 0; // changes on sign-in and sign-out; reset player progress when it does
    user = { id: 0, name: "", avatar: "" };
    code = undefined;       // { user_code, verification_uri, verification_uri_complete, expires_at } while waiting

    // What the game's page on gm48.net shows, loaded at start without a sign-in:
    // achievements: [{ uuid, name, description, icon_url }], leaderboards: [{ id, name, descending }].
    catalog = { loaded: false, failed: false, name: "", achievements: [], leaderboards: [] };

    // Setup problems said so far: [{ key, text, at }]. Each is logged once.
    problems = [];

    // Listeners added with on(): [{ handle, type, fn }].
    _listeners = [];
    _next_handle = 1;

    // Modules, each undefined unless turned on in gm48_game().modules.
    leaderboards = undefined;
    achievements = undefined;
    multiplayer = undefined;

    // Internal state. Tokens never leave this struct, never reach logs, and are only
    // written to disk in desktop builds (see _storage_allowed).
    _access = "";
    _refresh_token = "";
    _expires_at = 0;
    _queue = [];
    _active = undefined;
    _after_refresh = undefined;
    _device_code = "";
    _interval = 5;
    _next_poll = 0;
    _polling = false;
    _sign_in_held = false;      // the player closed sign-in, or it failed: gm48_sign_in every Step doesn't start it over...
    _sign_in_held_seen = false; // ...until a Step passes without that call

    // Seams that tests replace.
    _send_http = function(_url, _method, _headers, _body) {
        return http_request(_url, _method, _headers, _body);
    };
    _now = function() {
        return current_time;
    };
    _log = function(_line) {
        show_debug_message(_line);
    };
    _open_url = function(_url) {
        url_open(_url);
    };
    _is_browser = function() {
        return gm48_is_browser_platform(os_browser, os_type);
    };
    /// Write the saved sign-in's fields (strings and numbers) to the auth file.
    _write_auth = function(_values) {
        ini_open(_auth_file());
        var _keys = variable_struct_get_names(_values);
        for (var _i = 0; _i < array_length(_keys); ++_i) {
            var _value = _values[$ _keys[_i]];
            if (is_string(_value)) ini_write_string("auth", _keys[_i], _value);
            else ini_write_real("auth", _keys[_i], _value);
        }
        ini_close();
    };

    // Modules are created after the core's own state, so they can read it.
    if (config.modules.leaderboards) leaderboards = new GM48Leaderboards(self);
    if (config.modules.achievements) achievements = new GM48Achievements(self);
    if (config.modules.multiplayer) multiplayer = new GM48Multiplayer(self);
    ui = (variable_struct_exists(config, "ui") && config.ui.enabled) ? new GM48UI(self) : undefined;

    #region Public

    /// Restore a saved sign-in (desktop builds). obj_gm48 calls this once.
    static start = function() {
        if (!config.has_game_script) {
            _problem("game_script", "Create a script named gm48_game and paste into it the setup code from your game's dashboard on gm48.net, under gm48.net in your game.");
        } else {
            if (config.game_id <= 0 || config.client_id == "") _problem("ids", "gm48_game has no Game ID or Client ID. Copy the setup code again from your game's dashboard on gm48.net, under gm48.net in your game.");
            if (!_has_https(config.base_url)) _problem("base_url", "base_url in gm48_game must start with https://.");
        }
        if (config.game_id > 0) load_catalog();
        var _saved = _load_tokens();
        if (is_undefined(_saved)) return;
        // A sign-in saved before a module was turned on lacks that module's permission.
        var _wanted = [["leaderboards", "Sign in again to keep your scores."], ["achievements", "Sign in again to keep your achievements."], ["multiplayer", "Sign in again to play online."]];
        var _saved_scopes = " " + _saved.scopes + " ";
        for (var _i = 0; _i < array_length(_wanted); ++_i) {
            if (config.modules[$ _wanted[_i][0]] && string_pos(" " + _wanted[_i][0] + " ", _saved_scopes) == 0) {
                _delete_tokens();
                sign_in_note = "This game now has " + _wanted[_i][0] + ". " + _wanted[_i][1];
                message = sign_in_note;
                return;
            }
        }
        _restore(_saved);
    };

    /// Say a setup problem once, in plain words: in the log, as a failed event and, in runs
    /// from the IDE, on screen. A key already said does nothing, so a call every Step logs a
    /// single line.
    /// @param {String} _key
    /// @param {String} _text
    /// @return {Bool} True the first time the key is seen.
    static _problem = function(_key, _text) {
        for (var _i = 0; _i < array_length(problems); ++_i) {
            if (problems[_i].key == _key) return false;
        }
        array_push(problems, { key: _key, text: _text, at: _now() });
        _log("[gm48] " + _text);
        _emit({ type: GM48_EVENT_FAILED, feature: "setup", id: _key, reason: _text });
        if (is_struct(ui)) ui._notice(_text);
        return true;
    };

    static _has_https = function(_url) {
        return string_pos("https://", _url) == 1;
    };

    /// Load the game's achievements and leaderboards from gm48.net. start() calls this, and
    /// signing in or retry() call it again when it failed. Needs no sign-in; once signed in
    /// it carries the player's token, which also opens a private game's own catalog.
    /// @return {Bool}
    static load_catalog = function() {
        var _owner = self; // a struct literal's self is the literal, not this client
        catalog.failed = false;
        var _job = {
            kind: "catalog", method: "GET", path: "games/" + string(config.game_id), body: "", content_type: "",
            done: method({ owner: _owner }, function(_status, _data, _text) { owner._received_catalog(_status, _data); }),
        };
        return ready ? _request(_job) : _request_public(_job);
    };

    /// An achievement from the catalog by name or UUID, or undefined.
    /// @param {String} _key
    /// @return {Struct|Undefined} { uuid, name, description, icon_url }
    static find_achievement = function(_key) {
        var _name = gm48_name_key(_key);
        var _uuid = string_lower(string(_key));
        for (var _i = 0; _i < array_length(catalog.achievements); ++_i) {
            if (string_lower(catalog.achievements[_i].uuid) == _uuid) return catalog.achievements[_i];
        }
        for (var _i = 0; _i < array_length(catalog.achievements); ++_i) {
            if (gm48_name_key(catalog.achievements[_i].name) == _name) return catalog.achievements[_i];
        }
        return undefined;
    };

    /// A leaderboard from the catalog by name or ID (a number, or digits in a string), or undefined.
    /// @param {String|Real} _key
    /// @return {Struct|Undefined} { id, name, descending }
    static find_leaderboard = function(_key) {
        if (is_string(_key)) {
            var _name = gm48_name_key(_key);
            for (var _i = 0; _i < array_length(catalog.leaderboards); ++_i) {
                if (gm48_name_key(catalog.leaderboards[_i].name) == _name) return catalog.leaderboards[_i];
            }
            if (!gm48_digits(_name)) return undefined;
            _key = real(_name);
        }
        if (!is_numeric(_key)) return undefined;
        for (var _i = 0; _i < array_length(catalog.leaderboards); ++_i) {
            if (catalog.leaderboards[_i].id == _key) return catalog.leaderboards[_i];
        }
        return undefined;
    };

    /// The names of this game's achievements on gm48.net, in catalog order.
    /// @return {Array<String>}
    static achievement_names = function() {
        var _names = [];
        for (var _i = 0; _i < array_length(catalog.achievements); ++_i) array_push(_names, catalog.achievements[_i].name);
        return _names;
    };

    /// The names of this game's leaderboards on gm48.net, in catalog order.
    /// @return {Array<String>}
    static leaderboard_names = function() {
        var _names = [];
        for (var _i = 0; _i < array_length(catalog.leaderboards); ++_i) array_push(_names, catalog.leaderboards[_i].name);
        return _names;
    };

    /// Say a name that isn't in the catalog, with the game's real names.
    /// @param {String} _call "gm48_award", "gm48_submit_score" or "gm48_show_leaderboard"
    /// @param {String} _kind "achievement" or "leaderboard"
    /// @param {Any} _key
    static _unknown_name = function(_call, _kind, _key) {
        var _names = _kind == "achievement" ? achievement_names() : leaderboard_names();
        var _list = array_length(_names) == 0 ? "This game has no " + _kind + "s on gm48.net yet." : "This game's " + _kind + "s are: " + string_join_ext(", ", _names) + ".";
        return _problem((_kind == "achievement" ? "award:" : "board:") + gm48_name_key(_key), _call + ": there's no " + _kind + " called \"" + string(_key) + "\". " + _list);
    };

    /// Forget awards and scores made while signed out, before they are sent. Call it when
    /// your game resets the player's progress.
    static clear_held = function() {
        if (is_struct(achievements)) achievements._held = [];
        if (is_struct(leaderboards)) leaderboards._held = [];
    };

    /// The text for a menu item: "Sign in to gm48" or "Sign out <name>".
    /// @return {String}
    static account_label = function() {
        return ready ? "Sign out " + user.name : "Sign in to gm48";
    };

    /// Ask gm48.net for a sign-in code. Returns false when sign-in cannot start.
    static sign_in = function() {
        if (phase != "signed_out") return false;
        if (config.game_id <= 0 || config.client_id == "") {
            _fail_sign_in("gm48_game has no Game ID or Client ID. Copy the setup code again from your game's dashboard on gm48.net, under gm48.net in your game.");
            return false;
        }
        if (!_has_https(config.base_url)) {
            _fail_sign_in("base_url in gm48_game must start with https://.");
            return false;
        }
        last_error = "";
        _request_code();
        return true;
    };

    /// Open the gm48.net page where the player approves the code, with the code filled in.
    static open_sign_in_page = function() {
        if (is_undefined(code)) return false;
        _open_url(code.verification_uri_complete != "" ? code.verification_uri_complete : code.verification_uri);
        return true;
    };

    /// Stop waiting for the player to approve the code.
    static cancel_sign_in = function() {
        if (phase != "requesting_code" && phase != "waiting") return;
        session_generation += 1;
        _queue = array_filter(_queue, function(_job) { return _job.public; });
        if (!is_undefined(_active) && !_active.public) _active = undefined;
        _reset_code();
        phase = "signed_out";
        message = "Sign-in cancelled.";
        _pump(); // a public request (the catalog) may be waiting
    };

    /// Sign the player out and forget their tokens.
    static sign_out = function() {
        var _was_ready = ready;
        _clear_session();
        _delete_tokens();
        message = "Signed out.";
        last_error = "";
        if (_was_ready) _each_module("_on_signed_out");
        if (_was_ready) _emit({ type: GM48_EVENT_SIGNED_OUT });
    };

    /// Try again after a failure: resumes a saved session or starts sign-in.
    static retry = function() {
        if (catalog.failed) load_catalog();
        if (phase == "signed_out") {
            if (_access != "") {
                _check_session();
            } else {
                sign_in();
            }
        }
        _each_module("retry");
    };

    /// Drop queued requests. obj_gm48's Clean Up event calls this.
    static dispose = function() {
        _queue = [];
        _active = undefined;
        _after_refresh = undefined;
    };

    /// Advance polling, timeouts and modules. obj_gm48's Step event calls this.
    static step = function() {
        if (!_sign_in_held_seen) _sign_in_held = false;
        _sign_in_held_seen = false;
        if (!is_undefined(_active) && _now() - _active.sent_at > 30000) {
            _received(_active, 0, "");
        }
        if (phase == "waiting" && !is_undefined(code)) {
            if (_now() >= code.expires_at) {
                _request_code();
            } else if (!_polling && _now() >= _next_poll) {
                _polling = true;
                _enqueue({
                    kind: "device_token", oauth: true, method: "POST", path: "oauth/token", content_type: "form",
                    body: "grant_type=" + gm48_url_encode("urn:ietf:params:oauth:grant-type:device_code")
                        + "&client_id=" + gm48_url_encode(config.client_id)
                        + "&device_code=" + gm48_url_encode(_device_code),
                });
            }
        }
        _each_module("_step");
        if (is_struct(ui)) ui.step();
    };

    /// obj_gm48's Async HTTP event passes async_load here.
    static http_event = function(_map) {
        if (is_undefined(_active) || _map[? "id"] != _active.request_id) return;
        var _status = _map[? "status"];
        if (_status == 1) return; // still downloading
        // GameMaker reports 4xx and 5xx replies with a negative status but a real
        // http_status. Only a missing http_status means the connection failed.
        var _http_status = _map[? "http_status"];
        if (_status < 0 && (!is_real(_http_status) || _http_status <= 0)) {
            _received(_active, 0, "");
        } else {
            var _result = _map[? "result"];
            _received(_active, _http_status, is_string(_result) ? _result : "");
        }
    };

    /// obj_gm48's Async Networking event passes async_load here (multiplayer's relay socket).
    static network_event = function(_map) {
        if (!is_undefined(multiplayer)) multiplayer._network_event(_map);
    };

    #endregion

    #region For modules

    /// Queue an API request for the signed-in player. The job is a struct with kind, method,
    /// path (after /api/v4/), body, content_type ("form", "json" or "") and done(status, data, text).
    static _request = function(_job) {
        if (!ready) return false;
        _enqueue(_job);
        return true;
    };

    /// Queue a request anyone may make, signed in or not. It is sent without the
    /// player's token, survives sign-in and sign-out, and its reply is never dropped.
    static _request_public = function(_job) {
        _job.public = true;
        _enqueue(_job);
        return true;
    };

    /// The scopes sign-in asks for: me, plus one per enabled module.
    static _scopes = function() {
        var _scopes = "me";
        if (config.modules.leaderboards) _scopes += " leaderboards";
        if (config.modules.achievements) _scopes += " achievements";
        if (config.modules.multiplayer) _scopes += " multiplayer";
        return _scopes;
    };

    /// Handle the reply to a job. http_event calls this; tests call it directly.
    static _received = function(_job, _status, _text) {
        if (is_undefined(_job)) return;
        if (_job == _active) _active = undefined;
        if (_job.generation != session_generation && !_job.public) {
            _pump();
            return; // a reply from a session that has since ended
        }
        var _data = gm48_json(_text);
        switch (_job.kind) {
            case "device_code": _received_code(_status, _data); break;
            case "device_token": _received_token(_status, _data); break;
            case "refresh": _received_refresh(_status, _data); break;
            default: _received_api(_job, _status, _data, _text); break;
        }
        _pump();
    };

    #endregion

    #region Internal

    static _enqueue = function(_job, _front = false) {
        if (!variable_struct_exists(_job, "generation")) _job.generation = session_generation;
        if (!variable_struct_exists(_job, "retried")) _job.retried = false;
        if (!variable_struct_exists(_job, "oauth")) _job.oauth = false;
        if (!variable_struct_exists(_job, "public")) _job.public = false;
        if (_front) {
            array_insert(_queue, 0, _job);
        } else {
            array_push(_queue, _job);
        }
        _pump();
    };

    static _pump = function() {
        if (!is_undefined(_active) || array_length(_queue) == 0) return;
        var _job = _queue[0];
        array_delete(_queue, 0, 1);
        var _url = _job.oauth
            ? config.base_url + "/" + _job.path
            : config.base_url + "/api/v4/" + _job.path;
        var _headers = ds_map_create();
        _headers[? "Accept"] = "application/json";
        if (_job.content_type == "form") _headers[? "Content-Type"] = "application/x-www-form-urlencoded";
        if (_job.content_type == "json") _headers[? "Content-Type"] = "application/json";
        if (!_job.oauth && !_job.public && _access != "") _headers[? "Authorization"] = "Bearer " + _access;
        _job.sent_at = _now();
        _active = _job;
        _job.request_id = _send_http(_url, _job.method, _headers, _job.body);
        ds_map_destroy(_headers);
    };

    static _request_code = function() {
        _reset_code();
        phase = "requesting_code";
        message = "Asking gm48.net for a sign-in code.";
        _enqueue({
            kind: "device_code", oauth: true, method: "POST", path: "oauth/device/code", content_type: "form",
            body: "client_id=" + gm48_url_encode(config.client_id) + "&scope=" + gm48_url_encode(_scopes()),
        });
    };

    static _received_code = function(_status, _data) {
        var _device = gm48_field(_data, "device_code");
        if (!is_string(_device) || _device == "") {
            var _error = gm48_field(_data, "error", "");
            // Browser builds get error replies without a body: a 401 here is invalid_client.
            if (_error == "" && _status == 401) _error = "invalid_client";
            _fail_sign_in(_error == "invalid_client"
                ? "This build is not set up for gm48.net sign-in. Check the client ID in gm48_game."
                : "Could not reach gm48.net. Check your connection and try again.");
            return;
        }
        _device_code = _device;
        _interval = max(1, gm48_field(_data, "interval", 5));
        code = {
            user_code: string(gm48_field(_data, "user_code", "")),
            verification_uri: string(gm48_field(_data, "verification_uri", "")),
            verification_uri_complete: string(gm48_field(_data, "verification_uri_complete", "")),
            expires_at: _now() + gm48_field(_data, "expires_in", 600) * 1000,
        };
        _next_poll = _now() + _interval * 1000;
        phase = "waiting";
        message = "Go to gm48.net and enter the code.";
    };

    static _received_token = function(_status, _data) {
        _polling = false;
        if (is_string(gm48_field(_data, "access_token"))) {
            _store_tokens(_data);
            _reset_code();
            _check_session();
            return;
        }
        switch (gm48_field(_data, "error", "")) {
            case "authorization_pending":
                _next_poll = _now() + _interval * 1000;
                break;
            case "slow_down":
                _interval += 5;
                _next_poll = _now() + _interval * 1000;
                break;
            case "expired_token":
                _request_code();
                break;
            case "access_denied":
                _reset_code();
                phase = "signed_out";
                message = "Sign-in cancelled.";
                _hold_sign_in();
                break;
            default:
                // A dropped connection, or (in browser builds, which get error replies without
                // a body) a 400 whose reason cannot be read: keep waiting. The code's own
                // expiry still ends the wait.
                if (_status == 0 || (_status == 400 && !is_struct(_data))) {
                    _next_poll = _now() + _interval * 1000;
                } else {
                    _fail_sign_in("Could not reach gm48.net. Check your connection and try again.");
                }
        }
    };

    static _check_session = function() {
        phase = "loading_profile";
        message = "Loading your gm48.net profile.";
        _enqueue({ kind: "profile", method: "GET", path: "user/me", body: "", content_type: "" });
    };

    static _received_profile = function(_status, _data) {
        var _profile = gm48_field(_data, "data");
        if (_status != 200 || !is_struct(_profile)) {
            phase = "signed_out";
            last_error = "Could not load your gm48.net profile. Try again.";
            message = last_error;
            return;
        }
        user = {
            id: gm48_field(_profile, "id", 0),
            name: string(gm48_field(_profile, "name", "")),
            avatar: string(gm48_field(_profile, "avatar_asset", "")),
        };
        ready = true;
        phase = "ready";
        last_error = "";
        sign_in_note = "";
        message = "Signed in as " + user.name + ".";
        session_generation += 1;
        _save_tokens();
        // A catalog that failed at boot (offline, say) loads again before anything needs it.
        if (catalog.failed) load_catalog();
        _each_module("_on_signed_in");
        // Held progress goes after the modules' own loads: awards first, then scores.
        if (is_struct(achievements)) achievements._send_held();
        if (is_struct(leaderboards)) leaderboards._send_held();
        _emit({ type: GM48_EVENT_SIGNED_IN, user: user });
    };

    static _received_refresh = function(_status, _data) {
        if (is_string(gm48_field(_data, "access_token"))) {
            _store_tokens(_data);
            _save_tokens();
            if (!is_undefined(_after_refresh)) {
                var _job = _after_refresh;
                _after_refresh = undefined;
                _enqueue(_job, true);
            }
            return;
        }
        // Only gm48.net saying the refresh token is no good ends the session. Offline, a
        // maintenance page or a rate limit keeps the tokens, and the waiting job hears why.
        var _error = gm48_field(_data, "error", "");
        // Browser builds get error replies without a body; OAuth answers a refused grant with 400.
        if (_error == "" && _status == 400 && !is_struct(_data)) _error = "invalid_grant";
        if (_error == "invalid_grant" || _error == "invalid_request" || _error == "invalid_client") {
            sign_out();
            last_error = "Your session ended. Sign in again.";
            message = last_error;
            return;
        }
        var _waiting = _after_refresh;
        _after_refresh = undefined;
        if (!is_undefined(_waiting)) _received_api(_waiting, _status, _data, "");
    };

    static _received_api = function(_job, _status, _data, _text) {
        if (_status == 401 && !_job.retried && _refresh_token != "") {
            _job.retried = true;
            _after_refresh = _job;
            _enqueue({
                kind: "refresh", oauth: true, method: "POST", path: "oauth/token", content_type: "form",
                body: "grant_type=refresh_token&client_id=" + gm48_url_encode(config.client_id)
                    + "&refresh_token=" + gm48_url_encode(_refresh_token),
            }, true);
            return;
        }
        if (_job.kind == "profile") {
            _received_profile(_status, _data);
            return;
        }
        if (variable_struct_exists(_job, "done")) _job.done(_status, _data, _text);
    };

    static _received_catalog = function(_status, _data) {
        var _game = gm48_field(_data, "data");
        if (_status != 200 || !is_struct(_game)) {
            catalog.failed = true;
            if (is_struct(ui)) ui._on_catalog_failed();
            last_error = "Could not load this game from gm48.net.";
            if (_status == 404) {
                _problem("catalog_404", "Game ID " + string(config.game_id) + " isn't on gm48.net. Copy the setup code again from your game's dashboard on gm48.net, under gm48.net in your game.");
            } else if (_status <= 0) {
                _problem("catalog_offline", "Could not reach " + config.base_url + ". Your game keeps working, and gm48 tries again when the player signs in.");
            } else {
                _problem("catalog_other", "gm48.net could not load this game (" + string(_status) + "). It tries again when the player signs in.");
            }
            _emit({ type: GM48_EVENT_CATALOG, loaded: false, failed: true });
            return;
        }
        var _achievements = [], _leaderboards = [];
        var _rows = gm48_field(_game, "achievements", []);
        for (var _i = 0; is_array(_rows) && _i < array_length(_rows); ++_i) {
            var _uuid = gm48_field(_rows[_i], "uuid", "");
            if (!gm48_uuid(_uuid)) continue;
            array_push(_achievements, {
                uuid: _uuid,
                name: string(gm48_field(_rows[_i], "name", "")),
                description: string(gm48_field(_rows[_i], "description", "")),
                icon_url: _icon_url(gm48_field(_rows[_i], "icons")),
            });
        }
        _rows = gm48_field(_game, "leaderboards", []);
        for (var _i = 0; is_array(_rows) && _i < array_length(_rows); ++_i) {
            array_push(_leaderboards, {
                id: gm48_field(_rows[_i], "id", 0),
                name: string(gm48_field(_rows[_i], "name", "")),
                descending: gm48_field(_rows[_i], "is_sorting_descending", true) == true,
            });
        }
        catalog = { loaded: true, failed: false, name: string(gm48_field(_game, "name", "")), achievements: _achievements, leaderboards: _leaderboards };
        if (is_struct(achievements)) achievements._on_catalog();
        if (is_struct(leaderboards)) leaderboards._on_catalog();
        if (is_struct(ui)) ui._on_catalog();
        _emit({ type: GM48_EVENT_CATALOG, loaded: true, failed: false });
    };

    /// The large icon (sharp at toast size), or the small one when there is no large one.
    static _icon_url = function(_icons) {
        var _large = string(gm48_field(_icons, "large", ""));
        return _large != "" ? _large : string(gm48_field(_icons, "small", ""));
    };

    /// Hear an event: on(GM48_EVENT_EARNED, function(_event) { ... }). Several listeners can
    /// hear the same type; they run in the order they were added.
    /// @param {String} _type One of the GM48_EVENT_ macros.
    /// @param {Function} _fn Called with the event struct, which has a type and the fields of that event.
    /// @return {Real} A handle for off().
    static on = function(_type, _fn) {
        var _known = [GM48_EVENT_EARNED, GM48_EVENT_SCORED, GM48_EVENT_FAILED, GM48_EVENT_SIGNED_IN, GM48_EVENT_SIGNED_OUT, GM48_EVENT_CATALOG, GM48_EVENT_OPENED, GM48_EVENT_CLOSED, GM48_EVENT_MATCH_JOINED, GM48_EVENT_PLAYER_JOINED, GM48_EVENT_PLAYER_LEFT, GM48_EVENT_MATCH_STARTED, GM48_EVENT_MATCH_ENDED, GM48_EVENT_MESSAGE, GM48_EVENT_BYTES, GM48_EVENT_MATCHES];
        if (!is_string(_type) || array_get_index(_known, _type) < 0) {
            _problem("event:" + string(_type), "gm48_on: there's no event called \"" + string(_type) + "\". Use one of the GM48_EVENT_ macros.");
            return -1;
        }
        if (!is_method(_fn) && !(is_numeric(_fn) && script_exists(_fn))) {
            _problem("event_fn:" + _type, "gm48_on needs a function: pass on_earned, not on_earned().");
            return -1;
        }
        var _handle = _next_handle++;
        array_push(_listeners, { handle: _handle, type: _type, fn: _fn });
        return _handle;
    };

    /// Stop hearing an event.
    /// @param {Real} _handle What on() returned.
    /// @return {Bool} True when a listener was removed.
    static off = function(_handle) {
        for (var _i = 0; _i < array_length(_listeners); ++_i) {
            if (_listeners[_i].handle == _handle) {
                array_delete(_listeners, _i, 1);
                return true;
            }
        }
        return false;
    };

    static _emit = function(_event) {
        if (is_struct(ui)) ui._on_event(_event);
        // A copy, so a listener can call off() while the event is being delivered.
        var _heard = array_create(array_length(_listeners));
        array_copy(_heard, 0, _listeners, 0, array_length(_listeners));
        for (var _i = 0; _i < array_length(_heard); ++_i) {
            if (_heard[_i].type == _event.type) _heard[_i].fn(_event);
        }
    };

    static _store_tokens = function(_data) {
        _access = _data.access_token;
        var _refresh = gm48_field(_data, "refresh_token");
        if (is_string(_refresh) && _refresh != "") _refresh_token = _refresh; // refresh tokens rotate
        _expires_at = gm48_now() + gm48_field(_data, "expires_in", 3600);
    };

    static _restore = function(_saved) {
        _access = _saved.access_token;
        _refresh_token = _saved.refresh_token;
        _expires_at = _saved.expires_at;
        user = { id: _saved.user_id, name: _saved.name, avatar: "" };
        _check_session();
    };

    static _fail_sign_in = function(_error) {
        _reset_code();
        phase = "signed_out";
        last_error = _error;
        message = _error;
        _hold_sign_in();
    };

    /// Sign-in ended without the player signed in (closed, refused or failed): gm48_sign_in
    /// called every Step leaves it ended until a Step passes without the call.
    static _hold_sign_in = function() {
        _sign_in_held = true;
        _sign_in_held_seen = true;
    };

    static _reset_code = function() {
        code = undefined;
        _device_code = "";
        _polling = false;
    };

    static _clear_session = function() {
        session_generation += 1;
        // Public requests (the catalog) are not the player's, so they stay queued.
        _queue = array_filter(_queue, function(_job) { return _job.public; });
        if (!is_undefined(_active) && !_active.public) _active = undefined;
        _after_refresh = undefined;
        _access = "";
        _refresh_token = "";
        _expires_at = 0;
        _reset_code();
        user = { id: 0, name: "", avatar: "" };
        ready = false;
        phase = "signed_out";
        _pump(); // a public request (the catalog, a page) may be waiting
    };

    /// Every module defines _on_signed_in, _on_signed_out, retry and _step. They are static
    /// methods, which variable_struct_exists cannot see, so each hook is called by name.
    static _each_module = function(_hook) {
        var _modules = [leaderboards, achievements, multiplayer];
        for (var _i = 0; _i < array_length(_modules); ++_i) {
            var _module = _modules[_i];
            if (!is_struct(_module)) continue;
            switch (_hook) {
                case "_on_signed_in": _module._on_signed_in(); break;
                case "_on_signed_out": _module._on_signed_out(); break;
                case "retry": _module.retry(); break;
                case "_step": _module._step(); break;
            }
        }
    };

    /// Browser builds keep tokens in memory only: every hosted entry shares one web origin,
    /// so another game's code could read them from browser storage.
    static _storage_allowed = function() {
        return !_is_browser();
    };

    /// gm48_auth.ini, or gm48_auth_<profile>.ini when GM48_PROFILE is set (two local copies of a game).
    static _auth_file = function() {
        var _profile = _is_browser() ? "" : environment_get_variable("GM48_PROFILE");
        return _profile == "" ? "gm48_auth.ini" : "gm48_auth_" + _profile + ".ini";
    };

    static _load_tokens = function() {
        if (!_storage_allowed() || !file_exists(_auth_file())) return undefined;
        ini_open(_auth_file());
        var _saved = {
            access_token: ini_read_string("auth", "access_token", ""),
            refresh_token: ini_read_string("auth", "refresh_token", ""),
            expires_at: ini_read_real("auth", "expires_at", 0),
            user_id: ini_read_real("auth", "user_id", 0),
            name: ini_read_string("auth", "name", ""),
            scopes: ini_read_string("auth", "scopes", ""),
        };
        ini_close();
        return _saved.access_token == "" ? undefined : _saved;
    };

    static _save_tokens = function() {
        if (!_storage_allowed() || _access == "") return;
        _write_auth({
            access_token: _access,
            refresh_token: _refresh_token,
            expires_at: _expires_at,
            user_id: user.id,
            name: user.name,
            scopes: _scopes(),
        });
    };

    static _delete_tokens = function() {
        if (_storage_allowed() && file_exists(_auth_file())) file_delete(_auth_file());
    };

    #endregion
}
