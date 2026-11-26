/// @description Save the application surface, GUI included, then draw normally again.
if (variable_instance_exists(id, "capturing") && capturing) {
    surface_reset_target();
    surface_save(application_surface, game_save_id + "gm48-shot-" + scenarios[index].name + ".png");
    capturing = false;
}
