/// @description Drops queued requests when the controller goes away.
if (owns_client) {
    global.gm48.dispose();
    global.gm48 = undefined;
}
