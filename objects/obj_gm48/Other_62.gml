/// @description Async HTTP: hands gm48.net replies to the client.
// GameMaker owns async_load. Read it here; never destroy or keep the map.
if (owns_client) global.gm48.http_event(async_load);
