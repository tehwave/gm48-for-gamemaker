/// Checks for the relay frame codec, against byte fixtures built like gm48-game-relay's
/// src/protocol.js (encodeWelcome, encodePeerRecord, encodePeerLeave).

/// A buffer holding the given bytes; strings are written as their UTF-8 bytes.
function gm48_test_bytes(_parts) {
    var _buffer = buffer_create(64, buffer_grow, 1);
    for (var _i = 0; _i < array_length(_parts); ++_i) {
        var _part = _parts[_i];
        if (is_string(_part)) {
            buffer_write(_buffer, buffer_text, _part);
        } else {
            buffer_write(_buffer, buffer_u8, _part);
        }
    }
    return _buffer;
}

function gm48_test_byte(_buffer, _offset) {
    return buffer_peek(_buffer, _offset, buffer_u8);
}

function gm48_test_relay_protocol() {
    // Encoding a HELLO: type, the protocol version, then the ticket bytes.
    var _ticket = gm48_test_bytes(["abc"]);
    var _frame = gm48_relay_encode(GM48_RELAY_HELLO, GM48_RELAY_PROTOCOL, _ticket, 3);
    gm48_check(buffer_get_size(_frame) == 5, "a HELLO frame is two header bytes plus the payload");
    gm48_check(gm48_test_byte(_frame, 0) == 0x01 && gm48_test_byte(_frame, 1) == 0x01, "HELLO carries protocol version 1 in byte 1");
    gm48_check(gm48_test_byte(_frame, 2) == 0x61 && gm48_test_byte(_frame, 4) == 0x63, "the ticket follows the header");
    buffer_delete(_frame);
    buffer_delete(_ticket);

    // A frame without payload.
    _frame = gm48_relay_encode(GM48_RELAY_PING, 0, undefined, 0);
    gm48_check(buffer_get_size(_frame) == 2 && gm48_test_byte(_frame, 0) == 0x02, "a PING is two bytes");
    buffer_delete(_frame);

    // Oversize payloads are refused.
    var _big = buffer_create(2049, buffer_fixed, 1);
    gm48_check(is_undefined(gm48_relay_encode(GM48_RELAY_TO_PEER, 2, _big, 2049)), "a payload over 2048 bytes is refused");
    buffer_delete(_big);

    // Decoding the header.
    var _short = gm48_test_bytes([0x20]);
    gm48_check(is_undefined(gm48_relay_decode(_short, 1)), "a one-byte frame is refused");
    buffer_delete(_short);
    var _message = gm48_test_bytes([0x20, 0x02, 0xaa, 0xbb]);
    var _decoded = gm48_relay_decode(_message, 4);
    gm48_check(_decoded.type == GM48_RELAY_MSG && _decoded.peer == 2 && _decoded.payload_offset == 2 && _decoded.payload_size == 2, "a MSG decodes its type, sender and payload range");
    buffer_delete(_message);

    // WELCOME: version, topology, max, count, then peer records with slots.
    var _welcome = gm48_test_bytes([0x04, 0x00, 0x01, 0x00, 0x04, 0x01, 0x00, 0x00, 0x07, 0x00, 0x00, 0x00, 0x03, "Ada", 0x00]);
    var _size = buffer_tell(_welcome);
    var _room = gm48_relay_decode_welcome(_welcome, _size);
    gm48_check(_room.version == 1 && _room.topology == "host" && _room.max == 4, "WELCOME decodes the room");
    gm48_check(array_length(_room.peers) == 1, "WELCOME lists its peers");
    var _peer = _room.peers[0];
    gm48_check(_peer.slot == 0 && _peer.role == "host" && _peer.user_id == 7 && _peer.name == "Ada" && _peer.avatar == "", "a peer record decodes slot, role, user, name and avatar");
    gm48_check(is_undefined(gm48_relay_decode_welcome(_welcome, _size - 1)), "a truncated WELCOME is refused");
    buffer_delete(_welcome);

    // A mesh room with two peers and an avatar.
    var _mesh = gm48_test_bytes([0x04, 0x01, 0x01, 0x01, 0x10, 0x02,
        0x00, 0x00, 0x07, 0x00, 0x00, 0x00, 0x03, "Ada", 0x01, "a",
        0x01, 0x01, 0x09, 0x01, 0x00, 0x00, 0x02, "Bo", 0x00]);
    _room = gm48_relay_decode_welcome(_mesh, buffer_tell(_mesh));
    gm48_check(_room.topology == "mesh" && _room.max == 16 && array_length(_room.peers) == 2, "a mesh WELCOME decodes both peers");
    gm48_check(_room.peers[0].avatar == "a" && _room.peers[1].user_id == 265 && _room.peers[1].role == "peer", "user IDs are little-endian u32");
    buffer_delete(_mesh);

    // PEER_JOIN carries a record without its slot; the slot is the header's peer byte.
    var _join = gm48_test_bytes([0x01, 0x09, 0x00, 0x00, 0x00, 0x02, "Bo", 0x00]);
    _peer = gm48_relay_decode_peer(_join, 0, buffer_tell(_join), false, 3);
    gm48_check(_peer.slot == 3 && _peer.role == "peer" && _peer.user_id == 9 && _peer.name == "Bo", "a PEER_JOIN record takes its slot from the header");
    gm48_check(is_undefined(gm48_relay_decode_peer(_join, 0, 4, false, 3)), "a truncated peer record is refused");
    buffer_delete(_join);

    // Reasons and close codes.
    gm48_check(gm48_relay_leave_reason(0) == "closed" && gm48_relay_leave_reason(1) == "timed_out" && gm48_relay_leave_reason(2) == "replaced" && gm48_relay_leave_reason(3) == "kicked" && gm48_relay_leave_reason(9) == "unknown", "leave reasons");
    gm48_check(gm48_relay_close_message(4007) == "The host left the match.", "4007 says the host left");
    gm48_check(gm48_relay_close_message(4010) == "The host removed you from the match.", "4010 says the player was removed");
    gm48_check(gm48_relay_close_message(4001) == "Could not join the match.", "4001 says joining failed");
    gm48_check(gm48_relay_close_message(1000) == "" && gm48_relay_close_message(4009) == "", "normal and replaced closes say nothing");
    gm48_check(gm48_relay_close_message(4012) == "The connection to the match was lost.", "other codes say the connection was lost");
}
