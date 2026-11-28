/// @description Creates global.gm48 once. The first gm48_ call creates obj_gm48 for you.
// The object is persistent, so the same instance survives room changes. A second copy
// (placed in another room by accident) removes itself instead of signing the player out.
owns_client = false;
depth = -16000; // the package's screens draw after (over) the game's own GUI
if (variable_global_exists("gm48") && is_struct(global.gm48)) {
    instance_destroy();
    exit;
}
global.gm48 = new GM48(gm48_settings());
global.gm48.start();
owns_client = true;
