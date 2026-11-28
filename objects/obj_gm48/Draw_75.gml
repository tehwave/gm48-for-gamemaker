/// @description Draws the package's screens over the game's own GUI, in window pixels.
// Set gm48_config().ui.draw = false to keep them working and draw your own, or ui.enabled = false for none.
if (owns_client && is_struct(global.gm48.ui) && global.gm48.ui.config.draw) gm48_ui_draw(global.gm48.ui);
