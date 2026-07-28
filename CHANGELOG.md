# Changelog

All notable changes to Keep Rollin are documented here.

## [1.2] - 2026-07-28

### Fixed
- **Games between two other players are no longer mis-scored as yours** — a sequence is now only counted if you actually rolled in it. Rolls are tracked against the opening roller (`opener`) and marked `mine` once you join, so a game that two strangers start and finish is recognized, followed, and ignored instead of being credited to your score. When someone else answers an opener before you do, Keep Rollin announces the foreign game and steps aside.
- **A busted opening roll no longer pays out to nobody** — if an opener rolls their chain down to a `1` with no one in the game yet, the sequence just resets instead of being scored, since there's no way to know who they meant to play.

### Added
- **Foreign-game notice** — a new localized chat message (English and German) tells you when a detected game belongs to two other players and is being ignored.
- **`/rm test` can simulate any named player** — the test command now accepts an arbitrary name (`/rm test <result> <max> <name>`) in addition to `me`, so you can simulate a game between two strangers; it still defaults to `TestOpponent`.

## [1.1] - 2026-06-30

### Added
- **Last stake is remembered** — the opening amount you type is saved to your character's SavedVariables, so the input starts on your usual stake instead of the default every session.
- **German localization** — the full interface and chat messages are now available in German (deDE) alongside English.

### Changed
- **Refreshed UI** — updated the flat purple/violet window layout, stat boxes, and history table.
- **New logos** — added new addon and minimap artwork.

## [1.0] - 2026-06-28

### Added
- Initial release of **Keep Rollin**.
- Automatic detection and scoring of `/roll` gambling games: watches system chat, follows each round, and figures out the winner and payout without any manual input.
- Foreign-game detection so sequences between two other players are recognized and never counted toward your score.
- Session and overall scoring in gold, each with a win/loss record, plus a recent-rounds history showing result, amount, and opponent.
- One-click roll matching and an optional auto-roll mode that answers the opponent automatically.
- Custom opening-stake input with live thousands separators, combat-aware auto-hide, and a saved window position and open state.
- Minimap button: left-click to toggle the window, right-click for options (reset session, toggle auto-roll), drag to reposition.
- Slash commands `/rm` and `/rollmatcher`, with `reset session`, `reset all`, `test`, and `debug` subcommands.
