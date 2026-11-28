/// gm48's colours, fonts and pictures for the package's screens, from gm48.net's DESIGN.md.
/// Copy these with gm48_ui_draw if you build your own screens in gm48's style.

#macro GM48_UI_CANVAS make_colour_rgb(28, 28, 28)       // #1c1c1c
#macro GM48_UI_PANEL make_colour_rgb(33, 33, 33)        // #212121
#macro GM48_UI_STRIP make_colour_rgb(42, 42, 42)        // #2a2a2a
#macro GM48_UI_STRIPE make_colour_rgb(38, 38, 38)       // #262626
#macro GM48_UI_HOVER make_colour_rgb(51, 51, 51)        // #333333
#macro GM48_UI_RAISED make_colour_rgb(58, 58, 58)       // #3a3a3a
#macro GM48_UI_HAIRLINE make_colour_rgb(68, 68, 68)     // #444444
#macro GM48_UI_CONTROL_EDGE make_colour_rgb(119, 119, 119) // #777777
#macro GM48_UI_TEXT make_colour_rgb(243, 243, 243)      // #f3f3f3
#macro GM48_UI_MUTED make_colour_rgb(189, 189, 189)     // #bdbdbd
#macro GM48_UI_FAINT make_colour_rgb(136, 136, 136)     // #888888
#macro GM48_UI_PRIMARY make_colour_rgb(110, 166, 57)    // #6ea639
#macro GM48_UI_ON_PRIMARY c_black
#macro GM48_UI_SECONDARY make_colour_rgb(140, 210, 72)  // #8cd248
#macro GM48_UI_YOU make_colour_rgb(47, 58, 36)          // #2f3a24
#macro GM48_UI_GOLD make_colour_rgb(212, 175, 55)       // #d4af37
#macro GM48_UI_SILVER make_colour_rgb(172, 172, 172)    // #acacac
#macro GM48_UI_BRONZE make_colour_rgb(205, 127, 50)     // #cd7f32
#macro GM48_UI_DIM make_colour_rgb(11, 10, 24)          // #0b0a18, at 70% behind panels

/// Set one of the screens' text styles at the current scale: "heading" (30 px), "title"
/// (21), "body" (18), "small" (15), "label" (12, for capitals), "key" (13) or "code" (48).
/// Text uses two SDF font assets made from Montserrat (fnt_gm48 and fnt_gm48_body), drawn
/// scaled from one texture, so it stays sharp at any size and works in browser builds.
/// Draw and measure with gm48_ui_text, gm48_ui_text_ext, gm48_ui_width and
/// gm48_ui_height_ext, which apply the scale.
/// @param {String} _kind
/// @param {Real} _scale the screens' scale from gm48_ui_layout
function gm48_ui_font(_kind, _scale) {
    static _sizes = { heading: [30, true], title: [21, true], body: [18, false], small: [15, false], label: [12, true], key: [13, true], code: [48, true] };
    var _size = _sizes[$ _kind];
    draw_set_font(_size[1] ? fnt_gm48 : fnt_gm48_body);
    global.__gm48_text_scale = _size[0] * _scale / GM48_UI_FONT_SIZE;
}

#macro GM48_UI_FONT_SIZE 32 // the pixel size the SDF fonts were made at (tools/make_sdf_font.py)

/// The scale the current text style draws at.
function gm48_ui_text_scale() {
    return variable_global_exists("__gm48_text_scale") ? global.__gm48_text_scale : 1;
}

/// The width of a string in the current text style, in screen pixels.
/// @param {String} _text
function gm48_ui_width(_text) {
    return string_width(_text) * gm48_ui_text_scale();
}

/// The height of wrapped text in the current text style, in screen pixels.
/// @param {String} _text
/// @param {Real} _sep line spacing in screen pixels
/// @param {Real} _w wrap width in screen pixels
function gm48_ui_height_ext(_text, _sep, _w) {
    var _k = gm48_ui_text_scale();
    return string_height_ext(_text, _sep / _k, _w / _k) * _k;
}

/// Wrapped text in the current text style. Colour and alignment are the current ones.
/// @param {Real} _x
/// @param {Real} _y
/// @param {String} _text
/// @param {Real} _sep line spacing in screen pixels
/// @param {Real} _w wrap width in screen pixels
function gm48_ui_text_ext(_x, _y, _text, _sep, _w) {
    var _k = gm48_ui_text_scale();
    draw_text_ext_transformed(_x, _y, _text, _sep / _k, _w / _k, _k, _k, 0);
}

/// A new best counting up to its value, or the value itself when nothing counts.
/// With reduced motion the new value shows at once.
/// @param {Struct.GM48UI} _ui
/// @param {String} _value the player's best as the board shows it
function gm48_ui_best_value(_ui, _value) {
    var _flash = _ui.best_flash;
    if (!is_struct(_flash) || _flash.id != _ui.board_id) return string(_value);
    var _from = gm48_score_number(_flash.from), _to = gm48_score_number(_flash.to);
    if (is_undefined(_from) || is_undefined(_to) || !is_real(_flash.to)) return string(_value);
    if (!_ui.motion()) return string(_flash.to);
    return string(round(lerp(_from, _to, gm48_ui_ease_out(_ui.progress(_flash.born, 600)))));
}

/// The gm48 logo (white GM, green 48) and icon, from the included files. -1 when missing.
/// @return {Struct} { logo, icon }
function gm48_ui_sprites() {
    static _sprites = undefined;
    if (is_undefined(_sprites)) {
        _sprites = {
            logo: file_exists("gm48-logo-navbar.png") ? sprite_add("gm48-logo-navbar.png", 1, false, false, 0, 0) : -1,
            icon: file_exists("gm48-icon-256x256.png") ? sprite_add("gm48-icon-256x256.png", 1, false, false, 0, 0) : -1,
        };
    }
    return _sprites;
}

/// An achievement icon by URL, loading it the first time it is asked for. -1 means draw
/// the plain square instead: still loading, no URL, or it could not load (browser builds
/// may refuse pictures from another address). A failed icon is not asked for again.
/// @param {Struct.GM48UI} _ui
/// @param {String} _url
/// @return {Asset.GMSprite|Real}
function gm48_ui_icon(_ui, _url) {
    if (!is_string(_url) || _url == "") return -1;
    if (!variable_struct_exists(_ui.icons, _url)) {
        _ui.icons[$ _url] = sprite_add(_url, 1, false, false, 0, 0);
    }
    var _sprite = _ui.icons[$ _url];
    if (!(is_real(_sprite) || is_handle(_sprite)) || _sprite < 0 || !sprite_exists(_sprite) || sprite_get_width(_sprite) <= 1) return -1;
    return _sprite;
}

/// 1st, 2nd, 3rd, 4th, 11th, 21st...
/// @param {Real} _n
/// @return {String}
function gm48_ui_ordinal(_n) {
    var _tens = _n mod 100;
    if (_tens >= 11 && _tens <= 13) return string(_n) + "th";
    switch (_n mod 10) {
        case 1: return string(_n) + "st";
        case 2: return string(_n) + "nd";
        case 3: return string(_n) + "rd";
    }
    return string(_n) + "th";
}

/// The key or button to show for an action, for the device the player used last.
/// @param {Struct.GM48UI} _ui
/// @param {String} _action "confirm", "back", "sign_in", "page_prev" or "page_next"
/// @return {String}
function gm48_ui_key_label(_ui, _action) {
    if (_ui.device == "gamepad") {
        switch (_action) {
            case "confirm": return "A";
            case "back": return "B";
            case "sign_in": return "View";
            case "page_prev": return "LB";
            case "page_next": return "RB";
        }
        return "";
    }
    switch (_action) {
        case "confirm": return "Enter";
        case "back": return "Esc";
        case "page_prev": return "<";
        case "page_next": return ">";
        case "sign_in":
            var _key = _ui.config.sign_in_key;
            if (_key >= vk_f1 && _key <= vk_f12) return "F" + string(_key - vk_f1 + 1);
            if (_key == vk_tab) return "Tab";
            return string_upper(chr(_key));
    }
    return "";
}

/// The sign-in key gm48_config starts with: F1, or F2 in browser builds, where F1 opens the
/// browser's help page instead of reaching the game.
/// @param {Real} [_os_browser] os_browser
/// @return {Real} a virtual key
function gm48_ui_default_sign_in_key(_os_browser = os_browser) {
    return _os_browser == browser_not_a_browser ? vk_f1 : vk_f2;
}

/// A sign-in code in capitals, grouped in fours: "BCDF-GHJK".
/// @param {String} _code
function gm48_ui_format_code(_code) {
    var _plain = string_upper(string_replace_all(_code, "-", ""));
    return string_length(_plain) > 4 ? string_copy(_plain, 1, 4) + "-" + string_delete(_plain, 1, 4) : _plain;
}
