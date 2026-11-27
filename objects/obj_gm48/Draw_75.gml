/// @description Draws the package's screens over the game's own GUI, in window pixels.
// Turn them off with gm48_config().ui.enabled = false to draw your own.
if (owns_client && is_struct(global.gm48.ui)) gm48_ui_draw(global.gm48.ui);
