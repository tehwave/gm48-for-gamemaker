/// @description Creates global.gm48 once. Put obj_gm48 first in your first room.
// The object is persistent, so the same instance survives room changes. A second copy
// (placed in another room by accident) removes itself instead of signing the player out.
owns_client = false;
if (variable_global_exists("gm48") && is_struct(global.gm48)) {
    instance_destroy();
    exit;
}
global.gm48 = new GM48(gm48_config());
global.gm48.start();
owns_client = true;
