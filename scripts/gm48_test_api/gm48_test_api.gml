function gm48_test_api() {
    var _saved = variable_global_exists("gm48") ? global.gm48 : undefined;
    global.gm48 = gm48_test_client_with_catalog({ leaderboards: false, achievements: true, multiplayer: false });
    global.gm48._log = function(_line) {};
    gm48_check(gm48_award("First Flight") && array_length(global.gm48.achievements.held()) == 1, "gm48_award awards by name");
    gm48_check(!gm48_submit_score("Fastest run", 10) && global.gm48.problems[array_length(global.gm48.problems) - 1].key == "module:leaderboards", "a module that is off is said, not a crash");
    gm48_check(!gm48_signed_in() && is_undefined(gm48_player()) && gm48_account_label() == "Sign in to gm48", "signed-out state");
    gm48_check(!gm48_wants_input(), "no panel, no input wanted");
    gm48_check(gm48_show_leaderboard("Fastest run") == false, "a leaderboard needs the leaderboards module");
    global.gm48 = undefined;
    gm48_check(!gm48_wants_input() && !instance_exists(obj_gm48), "gm48_wants_input never creates the client");
    var _first = gm48_client();
    gm48_check(instance_number(obj_gm48) == 1 && is_struct(_first), "the first call creates obj_gm48");
    with (obj_gm48) instance_destroy();
    gm48_check(is_undefined(global.gm48), "destroying obj_gm48 ends the client");
    gm48_client();
    gm48_check(instance_number(obj_gm48) == 1 && is_struct(global.gm48), "a destroyed obj_gm48 comes back on the next call");
    with (obj_gm48) instance_destroy();
    global.gm48 = _saved;
}
