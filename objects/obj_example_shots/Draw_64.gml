/// @description The package's screens. obj_gm48 draws them in a real game; here global.gm48
/// was made by hand, so this object draws them over the room.
if (is_struct(global.gm48.ui)) {
    global.gm48.ui.step();
    gm48_ui_draw(global.gm48.ui);
}
