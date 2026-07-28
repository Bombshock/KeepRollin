# Changelog

All notable changes to Keep Rollin are documented here.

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
