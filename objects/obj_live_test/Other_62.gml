/// @description Each client takes only its own replies.
// Keep the raw event of the last error reply, to show what each platform reports.
var _http_status = async_load[? "http_status"];
if (async_load[? "status"] < 0 || (is_real(_http_status) && _http_status >= 400)) last_http_error = json_encode(async_load);
host.http_event(async_load);
peer.http_event(async_load);
if (!is_undefined(restored)) restored.http_event(async_load);
