/// Small helpers used by gm48.net for GameMaker. You do not need to call these.

/// URL-encode the UTF-8 bytes of a string, for form bodies and query strings.
/// @param {String} _text
/// @return {String}
function gm48_url_encode(_text) {
    var _hex = "0123456789ABCDEF", _result = "";
    var _length = string_byte_length(_text);
    for (var _i = 1; _i <= _length; ++_i) {
        var _byte = string_byte_at(_text, _i);
        if ((_byte >= 65 && _byte <= 90) || (_byte >= 97 && _byte <= 122)
            || (_byte >= 48 && _byte <= 57) || _byte == 45 || _byte == 46 || _byte == 95 || _byte == 126) {
            _result += chr(_byte);
        } else {
            _result += "%" + string_char_at(_hex, (_byte div 16) + 1) + string_char_at(_hex, (_byte mod 16) + 1);
        }
    }
    return _result;
}

/// Build an application/x-www-form-urlencoded body from a struct.
/// @param {Struct} _fields
/// @return {String}
function gm48_form(_fields) {
    var _names = variable_struct_get_names(_fields);
    var _body = "";
    for (var _i = 0; _i < array_length(_names); ++_i) {
        if (_i > 0) _body += "&";
        _body += gm48_url_encode(_names[_i]) + "=" + gm48_url_encode(string(_fields[$ _names[_i]]));
    }
    return _body;
}

/// Parse JSON text, or return undefined when it is not JSON (an HTML error page, say).
/// @param {String} _text
function gm48_json(_text) {
    if (!is_string(_text) || _text == "") return undefined;
    try {
        return json_parse(_text);
    } catch (_exception) {
        return undefined;
    }
}

/// Whether a value looks like a UUID, such as an achievement ID.
/// @param {Any} _value
/// @return {Bool}
function gm48_uuid(_value) {
    if (!is_string(_value) || string_length(_value) != 36) return false;
    for (var _i = 1; _i <= 36; ++_i) {
        var _char = string_lower(string_char_at(_value, _i));
        if (_i == 9 || _i == 14 || _i == 19 || _i == 24) {
            if (_char != "-") return false;
        } else if (string_pos(_char, "0123456789abcdef") == 0) {
            return false;
        }
    }
    return true;
}

/// The current time as Unix seconds (UTC), for token expiry that survives restarts.
/// @return {Real}
function gm48_now() {
    var _zone = date_get_timezone();
    date_set_timezone(timezone_utc);
    var _seconds = floor((date_current_datetime() - date_create_datetime(1970, 1, 1, 0, 0, 0)) * 86400);
    date_set_timezone(_zone);
    return _seconds;
}

/// A score as a number, for comparing held scores: numbers as they are, and times such
/// as "01:23", "1:02:03" or "00:59.250" as seconds. A plain number may start with + or -.
/// Anything else is undefined.
/// @param {Real|String} _value
/// @return {Real|Undefined}
function gm48_score_number(_value) {
    if (is_real(_value) || is_int64(_value)) return real(_value);
    if (!is_string(_value)) return undefined;
    var _text = string_trim(_value);
    // A plain number may carry one sign, as gm48.net accepts; a time may not.
    var _sign = 1;
    var _first = string_char_at(_text, 1);
    if ((_first == "-" || _first == "+") && string_pos(":", _text) == 0) {
        _sign = _first == "-" ? -1 : 1;
        _text = string_delete(_text, 1, 1);
    }
    var _parts = string_split(_text, ":");
    var _count = array_length(_parts);
    if (_count < 1 || _count > 3) return undefined;
    var _total = 0;
    for (var _i = 0; _i < _count; ++_i) {
        var _part = _parts[_i];
        if (string_digits(_part) == "" || string_length(string_digits(_part)) + (string_pos(".", _part) > 0 ? 1 : 0) != string_length(_part)) return undefined;
        if (_i < _count - 1 && string_pos(".", _part) > 0) return undefined;
        _total = _total * 60 + real(_part);
    }
    return _sign * _total;
}

/// Read a field from a struct, or a fallback when it is missing.
function gm48_field(_struct, _name, _fallback = undefined) {
    return (is_struct(_struct) && variable_struct_exists(_struct, _name)) ? _struct[$ _name] : _fallback;
}

/// Whether a build runs in a web browser: the HTML5 export, GX.games or Opera GX. Browser
/// builds keep tokens in memory only, because every hosted game shares one web address.
/// @param {Real} _os_browser os_browser
/// @param {Real} _os_type os_type
/// @return {Bool}
function gm48_is_browser_platform(_os_browser, _os_type) {
    return _os_browser != browser_not_a_browser || _os_type == os_gxgames || _os_type == os_operagx;
}

/// A name as it is compared: lower case, trimmed, every run of whitespace one space. Names on
/// gm48.net match this way, so "fastest  RUN" finds "Fastest run".
/// @param {Any} _text
/// @return {String}
function gm48_name_key(_text) {
    var _out = "", _space = false;
    var _source = string_lower(string(_text));
    for (var _i = 1; _i <= string_length(_source); ++_i) {
        var _char = string_char_at(_source, _i);
        if (ord(_char) <= 32 || ord(_char) == 160) {
            _space = _out != "";
        } else {
            if (_space) _out += " ";
            _space = false;
            _out += _char;
        }
    }
    return _out;
}

/// Whether a string is one or more digits, such as a leaderboard ID typed as text.
/// @param {String} _text
/// @return {Bool}
function gm48_digits(_text) {
    if (!is_string(_text) || _text == "" || string_length(_text) > 15) return false;
    for (var _i = 1; _i <= string_length(_text); ++_i) {
        if (string_pos(string_char_at(_text, _i), "0123456789") == 0) return false;
    }
    return true;
}
