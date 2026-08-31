# dev

## Purpose

Dev-only Lua files that load locally but never ship. Each file is listed in `KeepRollin.toc`, loads after `KeepRollin.lua`, and stays out of releases because the build bundles root files only — WoW silently skips the missing `.toc` entry in shipped builds.

## Ownership

Owns the dev tooling files. The runtime seams they rely on (`addon.dev`, `addon.devCommands`, `addon.locales`, `addon.ui`, `addon.historyWin`, `addon.UpdateUI`) are contracts of the root [AGENTS.md](../AGENTS.md).

## Local Contracts

- `Screenshot.lua` — `/kr screenshot` toggles screenshot mode: forces enUS display text (dynamic strings via `addon.dev.L`, `,` separator via `addon.dev.sep`, statically-set labels — including the history window's title, column headers, and empty label — swapped and restored verbatim) and renders 14 randomized fake history rows (first 5 unique opponents for the main window, enough total to make the history window scroll) plus fake session/overall stats via `addon.dev.state`. Turning the mode on auto-opens the full-history window (`addon.historyWin`); turning it off restores the window's previous shown/hidden state.
- `Test.lua` — `/kr test <result> <max> [me|name]` injects a simulated roll through `addon.HandleRoll`, the same entry point real system-chat rolls take. It therefore affects live game state (sequences, scores, history) exactly like a real roll — that is its purpose, and it is the one sanctioned exception to the display-only rule below. Also owns `/kr debug`: an in-memory, session-only flag that makes the `addon.devChatDebug` hook echo raw system-chat lines; it must never be persisted.
- Dev display modes must never write live state: no writes to `KeepRollinDB`, the score/history variables, or anything `SaveAllToDB` reads. Display-only overrides go through `addon.dev`; slash commands register in `addon.devCommands` (keyed on the first word; the handler receives the rest of the message as one string).
- Hardcoded English text is allowed here (files never ship), unlike the runtime's Locales rule.

## Verification

`luacheck .` from the addon root covers this folder. In-game: `/kr screenshot` on → main window and the auto-opened history window show English fake data (history window scrolls); off → original locale and live data reappear and the history window returns to its previous shown/hidden state; `/reload` while on must come back with only live data. `/kr test 500 5000` → a game starts against "TestOpponent"; `/kr test` with bad args → usage line. `/kr debug` on → every system-chat line echoes with a `[KR debug]` prefix; `/reload` → debug is off again.
