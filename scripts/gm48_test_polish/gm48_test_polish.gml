/// Checks for the smaller review findings, fixed after the main build.
function gm48_test_polish() {
    var _uuid = "aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee";
    var _modules = { leaderboards: true, achievements: true, multiplayer: false };

    // The leaderboard heading is a setting, "Leaderboards" by default.
    gm48_check(gm48_config().ui.leaderboard_heading == "Leaderboards", "the leaderboard heading defaults to Leaderboards");

    // Signing out never leaves a board stuck loading or sending.
    var _client = gm48_test_client_with_catalog(_modules);
    gm48_test_sign_in(_client);
    gm48_test_reply(_client, 200, { data: [] });
    _client.leaderboards.load_page(3, 1);
    _client.leaderboards.submit(3, 10);
    _client.sign_out();
    gm48_check(!_client.leaderboards.board(3).loading && !_client.leaderboards.board(3).sending, "signing out clears loading and sending");
    _client.dispose();

    // Cancelling sign-in sends a public request that was waiting behind it.
    _client = gm48_test_client(_modules);
    _client.sign_in();
    _client.load_catalog();
    _client.cancel_sign_in();
    gm48_check(gm48_test_last_sent().url == "https://gm48.test/api/v4/games/12", "a waiting public request is sent after a cancelled sign-in");
    _client.dispose();

    // A held award whose first send fails still counts as held when retry() lands it.
    _client = gm48_test_client_with_catalog(_modules);
    var _events = [];
    _client.on(GM48_EVENT_EARNED, method({ events: _events }, function(_event) { array_push(events, _event); }));
    _client.achievements.award(_uuid);
    gm48_test_sign_in(_client);
    gm48_test_reply(_client, 200, { data: [] });
    gm48_test_reply(_client, 500, "");
    gm48_check(_client.achievements.failed(_uuid), "the held award's first send failed");
    _client.achievements.retry();
    gm48_test_reply(_client, 200, { data: [] });
    gm48_test_reply(_client, 201, {});
    var _last = _events[array_length(_events) - 1];
    gm48_check(_client.achievements.earned(_uuid) && _last.from_hold, "the retried held award is still from the hold, so no second toast");
    _client.dispose();

    // While a saved sign-in is restoring, an award gets a plain toast, not the sign-in strip.
    _client = gm48_test_ui_client();
    _client.phase = "loading_profile";
    _client.achievements.award(_uuid);
    _client.ui.step();
    var _toast = _client.ui.toasts[0];
    gm48_check(!_toast.strip && _toast.duration == 4000 && _toast.description == "Drift across the first valley" && !_client.ui._strip_shown, "no strip while a saved sign-in restores");
    _client.dispose();

    // After a sign-in ends (signed out, or cancelled), the next signed-out award gets the strip again.
    _client = gm48_test_ui_client();
    _client.achievements.award(_uuid);
    _client.ui.step();
    gm48_check(_client.ui.toasts[0].strip, "the first signed-out award gets the strip");
    _client.sign_out();
    _client.achievements.award("bbbbbbbb-bbbb-4ccc-8ddd-eeeeeeeeeeee");
    _client.ui.step();
    gm48_check(_client.ui.toasts[1].strip, "after a session ends the strip shows again");
    _client.dispose();

    // Reduced motion shows a new best's final value at once.
    _client = gm48_test_ui_client();
    var _ui = _client.ui;
    _ui.best_flash = { id: 3, from: "3900", to: 3500, born: global.gm48_fake_time };
    _ui.board_id = 3;
    gm48_check(gm48_ui_best_value(_ui, "3900") == "3900", "the count-up starts from the old best");
    _ui.config.reduced_motion = true;
    gm48_check(gm48_ui_best_value(_ui, "3900") == "3500", "reduced motion shows the new best at once");
    _client.dispose();

    // Toasts use the large icon, falling back to the small one.
    _client = gm48_test_client_with_catalog(_modules);
    gm48_check(_client.find_achievement(_uuid).icon_url == "https://gm48.test/l1.png", "toasts use the large icon");
    _client.dispose();
    _client = gm48_test_client(_modules);
    _client._received_catalog(200, { data: { id: 12, name: "G", achievements: [{ uuid: _uuid, name: "A", description: "", icons: { large: "", small: "https://gm48.test/s1.png" } }], leaderboards: [] } });
    gm48_check(_client.find_achievement(_uuid).icon_url == "https://gm48.test/s1.png", "without a large icon the small one is used");
    _client.dispose();

    // The leaderboard panel keeps the 40 px safe margin.
    var _layout = gm48_ui_layout(1280, 720, "top_right");
    gm48_check(_layout.leaderboard.y >= _layout.margin && _layout.leaderboard.y + _layout.leaderboard.h <= 720 - _layout.margin, "the leaderboard stays inside the safe margin");

    // Odd score text is not a number.
    gm48_check(is_undefined(gm48_score_number(".")) && is_undefined(gm48_score_number(":")) && is_undefined(gm48_score_number("1:")) && gm48_score_number("5.5") == 5.5 && gm48_score_number("01:02.5") == 62.5, "score text with no digits is not a number");
    // Like gm48.net, a plain number may carry a sign; a time may not.
    gm48_check(gm48_score_number("-5") == -5 && gm48_score_number("+5") == 5 && gm48_score_number("-2.5") == -2.5, "a signed number is a number");
    gm48_check(is_undefined(gm48_score_number("-")) && is_undefined(gm48_score_number("--5")) && is_undefined(gm48_score_number("5-")) && is_undefined(gm48_score_number("-1:30")), "a lone sign, two signs or a signed time is not a number");

    // Text styles scale one SDF font exactly: no fonts are made at runtime.
    gm48_ui_font("body", 1);
    gm48_check(abs(gm48_ui_text_scale() - 18 / 32) < 0.0001, "body text is the 32 px font at 18/32");
    gm48_ui_font("code", 2);
    gm48_check(abs(gm48_ui_text_scale() - 3) < 0.0001 && draw_get_font() == fnt_gm48, "the code is 48 px at scale 1, in the heading font");
    draw_set_font(-1);
}
