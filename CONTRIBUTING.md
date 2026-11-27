# Contributing

Bug reports are welcome as GitHub issues. Say which build you saw it in (Windows, macOS, Linux, HTML5) and what `global.gm48.message` said.

For changes:

1. Add or change a check in the matching `scripts/gm48_test_*` suite first, and watch `tools/test.sh` fail.
2. Make the change, then run `tools/test.sh` until it prints `GM48TESTS PASS`.
3. For relay changes, also run `tools/relay-test.sh` against a local gm48-game-relay checkout.
4. For example screens, run `tools/shots.sh` and look at every screenshot.
5. Add resources with `tools/gmres.py` so the project file stays valid without the IDE.

Never commit a filled-in `gm48_config` or `example_config`. `tools/package.py` refuses to package one.

## Tests

- `tools/test.sh` runs every GML check headless and passes on `GM48TESTS PASS`.
- `tools/relay-test.sh <gm48-game-relay checkout>` runs a host and a player through a local relay.
- `tools/shots.sh` saves a screenshot of every example screen; `tools/shots.sh docs/screenshots` refreshes the ones in this README.

On Windows, run them from Git Bash on the desktop. If a run cannot start, open the project in GameMaker, move `rm_tests` to the top of the room order and press F5. `docs/VERIFICATION.md` lists what has been run.

## Packaging

`python3 tools/package.py <ProjectTool>` builds `dist/gm48.yymps` and the example `.yyz`. On macOS, ProjectTool is at `/Applications/GameMaker LTS 2026.app/Contents/MacOS/arm64/packages/project-tool-osx-arm64/ProjectTool`.

## Fonts

The screens' text uses two SDF font assets, `fnt_gm48` (headings) and `fnt_gm48_body` (body text), made from Montserrat. GameMaker's build does not create a font's texture, so the assets are generated with a script instead of the IDE:

```bash
python3 tools/make_sdf_font.py datafiles/Montserrat-SemiBold.ttf fnt_gm48
python3 tools/make_sdf_font.py datafiles/Montserrat-Regular.ttf fnt_gm48_body
```

They cover printable ASCII, Latin-1 and Latin Extended-A, so names with accents show. Run `tools/shots.sh` afterwards and look at the text.
