/// @description Host or join a match, then move a square around together.
// The host is the authority: peers send their input, the host moves everyone and sends
// every position back. That keeps the example short; your game can choose differently.
typing = false;
code = "";
players = {};       // slot (as a string) => { x, y }
send_timer = 0;
notice = "";
