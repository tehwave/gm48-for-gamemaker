/// Settings for the live check. tools/live-test.sh replaces this file in its temp copy with a
/// local gm48.net and freshly created test records; the repo copy stays empty.
function gm48_live_config() {
    return { base_url: "", game_id: 0, client_id: "", leaderboard_id: 0, achievement_uuid: "", host_name: "" };
}
