/// @description The example's main menu. Your game has its own; the only gm48 line in it
/// is the account item, whose text and action come from global.gm48.ui.
items = ["Leaderboard", "Achievements", "Multiplayer", "account", "Exit"];
selected = 0;
help = false;
if (is_struct(global.gm48.ui)) global.gm48.ui.on_close = undefined;
