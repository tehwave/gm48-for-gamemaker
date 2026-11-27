/// Checks for the GM48 core: device sign-in, tokens, the request queue and the profile.

/// Records an outgoing request instead of sending it.
function gm48_test_send(_url, _method, _headers, _body) {
    var _copy = {};
    var _key = ds_map_find_first(_headers);
    while (!is_undefined(_key)) {
        _copy[$ _key] = _headers[? _key];
        _key = ds_map_find_next(_headers, _key);
    }
    array_push(global.gm48_sent, { url: _url, method: _method, headers: _copy, body: _body });
    return array_length(global.gm48_sent);
}

/// A client wired to the fake transport and a fake clock. Never touches the network or disk.
/// @param {Struct} [_modules]
function gm48_test_client(_modules = undefined) {
    var _config = gm48_config();
    _config.base_url = "https://gm48.test";
    _config.game_id = 12;
    _config.client_id = "client-123";
    // Start from the shipped defaults, so a gm48_config filled in for local testing can't change the checks.
    _config.modules = is_undefined(_modules) ? { leaderboards: false, achievements: false, multiplayer: false } : _modules;
    global.gm48_sent = [];
    global.gm48_fake_time = 0;
    var _client = new GM48(_config);
    _client._send_http = gm48_test_send;
    _client._now = function() { return global.gm48_fake_time; };
    _client._is_browser = function() { return true; };
    return _client;
}

function gm48_test_last_sent() {
    return global.gm48_sent[array_length(global.gm48_sent) - 1];
}

/// Answer the request the client is waiting on.
function gm48_test_reply(_client, _status, _body) {
    _client._received(_client._active, _status, is_string(_body) ? _body : json_stringify(_body));
}

/// Let the poll interval pass, poll, and answer the poll. Error bodies answer 400.
function gm48_test_reply_after_poll(_client, _wait, _body) {
    global.gm48_fake_time += _wait;
    _client.step();
    gm48_test_reply(_client, variable_struct_exists(_body, "error") ? 400 : 200, _body);
}

/// Sign a test client in all the way, as if the player approved the code.
function gm48_test_sign_in(_client) {
    _client.sign_in();
    gm48_test_reply(_client, 200, { device_code: "dev-1", user_code: "BCDFGHJK", verification_uri: "https://gm48.test/oauth/device", verification_uri_complete: "https://gm48.test/oauth/device?user_code=BCDFGHJK", expires_in: 600, interval: 5 });
    gm48_test_reply_after_poll(_client, 5000, { token_type: "Bearer", access_token: "access-1", refresh_token: "refresh-1", expires_in: 3600 });
    gm48_test_reply(_client, 200, { data: { id: 7, name: "Ada", avatar_asset: "https://x/a.png" } });
}

function gm48_test_code_reply() {
    return { device_code: "dev-1", user_code: "BCDFGHJK", verification_uri: "https://gm48.test/oauth/device", verification_uri_complete: "https://gm48.test/oauth/device?user_code=BCDFGHJK", expires_in: 600, interval: 5 };
}

function gm48_test_core() {
    // Scopes follow the enabled modules, always starting with me.
    var _client = gm48_test_client({ leaderboards: true, achievements: false, multiplayer: true });
    gm48_check(_client._scopes() == "me leaderboards multiplayer", "scopes follow the enabled modules");
    _client.dispose();

    // Disabled modules are undefined.
    _client = gm48_test_client({ leaderboards: false, achievements: false, multiplayer: false });
    gm48_check(is_undefined(_client.leaderboards) && is_undefined(_client.achievements) && is_undefined(_client.multiplayer), "disabled modules are undefined");
    _client.dispose();

    // Requesting a code.
    _client = gm48_test_client({ leaderboards: true, achievements: false, multiplayer: true });
    gm48_check(_client.sign_in(), "sign_in starts");
    var _sent = gm48_test_last_sent();
    gm48_check(_sent.url == "https://gm48.test/oauth/device/code" && _sent.method == "POST", "sign_in posts the device code request");
    gm48_check(_sent.body == "client_id=client-123&scope=me%20leaderboards%20multiplayer", "device code body has the client and scopes");
    gm48_check(!variable_struct_exists(_sent.headers, "Authorization"), "the code request carries no Authorization header");
    gm48_check(_sent.headers[$ "Content-Type"] == "application/x-www-form-urlencoded" && _sent.headers[$ "Accept"] == "application/json", "OAuth requests are forms that accept JSON");
    gm48_check(_client.phase == "requesting_code", "phase is requesting_code while asking");

    // Waiting for approval.
    gm48_test_reply(_client, 200, gm48_test_code_reply());
    gm48_check(_client.phase == "waiting", "a code moves to waiting");
    gm48_check(_client.code.user_code == "BCDFGHJK" && _client.code.verification_uri == "https://gm48.test/oauth/device", "the code is kept to show");
    var _before = array_length(global.gm48_sent);
    global.gm48_fake_time += 4000;
    _client.step();
    gm48_check(array_length(global.gm48_sent) == _before, "no poll before the interval");
    global.gm48_fake_time += 1000;
    _client.step();
    _sent = gm48_test_last_sent();
    gm48_check(_sent.url == "https://gm48.test/oauth/token", "a poll goes to the token endpoint");
    gm48_check(string_pos("grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Adevice_code", _sent.body) == 1, "the poll uses the device grant");
    gm48_check(string_pos("device_code=dev-1", _sent.body) > 0 && string_pos("client_id=client-123", _sent.body) > 0, "the poll names the device code and client");

    // Pending keeps waiting; slow_down adds five seconds.
    gm48_test_reply(_client, 400, { error: "authorization_pending" });
    gm48_check(_client.phase == "waiting", "authorization_pending keeps waiting");
    gm48_test_reply_after_poll(_client, 5000, { error: "slow_down" });
    gm48_check(_client._interval == 10, "slow_down adds five seconds to the interval");
    _before = array_length(global.gm48_sent);
    global.gm48_fake_time += 9000;
    _client.step();
    gm48_check(array_length(global.gm48_sent) == _before, "the slower interval is respected");

    // An expired code asks for a new one.
    global.gm48_fake_time += 600000;
    _client.step();
    gm48_check(gm48_test_last_sent().url == "https://gm48.test/oauth/device/code", "an expired code requests a fresh one");
    _client.dispose();

    // Denied.
    _client = gm48_test_client();
    _client.sign_in();
    gm48_test_reply(_client, 200, gm48_test_code_reply());
    gm48_test_reply_after_poll(_client, 5000, { error: "access_denied" });
    gm48_check(_client.phase == "signed_out" && _client.message == "Sign-in cancelled.", "access_denied cancels sign-in");
    _client.dispose();

    // Approved: tokens, then the profile.
    _client = gm48_test_client();
    _client.sign_in();
    gm48_test_reply(_client, 200, gm48_test_code_reply());
    gm48_test_reply_after_poll(_client, 5000, { token_type: "Bearer", access_token: "access-1", refresh_token: "refresh-1", expires_in: 3600 });
    gm48_check(_client.phase == "loading_profile", "tokens move to loading_profile");
    _sent = gm48_test_last_sent();
    gm48_check(_sent.url == "https://gm48.test/api/v4/user/me" && _sent.method == "GET", "the profile request follows");
    gm48_check(_sent.headers[$ "Authorization"] == "Bearer access-1", "API requests carry the bearer token");
    gm48_check(!variable_struct_exists(_sent.headers, "Game-Token"), "no request carries a Game-Token");
    var _generation = _client.session_generation;
    gm48_test_reply(_client, 200, { data: { id: 7, name: "Ada", avatar_asset: "https://x/a.png" } });
    gm48_check(_client.ready && _client.phase == "ready", "the profile makes the client ready");
    gm48_check(_client.user.id == 7 && _client.user.name == "Ada" && _client.user.avatar == "https://x/a.png", "the profile fills user");
    gm48_check(_client.session_generation == _generation + 1, "becoming ready starts a new session generation");

    // A 401 refreshes once and replays the job.
    global.gm48_probe_status = -1;
    var _job = { kind: "probe", method: "GET", path: "games/12/sessions", body: "", content_type: "", done: function(_status, _data, _text) { global.gm48_probe_status = _status; } };
    _client._request(_job);
    gm48_test_reply(_client, 401, { message: "Unauthenticated." });
    _sent = gm48_test_last_sent();
    gm48_check(_sent.url == "https://gm48.test/oauth/token" && string_pos("grant_type=refresh_token", _sent.body) == 1, "a 401 refreshes the token");
    gm48_check(string_pos("refresh_token=refresh-1", _sent.body) > 0 && string_pos("client_id=client-123", _sent.body) > 0, "the refresh names the client and refresh token");
    gm48_test_reply(_client, 200, { token_type: "Bearer", access_token: "access-2", refresh_token: "refresh-2", expires_in: 3600 });
    gm48_check(_client._refresh_token == "refresh-2", "the rotated refresh token is kept");
    _sent = gm48_test_last_sent();
    gm48_check(_sent.url == "https://gm48.test/api/v4/games/12/sessions" && _sent.headers[$ "Authorization"] == "Bearer access-2", "the job is replayed with the new token");
    gm48_check(_client._active.retried, "the replayed job is marked retried");
    gm48_test_reply(_client, 200, { data: [] });
    gm48_check(global.gm48_probe_status == 200, "the replayed job completes");

    // A second 401 whose refresh is refused signs out.
    _client._request({ kind: "probe", method: "GET", path: "games/12/sessions", body: "", content_type: "", done: function(_status, _data, _text) { global.gm48_probe_status = _status; } });
    gm48_test_reply(_client, 401, {});
    gm48_test_reply(_client, 400, { error: "invalid_grant" });
    gm48_check(!_client.ready && _client.phase == "signed_out", "invalid_grant signs out");
    gm48_check(_client.last_error == "Your session ended. Sign in again.", "invalid_grant explains the session ended");
    gm48_check(_client._access == "" && _client._refresh_token == "", "invalid_grant clears the tokens");
    _client.dispose();

    // A refresh that fails for any other reason keeps the player signed in.
    var _server_errors = [[503, "<html>Down for maintenance</html>"], [429, "{\"message\":\"Too Many Attempts.\"}"], [500, "{\"error\":\"server_error\"}"]];
    for (var _e = 0; _e < array_length(_server_errors); ++_e) {
        _client = gm48_test_client();
        gm48_test_sign_in(_client);
        global.gm48_probe_status = -1;
        _client._request({ kind: "probe", method: "GET", path: "games/12/sessions", body: "", content_type: "", done: function(_status, _data, _text) { global.gm48_probe_status = _status; } });
        gm48_test_reply(_client, 401, {});
        gm48_test_reply(_client, _server_errors[_e][0], _server_errors[_e][1]);
        gm48_check(_client.ready && _client._refresh_token == "refresh-1" && _client._access == "access-1", "a " + string(_server_errors[_e][0]) + " refresh keeps the sign-in");
        gm48_check(global.gm48_probe_status == _server_errors[_e][0], "the waiting job hears the refresh failure");
        _client.dispose();
    }

    // invalid_request and invalid_client end the session like invalid_grant.
    var _final_errors = ["invalid_request", "invalid_client"];
    for (var _e = 0; _e < array_length(_final_errors); ++_e) {
        _client = gm48_test_client();
        gm48_test_sign_in(_client);
        _client._request({ kind: "probe", method: "GET", path: "games/12/sessions", body: "", content_type: "", done: function(_status, _data, _text) {} });
        gm48_test_reply(_client, 401, {});
        gm48_test_reply(_client, 400, { error: _final_errors[_e] });
        gm48_check(!_client.ready && _client._refresh_token == "", _final_errors[_e] + " ends the session");
        _client.dispose();
    }

    // GX.games and HTML5 builds count as browsers, so tokens stay out of shared storage.
    gm48_check(gm48_is_browser_platform(browser_chrome, os_windows), "an HTML5 build is a browser");
    gm48_check(gm48_is_browser_platform(browser_not_a_browser, os_gxgames), "a GX.games build is a browser");
    gm48_check(gm48_is_browser_platform(browser_not_a_browser, os_operagx), "an Opera GX build is a browser");
    gm48_check(!gm48_is_browser_platform(browser_not_a_browser, os_windows) && !gm48_is_browser_platform(browser_not_a_browser, os_macosx), "desktop builds are not browsers");

    // Browser builds get error replies with their status but an empty body.
    _client = gm48_test_client();
    _client.sign_in();
    gm48_test_reply(_client, 200, gm48_test_code_reply());
    global.gm48_fake_time += 5000;
    _client.step();
    gm48_test_reply(_client, 400, "");
    gm48_check(_client.phase == "waiting" && !_client._polling, "a 400 poll without a body keeps waiting");
    global.gm48_fake_time += 5000;
    _client.step();
    gm48_check(gm48_test_last_sent().url == "https://gm48.test/oauth/token", "polling carries on after a bodiless 400");
    _client.dispose();

    _client = gm48_test_client();
    _client.sign_in();
    gm48_test_reply(_client, 401, "");
    gm48_check(_client.last_error == "This build is not set up for gm48.net sign-in. Check the client ID in gm48_config.", "a bodiless 401 on the code request means the client ID is wrong");
    _client.dispose();

    _client = gm48_test_client();
    gm48_test_sign_in(_client);
    _client._request({ kind: "probe", method: "GET", path: "games/12/sessions", body: "", content_type: "", done: function(_status, _data, _text) {} });
    gm48_test_reply(_client, 401, "");
    gm48_test_reply(_client, 400, "");
    gm48_check(!_client.ready && _client.last_error == "Your session ended. Sign in again.", "a bodiless 400 refresh is OAuth's invalid_grant and ends the session");
    _client.dispose();

    // A reply from before sign-out is dropped.
    _client = gm48_test_client();
    gm48_test_sign_in(_client);
    global.gm48_probe_status = -1;
    _client._request({ kind: "probe", method: "GET", path: "games/12/sessions", body: "", content_type: "", done: function(_status, _data, _text) { global.gm48_probe_status = _status; } });
    var _stale = _client._active;
    _client.sign_out();
    _client._received(_stale, 200, "{}");
    gm48_check(global.gm48_probe_status == -1, "a reply from before sign-out is dropped");
    _client.dispose();

    // GameMaker reports 4xx and 5xx replies with a negative status but a real http_status.
    _client = gm48_test_client();
    gm48_test_sign_in(_client);
    global.gm48_probe_status = -1;
    _client._request({ kind: "probe", method: "GET", path: "games/12/sessions", body: "", content_type: "", done: function(_status, _data, _text) { global.gm48_probe_status = _status; } });
    var _event = ds_map_create();
    _event[? "id"] = _client._active.request_id + 1000;
    _event[? "status"] = 0;
    _client.http_event(_event);
    gm48_check(global.gm48_probe_status == -1, "an unrelated HTTP event is ignored");
    _event[? "id"] = _client._active.request_id;
    _event[? "status"] = 1;
    _client.http_event(_event);
    gm48_check(global.gm48_probe_status == -1, "a progress event is ignored");
    _event[? "status"] = -1;
    _event[? "http_status"] = 403;
    _event[? "result"] = "{\"message\":\"No.\"}";
    _client.http_event(_event);
    gm48_check(global.gm48_probe_status == 403, "a negative status with an HTTP status keeps the HTTP status");
    _client._request({ kind: "probe", method: "GET", path: "games/12/sessions", body: "", content_type: "", done: function(_status, _data, _text) { global.gm48_probe_status = _status; } });
    _event[? "id"] = _client._active.request_id;
    _event[? "status"] = -1;
    _event[? "http_status"] = 0;
    _event[? "result"] = "";
    _client.http_event(_event);
    gm48_check(global.gm48_probe_status == 0, "a negative status without an HTTP status is a dropped connection");
    ds_map_destroy(_event);
    _client.dispose();

    // JSON bodies.
    _client = gm48_test_client();
    gm48_test_sign_in(_client);
    _client._request({ kind: "probe", method: "POST", path: "games/12/sessions", body: "{}", content_type: "json", done: function(_status, _data, _text) {} });
    gm48_check(gm48_test_last_sent().headers[$ "Content-Type"] == "application/json", "JSON jobs send application/json");
    _client.dispose();

    // Misconfigured builds.
    _client = gm48_test_client();
    _client.sign_in();
    gm48_test_reply(_client, 401, { error: "invalid_client", error_description: "Client authentication failed" });
    gm48_check(_client.phase == "signed_out" && _client.last_error == "This build is not set up for gm48.net sign-in. Check the client ID in gm48_config.", "invalid_client explains the setup problem");
    _client.dispose();

    _client = gm48_test_client();
    _client.config.client_id = "";
    gm48_check(!_client.sign_in() && array_length(global.gm48_sent) == 0, "no client ID means no request");
    _client.config.client_id = "client-123";
    _client.config.game_id = 0;
    gm48_check(!_client.sign_in() && array_length(global.gm48_sent) == 0, "no game ID means no request");
    _client.dispose();

    // A stored session that was revoked while the game was closed.
    _client = gm48_test_client();
    _client._restore({ access_token: "old-access", refresh_token: "old-refresh", expires_at: gm48_now() + 3600, user_id: 7, name: "Ada" });
    gm48_check(_client.phase == "loading_profile" && !_client.ready, "a stored session is checked before it counts");
    gm48_test_reply(_client, 401, {});
    gm48_test_reply(_client, 400, { error: "invalid_grant" });
    gm48_check(_client.phase == "signed_out" && !_client.ready && _client.user.id == 0, "a revoked stored session ends signed out");
    _client.dispose();

    // Cancelling and opening the page.
    _client = gm48_test_client();
    _client.sign_in();
    gm48_test_reply(_client, 200, gm48_test_code_reply());
    _client.cancel_sign_in();
    gm48_check(_client.phase == "signed_out" && is_undefined(_client.code), "cancel_sign_in returns to signed out");
    gm48_check(!_client.open_sign_in_page(), "there is no page to open without a code");
    _client.dispose();

    // Storage stays off in browser builds.
    _client = gm48_test_client();
    gm48_check(!_client._storage_allowed(), "browser builds keep tokens in memory only");
    _client._is_browser = function() { return false; };
    gm48_check(_client._storage_allowed(), "desktop builds may store tokens");
    var _file = _client._auth_file();
    gm48_check(_file == "gm48_auth.ini" || string_pos("gm48_auth_", _file) == 1, "the token file is gm48_auth.ini or a profile copy");
    _client.dispose();
}
