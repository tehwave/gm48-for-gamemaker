/// Checks for the event hub: on(), off() and the events the package emits.
function gm48_test_events() {
    var _client = gm48_test_ui_client();
    var _seen = [];
    var _a = _client.on(GM48_EVENT_EARNED, method({ seen: _seen }, function(_e) { array_push(seen, "a:" + _e.name); }));
    var _b = _client.on(GM48_EVENT_EARNED, method({ seen: _seen }, function(_e) { array_push(seen, "b:" + _e.name); }));
    _client.achievements.award("aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee");
    gm48_check(array_length(_seen) == 2 && _seen[0] == "a:First Flight", "two listeners both hear an award, in order, with its name");
    gm48_check(_a != _b && _client.off(_a) && !_client.off(_a), "off removes a listener once");
    var _kinds = [];
    var _all = [GM48_EVENT_SIGNED_IN, GM48_EVENT_SIGNED_OUT, GM48_EVENT_CATALOG, GM48_EVENT_OPENED, GM48_EVENT_CLOSED];
    for (var _i = 0; _i < array_length(_all); ++_i) _client.on(_all[_i], method({ kinds: _kinds }, function(_e) { array_push(kinds, _e.type); }));
    _client.ui.show_leaderboard(3);
    gm48_test_reply(_client, 200, gm48_test_page_reply(1, 1, 3, undefined, 1, 3));
    _client.ui.close("menu");
    gm48_test_sign_in(_client);
    gm48_test_reply(_client, 200, { data: [] }); // the achievements check that sign-in queues
    _client.sign_out();
    _client.load_catalog();
    gm48_test_reply(_client, 200, gm48_test_catalog_reply());
    gm48_check(array_equals(_kinds, [GM48_EVENT_OPENED, GM48_EVENT_CLOSED, GM48_EVENT_SIGNED_IN, GM48_EVENT_SIGNED_OUT, GM48_EVENT_CATALOG]), "panels, sign-in, sign-out and the catalog are events (got " + string(_kinds) + ")");
    _client.dispose();

    // The first signed-out score on a board is held too, and its event has the board's name.
    _client = gm48_test_ui_client();
    var _scores = [];
    _client.on(GM48_EVENT_SCORED, method({ scores: _scores }, function(_e) { array_push(scores, _e); }));
    _client.leaderboards.submit(3, "01:23");
    gm48_check(array_length(_scores) == 1 && _scores[0].type == GM48_EVENT_SCORED && is_string(_scores[0].name) && _scores[0].name != "" && _scores[0].held, "the first held score's event has the board's name");
    _client.dispose();
}
