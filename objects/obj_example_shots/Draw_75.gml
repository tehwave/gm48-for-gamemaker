/// @description Draw the package's screens over the room, then save the window's back buffer.
// obj_gm48 draws them in a real game; here global.gm48 was made by hand.
if (is_struct(global.gm48.ui)) {
    global.gm48.ui.step();
    gm48_ui_draw(global.gm48.ui);
}
if (index >= 0 && index < array_length(scenarios) && frames == 5) {
    show_debug_message("[gm48shots-view] " + scenarios[index].name + " win " + string(window_get_width()) + "x" + string(window_get_height()) + " gui " + string(display_get_gui_width()) + "x" + string(display_get_gui_height()) + " app " + string(application_get_position()) + " view " + string(global.gm48.ui._view));
    screen_save(game_save_id + "gm48-shot-" + scenarios[index].name + ".png");
}
