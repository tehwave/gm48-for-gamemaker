/// Checks for the small helpers in gm48_util.
function gm48_test_util() {
    gm48_check(gm48_url_encode("a+b&= /~") == "a%2Bb%26%3D%20%2F~", "form encoding escapes reserved characters");
    gm48_check(gm48_url_encode("me leaderboards") == "me%20leaderboards", "spaces become %20");
    gm48_check(gm48_url_encode("æ") == "%C3%A6", "UTF-8 bytes are encoded one by one");

    var _form = gm48_form({ client_id: "abc 1", scope: "me" });
    gm48_check(string_pos("client_id=abc%201", _form) > 0 && string_pos("scope=me", _form) > 0 && string_pos("&", _form) > 0, "form joins encoded pairs");

    gm48_check(is_undefined(gm48_json("<html>error</html>")), "non-JSON text gives undefined");
    gm48_check(gm48_json("{\"a\":1}").a == 1, "JSON text gives a struct");

    gm48_check(gm48_uuid("aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee") && !gm48_uuid("not-a-uuid"), "UUID validation");

    var _now = gm48_now();
    gm48_check(_now > 1700000000 && _now < 4102444800, "gm48_now is Unix seconds");
}
