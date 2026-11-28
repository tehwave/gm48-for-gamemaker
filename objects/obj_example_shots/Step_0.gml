/// @description Move to the next scenario after the current one has been drawn.
frames += 1;
// Browser builds can't save screenshots, so each screen stays up for 4 seconds to look at.
var _hold = gm48_is_browser_platform(os_browser, os_type) ? 240 : 6;
if (index == -1 || frames > _hold) {
    index += 1;
    frames = 0;
    if (index >= array_length(scenarios) && gm48_is_browser_platform(os_browser, os_type)) index = 11; // loop the size scenarios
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
