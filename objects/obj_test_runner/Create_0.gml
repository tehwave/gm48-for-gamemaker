/// @description Runs every test suite once, prints one result line, then quits.
// An uncaught runtime error would open GameMaker's error dialog and wait forever.
exception_unhandled_handler(function(_exception) {
    show_debug_message("GM48TESTS FAIL unhandled: " + string(_exception.longMessage));
    game_end();
    return 0;
});
show_debug_message(gm48_run_suites([
    gm48_test_smoke,
    gm48_test_util,
    gm48_test_core,
    gm48_test_leaderboards,
    gm48_test_leaderboards_every_step,
    gm48_test_achievements,
    gm48_test_catalog,
    gm48_test_held,
    gm48_test_ui,
    gm48_test_ui_every_step,
    gm48_test_ui_draw,
    gm48_test_ui_review,
    gm48_test_ui_open_page,
    gm48_test_ui_notice,
    gm48_test_polish,
    gm48_test_relay_protocol,
    gm48_test_relay,
    gm48_test_multiplayer,
    gm48_test_multiplayer_match,
    gm48_test_settings,
    gm48_test_events,
    gm48_test_problems,
    gm48_test_api,
    gm48_test_api_multiplayer,
    gm48_test_api_multiplayer_safe,
    gm48_test_review,
]));
game_end();
