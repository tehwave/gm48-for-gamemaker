/// The gm48 game relay's wire protocol, version 1. Multiplayer uses this; you do not need to.
///
/// Every WebSocket message is one binary frame: byte 0 is the type, byte 1 is a slot (or the
/// protocol version in HELLO), then up to 2048 payload bytes. Integers are little-endian and
/// strings carry a one-byte length. The relay's src/protocol.js is the source of truth.

#macro GM48_RELAY_HELLO 0x01
#macro GM48_RELAY_PING 0x02
#macro GM48_RELAY_PONG 0x03
#macro GM48_RELAY_WELCOME 0x04
#macro GM48_RELAY_PEER_JOIN 0x05
#macro GM48_RELAY_PEER_LEAVE 0x06
#macro GM48_RELAY_TO_HOST 0x10
#macro GM48_RELAY_TO_PEER 0x11
#macro GM48_RELAY_TO_ALL 0x12
#macro GM48_RELAY_KICK 0x14
#macro GM48_RELAY_MSG 0x20
#macro GM48_RELAY_PROTOCOL 1
#macro GM48_RELAY_MAX_PAYLOAD 2048

/// Build a frame in a new buffer the caller deletes, or undefined when the payload is too big.
/// @param {Real} _type
/// @param {Real} _peer
/// @param {Id.Buffer|Undefined} _payload
/// @param {Real} _size Payload bytes to copy.
function gm48_relay_encode(_type, _peer, _payload, _size) {
    if (_size > GM48_RELAY_MAX_PAYLOAD) return undefined;
    var _frame = buffer_create(2 + _size, buffer_fixed, 1);
    buffer_write(_frame, buffer_u8, _type);
    buffer_write(_frame, buffer_u8, _peer);
    if (_size > 0) buffer_copy(_payload, 0, _size, _frame, 2);
    return _frame;
}

/// Read a frame's header. Sizes come from the async event, never buffer_get_size, because
/// GameMaker's incoming buffers can be larger than the message.
/// @param {Id.Buffer} _buffer
/// @param {Real} _size
function gm48_relay_decode(_buffer, _size) {
    if (_size < 2) return undefined;
    return {
        type: buffer_peek(_buffer, 0, buffer_u8),
        peer: buffer_peek(_buffer, 1, buffer_u8),
        payload_offset: 2,
        payload_size: _size - 2,
    };
}

/// Decode a WELCOME frame's payload: the room and everyone in it, you included.
/// @param {Id.Buffer} _buffer The whole frame.
/// @param {Real} _size
function gm48_relay_decode_welcome(_buffer, _size) {
    if (_size < 6) return undefined;
    var _count = buffer_peek(_buffer, 5, buffer_u8);
    var _room = {
        version: buffer_peek(_buffer, 2, buffer_u8),
        topology: buffer_peek(_buffer, 3, buffer_u8) == 1 ? "mesh" : "host",
        max: buffer_peek(_buffer, 4, buffer_u8),
        peers: [],
    };
    var _offset = 6;
    for (var _i = 0; _i < _count; ++_i) {
        var _peer = gm48_relay_decode_peer(_buffer, _offset, _size, true, 0);
        if (is_undefined(_peer)) return undefined;
        _offset = _peer._end;
        variable_struct_remove(_peer, "_end");
        array_push(_room.peers, _peer);
    }
    return _room;
}

/// Decode one peer record. WELCOME records start with their slot; a PEER_JOIN record does
/// not, and its slot is the frame header's peer byte. Returns undefined when truncated.
/// @param {Id.Buffer} _buffer
/// @param {Real} _offset
/// @param {Real} _size
/// @param {Bool} _with_slot
/// @param {Real} _slot
function gm48_relay_decode_peer(_buffer, _offset, _size, _with_slot, _slot) {
    var _at = _offset;
    if (_with_slot) {
        if (_at + 1 > _size) return undefined;
        _slot = buffer_peek(_buffer, _at, buffer_u8);
        _at += 1;
    }
    if (_at + 6 > _size) return undefined;
    var _role = buffer_peek(_buffer, _at, buffer_u8) == 0 ? "host" : "peer";
    var _user_id = buffer_peek(_buffer, _at + 1, buffer_u32);
    var _name_length = buffer_peek(_buffer, _at + 5, buffer_u8);
    _at += 6;
    if (_at + _name_length + 1 > _size) return undefined;
    var _name = gm48_relay_read_string(_buffer, _at, _name_length);
    _at += _name_length;
    var _avatar_length = buffer_peek(_buffer, _at, buffer_u8);
    _at += 1;
    if (_at + _avatar_length > _size) return undefined;
    var _avatar = gm48_relay_read_string(_buffer, _at, _avatar_length);
    _at += _avatar_length;
    return { slot: _slot, role: _role, user_id: _user_id, name: _name, avatar: _avatar, _end: _at };
}

/// Read a UTF-8 string of a known byte length.
function gm48_relay_read_string(_buffer, _offset, _length) {
    if (_length <= 0) return "";
    var _copy = buffer_create(_length + 1, buffer_fixed, 1);
    buffer_copy(_buffer, _offset, _length, _copy, 0);
    buffer_poke(_copy, _length, buffer_u8, 0);
    var _text = buffer_peek(_copy, 0, buffer_string);
    buffer_delete(_copy);
    return _text;
}

/// Why a peer left, from PEER_LEAVE's payload byte.
/// @param {Real} _byte
function gm48_relay_leave_reason(_byte) {
    switch (_byte) {
        case 0: return "closed";
        case 1: return "timed_out";
        case 2: return "replaced";
        case 3: return "kicked";
    }
    return "unknown";
}

/// A sentence for the player when the relay closes the connection, or "" when there is
/// nothing to say (a normal close, or a newer connection replacing this one).
/// @param {Real} _code
function gm48_relay_close_message(_code) {
    switch (_code) {
        case 1000:
        case 4009:
            return "";
        case 4001:
        case 4002:
        case 4003:
        case 4005:
            return "Could not join the match.";
        case 4007:
            return "The host left the match.";
        case 4008:
            return "The connection was quiet too long.";
        case 4010:
            return "The host removed you from the match.";
    }
    return "The connection to the match was lost.";
}
