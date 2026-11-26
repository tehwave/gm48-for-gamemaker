/// @description On the capture frame, every object's Draw GUI lands on the application surface.
// Draw GUI Begin runs for all instances before any Draw GUI, so this catches the whole pass.
capturing = index >= 0 && index < array_length(scenarios) && frames == 5 && surface_exists(application_surface);
if (capturing) surface_set_target(application_surface);
