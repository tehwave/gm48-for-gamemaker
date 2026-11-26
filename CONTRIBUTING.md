# Contributing

Bug reports are welcome as GitHub issues. Say which build you saw it in (Windows, macOS, Linux, HTML5) and what `global.gm48.message` said.

For changes:

1. Add or change a check in the matching `scripts/gm48_test_*` suite first, and watch `tools/test.sh` fail.
2. Make the change, then run `tools/test.sh` until it prints `GM48TESTS PASS`.
3. For relay changes, also run `tools/relay-test.sh` against a local gm48-game-relay checkout.
4. For example screens, run `tools/shots.sh` and look at every screenshot.
5. Add resources with `tools/gmres.py` so the project file stays valid without the IDE.

Never commit a filled-in `gm48_config` or `example_config`. `tools/package.py` refuses to package one.
