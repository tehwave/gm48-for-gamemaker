/// @description Move to the next scenario after the current one has been drawn.
frames += 1;
if (index == -1 || frames > 6) {
    index += 1;
    frames = 0;
    if (index >= array_length(scenarios)) {
        show_debug_message("GM48SHOTS PASS " + string(array_length(scenarios)) + " screens in " + game_save_id);
        game_end();
        exit;
    }
    scenarios[index].setup();
    room_goto(scenarios[index].room);
} else if (frames == 2) {
    scenarios[index].after();
}
