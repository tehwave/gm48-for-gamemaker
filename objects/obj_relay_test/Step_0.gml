/// @description Drives both connections and decides the result.
host.step();
peer.step();

var _events = host.poll();
for (var _i = 0; _i < array_length(_events); ++_i) {
    var _event = _events[_i];
    if (_event.type == "welcome") peer.connect(tickets.url, tickets.peer);
    if (_event.type == "join" && _event.peer.slot == 1) host_saw_join = true;
    if (_event.type == "message" && _event.slot == 1 && buffer_peek(_event.buffer, 0, buffer_u8) == 0xaa && host_saw_join) {
        show_debug_message("GM48RELAY PASS host " + string(host.slot) + " heard peer " + string(_event.slot));
        host.close();
        peer.close();
        game_end();
        exit;
    }
    if (_event.type == "closed") show_debug_message("[relay-test] host closed: " + _event.message);
}

_events = peer.poll();
for (var _i = 0; _i < array_length(_events); ++_i) {
    var _event = _events[_i];
    if (_event.type == "welcome") {
        var _payload = buffer_create(1, buffer_fixed, 1);
        buffer_poke(_payload, 0, buffer_u8, 0xaa);
        peer.send_to_host(_payload, 1);
        buffer_delete(_payload);
    }
    if (_event.type == "closed") show_debug_message("[relay-test] peer closed: " + _event.message);
}

if (current_time > deadline) {
    show_debug_message("GM48RELAY FAIL host=" + host.state + " peer=" + peer.state);
    game_end();
}
