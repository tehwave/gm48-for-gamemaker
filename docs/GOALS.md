# What gm48.net for GameMaker is for

Every change to the package, its screens, its docs and gm48.net's game dashboard is judged against this page.

## The goal

A team in a 48-hour game jam should get GM48 features into their game almost for free. Every minute they spend on our package is a minute taken from their game. They came to make a game, not systems. So the package stays out of the way: it never costs them debugging, playtesting or building anything that has nothing to do with their gameplay.

## Who it is for

Everyone from someone making their very first game to a seasoned GameMaker developer, using the same package.

- **Beginners** get something that works without understanding how. They paste the config and call a function.
- **Experienced developers** are never boxed in. They can draw their own screens, react to events and engineer around the package.

Both start from the same easy entry point. The depth is there for whoever wants it, one step away, never in the way.

## Plug and play

Setup is copying the config from the game's dashboard on gm48.net into the project. Then it works: sign-in, the package's screens, achievement toasts and holding awards and scores made while signed out all come with no further setup.

A direction worth building toward: the dashboard gives one block to paste, with the game ID, client ID, leaderboard IDs and achievement IDs together, instead of fields copied one by one.

## The features, easiest first

1. **Achievements.** On gm48.net an achievement is a name and maybe some artwork. In the game it is one call when the player earns it. The package handles the toast and the sign-in.
2. **Leaderboards.** One call to submit a score when a run, a level or the game ends. The board shows on the game's page on gm48.net and inside the game with almost no effort. The ready-made leaderboard screen is part of "easy", not an extra.
3. **Multiplayer.** The hardest feature, and one a team chooses on purpose. It still gets a clear path, but it may ask more of them.

**Profile** sits beside these rather than above them: for a team that wants to greet the player by name or use their GM48 identity. Sign-in exists to serve the other features, and the player is only asked when something needs it.

## How to measure it

The main measure is time to the first working feature for someone new to GameMaker: import the package, paste the config, make one call, see the toast. Everything else is judged against that.

- Docs lead with that path, achievements first. Custom screens, events and multiplayer come after, one step away.
- An error the developer can cause tells them what to do, in plain words, at the moment they cause it.
- Nothing the package does should need the developer to playtest it.
