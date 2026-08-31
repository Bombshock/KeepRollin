# Keep Rollin

![Keep Rollin logo](logo.png)

Keep Rollin is a World of Warcraft addon for the classic `/roll` gambling game — the one where two players open with a big number, then take turns rolling `1`–(the other's last roll) until someone hits a `1` and pays out the opening stake. Keep Rollin watches the system chat, follows the back-and-forth automatically, and figures out who won and how much, so you never have to do the math mid-game or argue about the result.

It tracks every game you play, keeps a running session and all-time score in gold, remembers your win/loss record and recent opponents between sessions, and can even roll for you.

## Features

- **Automatic game detection** — watches `/roll` results in chat, latches onto a sequence the moment it starts, and follows each round without any clicks; only rolls with a max above 1000 count, so loot rolls and other small `/roll`s never trigger it
- **Knows which game is yours** — only scores sequences you actually rolled in; games between two other players are recognized and ignored so their rolls never corrupt your score
- **Session & overall scoring** — two stat boxes show your current-session and all-time gold balance, each with a win/loss tally
- **Recent-rounds history** — the last five games are listed with result, amount won or lost, and opponent name; a separate scrollable, resizable history window (minimap right-click → "Show full history") lists every round ever recorded
- **One-click matching** — when it's your turn, a single button rolls `1`–(current max) for you
- **Auto-roll for the current game** — during a game, one click arms auto-roll for the rest of that game: your answers go out instantly and hands-free, and it disarms itself the moment the game ends (it's never saved as a permanent setting)
- **Persistent stats** — overall score, record, history, last stake, window position, and open state are all saved between sessions
- **Custom opening stake** — type any amount above 1000 (with live thousands separators and a gold-coin marker) and hit Start Roll to open a game
- **Combat-aware** — the window hides when you enter combat and returns when you leave
- **Minimap button** — left-click toggles the window, right-click opens options (reset session, full history, auto-open toggle), drag to reposition around the minimap
- **Flat purple/violet UI** — a clean, movable, dark-themed window with a dice motif
- **Localization** — English and German (deDE)

## Screenshots

![Keep Rollin window](screenshot2.png)

## Slash commands

| Command | Effect |
|---|---|
| `/kr` or `/keeprollin` | Toggle the Keep Rollin window |
| `/kr reset session` | Reset the current session score, record, and active game |
| `/kr reset all` | Reset the overall score, record, and history as well |

The old `/rm` and `/rollmatcher` commands keep working as aliases.

## Localization

English and German (deDE).

## Changelog

See [CHANGELOG.md](CHANGELOG.md) for the notable changes in each release.
