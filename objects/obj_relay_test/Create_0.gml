/// @description Live relay check: a host and a peer in one runner, through a real relay.
exception_unhandled_handler(function(_exception) {
    show_debug_message("GM48RELAY FAIL unhandled: " + string(_exception.longMessage));
    game_end();
    return 0;
});
tickets = gm48_relay_test_tickets();
host = new GM48Relay();
peer = new GM48Relay();
host_saw_join = false;
deadline = current_time + 20000;
if (tickets.url == "") {
    show_debug_message("GM48RELAY FAIL no tickets: run tools/relay-test.sh");
    game_end();
    exit;
}
host.connect(tickets.url, tickets.host);
