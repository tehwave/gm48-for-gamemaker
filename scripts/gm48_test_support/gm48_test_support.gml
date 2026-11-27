/// Test helpers for gm48.net for GameMaker. Not part of the package.
/// Each suite is a function that throws "FAIL: <label>" through gm48_check.

/// @param {Bool} _condition
/// @param {String} _label
function gm48_check(_condition, _label) {
    if (!_condition) throw "FAIL: " + _label;
    global.gm48_test_count += 1;
}

/// Run every suite and return one line: "GM48TESTS PASS <count>" or the failure.
/// @param {Array<Function>} _suites
/// @return {String}
function gm48_run_suites(_suites) {
    global.gm48_test_count = 0;
    try {
        for (var _i = 0; _i < array_length(_suites); ++_i) {
            _suites[_i]();
        }
        return "GM48TESTS PASS " + string(global.gm48_test_count);
    } catch (_failure) {
        var _text = is_string(_failure) ? _failure : (is_struct(_failure) && variable_struct_exists(_failure, "message") ? _failure.message : string(_failure));
        return "GM48TESTS FAIL after " + string(global.gm48_test_count) + " checks: " + _text;
    }
}

function gm48_test_smoke() {
    gm48_check(1 + 1 == 2, "runner executes GML");
}
