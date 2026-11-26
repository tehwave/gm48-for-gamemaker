/// @description The check's state on screen, for browser builds whose console is noisy.
draw_set_colour(c_white);
draw_set_halign(fa_left);
draw_set_valign(fa_top);
draw_text(24, 24, "gm48 live check: " + step);
draw_text(24, 52, "host: " + host.phase + " | " + host.message + " " + host.last_error);
draw_text(24, 80, "peer: " + peer.phase + " | " + peer.message + " " + peer.last_error);
for (var _i = 0; _i < array_length(results); ++_i) draw_text(24, 120 + _i * 26, "ok " + results[_i]);
if (last_http_error != "") draw_text_ext(24, 440, "last error reply: " + string_copy(last_http_error, 1, 600), 22, 1200);
