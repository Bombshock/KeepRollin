# Changelog

All notable changes to Keep Rollin are documented here.

## [1.5] - 2026-08-31

### Added
- **Full-history window** — the minimap right-click menu has a new "Show full history" entry that opens a separate window listing every round ever recorded, in the same result/amount/opponent table as the main window. The list scrolls with the mouse wheel (thin scrollbar on the right), and the window is movable and resizable via a bottom-right grip — the table stretches and shows more rows as you resize. It always starts closed: its open state is deliberately not saved between sessions. Like the main window, it hides during combat and returns afterwards.
- **Auto-open toggle** — a new minimap-menu checkbox, "Auto-open window on rolls", controls whether a qualifying roll pops the window open. It is on by default and saved between sessions.

### Changed
- **`/kr` is the new slash command** — `/kr` and `/keeprollin` are now the primary commands; the old `/rm` and `/rollmatcher` keep working as aliases, so nothing breaks.
- **The whole history is now kept** — rounds are no longer discarded after the tenth; every round is stored and persisted. The main window still shows only the newest five; the full list lives in the new history window.

### Removed
- **Minimap-menu auto-roll entry** — arming auto-roll now happens only through the button in the window during a game; the menu holds reset, history, and the auto-open toggle instead.

## [1.4] - 2026-08-31

### Changed
- **Auto-roll is now armed per game instead of being a permanent setting** — the checkbox is replaced by a full-width button below the roll controls. It is disabled (dimmed) while no game of yours is running; during a game, click it to auto-roll the rest of that game. It disarms itself as soon as the game ends — win, loss, or abort — and is never saved between sessions. While armed, the button turns green and reads "Auto-rolling – click to stop"; clicking again disarms it mid-game.
- **Arming auto-roll when it's already your turn rolls immediately** — no more waiting for the opponent's next roll to kick in.
- **Minimap menu matches** — the right-click "Auto-roll" entry toggles the same one-game arm, is relabeled "Auto-roll this game", and is likewise disabled while no game is running.

### Fixed
- **Small rolls no longer pop the window or start a game** — the detection threshold is now 1000 everywhere: rolls with a max of 1000 or less never auto-show the window and never start a new game. Previously only `/roll 100` exactly was excluded, so loot rolls and other small `/roll`s (say, a `/roll 50`) could start a phantom game and force the window open. The Start button likewise refuses stakes of 1000 or less, since such a game couldn't be tracked.

### Removed
- **Persisted auto-roll setting** — the old always-on `autoRoll` flag is no longer read or written; a leftover value from earlier versions is cleaned out of SavedVariables on first login.

## [1.3] - 2026-08-01

**Preparation for patch 12.1 — no new features.** This release exists so Keep Rollin is ready when 12.1 lands; on the live client nothing about how the addon works has changed.

### Changed
- **Runs on both the live client and the 12.1 PTR** — the TOC now declares both (`120007, 120100`), so this single build loads without an "out of date" flag on either, and will keep working the day 12.1 goes live with no update needed.

### Fixed
- **Minimap button sits properly on the minimap again** — its ring was anchored by the centre, which pushed the visible border down and to the right of the icon and off the minimap edge; it is now anchored the standard way. The button's distance from the minimap centre is also measured from the minimap's real size instead of a fixed 80 pixels, so it stays flush if the minimap is ever resized.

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
