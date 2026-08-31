# DOX framework

- DOX is highly performant AGENTS.md hierarchy installed here
- Agent must follow DOX instructions across any edits

## Core Contract

- AGENTS.md files are binding work contracts for their subtrees
- Work products, source materials, instructions, records, assets, and durable docs must stay understandable from the nearest applicable AGENTS.md plus every parent AGENTS.md above it

## Read Before Editing

1. Read the root AGENTS.md
2. Identify every file or folder you expect to touch
3. Walk from the repository root to each target path
4. Read every AGENTS.md found along each route
5. If a parent AGENTS.md lists a child AGENTS.md whose scope contains the path, read that child and continue from there
6. Use the nearest AGENTS.md as the local contract and parent docs for repo-wide rules
7. If docs conflict, the closer doc controls local work details, but no child doc may weaken DOX

Do not rely on memory. Re-read the applicable DOX chain in the current session before editing.

## Update After Editing

Every meaningful change requires a DOX pass before the task is done.

Update the closest owning AGENTS.md when a change affects:

- purpose, scope, ownership, or responsibilities
- durable structure, contracts, workflows, or operating rules
- required inputs, outputs, permissions, constraints, side effects, or artifacts
- user preferences about behavior, communication, process, organization, or quality
- AGENTS.md creation, deletion, move, rename, or index contents

Update parent docs when parent-level structure, ownership, workflow, or child index changes. Update child docs when parent changes alter local rules. Remove stale or contradictory text immediately. Small edits that do not change behavior or contracts may leave docs unchanged, but the DOX pass still must happen.

## Hierarchy

- Root AGENTS.md is the DOX rail: project-wide instructions, global preferences, durable workflow rules, and the top-level Child DOX Index
- Child AGENTS.md files own domain-specific instructions and their own Child DOX Index
- Each parent explains what its direct children cover and what stays owned by the parent
- The closer a doc is to the work, the more specific and practical it must be

## Child Doc Shape

- Create a child AGENTS.md when a folder becomes a durable boundary with its own purpose, rules, responsibilities, workflow, materials, or quality standards
- Work Guidance must reflect the current standards of the project or user instructions; if there are no specific standards or instructions yet, leave it empty
- Verification must reflect an existing check; if no verification framework exists yet, leave it empty and update it when one exists

Default section order:
- Purpose
- Ownership
- Local Contracts
- Work Guidance
- Verification
- Child DOX Index

## Style

- Keep docs concise, current, and operational
- Document stable contracts, not diary entries
- Put broad rules in parent docs and concrete details in child docs
- Prefer direct bullets with explicit names
- Do not duplicate rules across many files unless each scope needs a local version
- Delete stale notes instead of explaining history
- Trim obvious statements, repeated rules, misplaced detail, and warnings for risks that no longer exist

## Closeout

1. Re-check changed paths against the DOX chain
2. Update nearest owning docs and any affected parents or children
3. Refresh every affected Child DOX Index
4. Remove stale or contradictory text
5. Run existing verification when relevant
6. Report any docs intentionally left unchanged and why

## User Preferences

When the user requests a durable behavior change, record it here or in the relevant child AGENTS.md

# Project: Keep Rollin

## Purpose

A World of Warcraft Retail addon that watches system chat for `/roll` (`/rnd`) gambling sequences, follows the back-and-forth automatically, decides the winner, and tracks session/overall gold score, win-loss record, and recent-round history. This root doc owns the addon runtime; `tools/` owns release packaging.

## Layout

- `KeepRollin.lua` — the entire addon: state, formatting, UI construction, `UpdateUI`, roll parsing, core game logic, event handler, minimap button, slash commands. Single file, no submodules.
- `Locales.lua` — `enUS` and `deDE` string tables; `addon.L` is selected by `GetLocale()`.
- `KeepRollin.toc` — load manifest: `Interface` versions, `## Version`, `SavedVariables: KeepRollinDB`, and the file load order (`Locales.lua` before `KeepRollin.lua`).
- `README.md`, `CHANGELOG.md`, `LICENSE.md` — docs. Logos/screenshots (`*.png`, `*.svg`) are assets.
- `CLAUDE.md` — Claude Code entry point; imports this file (`@AGENTS.md`) so the DOX contract loads every session.
- `.luacheckrc` — lint config. `tools/` — release packaging (see `tools/AGENTS.md`). `builds/` — generated, gitignored.
- `dev/` — dev-only Lua (see `dev/AGENTS.md`): listed in the `.toc` but excluded from releases because the build ships root files only; WoW skips missing `.toc` entries silently.

## Local Contracts

- Runtime is the WoW Retail Lua 5.1 sandbox. `local addonName, addon = ...` is the addon vararg; shared state hangs off `addon` (only `addon.L` today).
- Load order is fixed by the `.toc`: `Locales.lua` sets `addon.L` before `KeepRollin.lua` reads it. Any new file must be added to `KeepRollin.toc` in dependency order.
- `Locales.lua`: `enUS` and `deDE` must stay key-parallel. Every new user-facing string gets a key in **both** tables — never hardcode display text in `KeepRollin.lua`.
- Persistence goes through `KeepRollinDB` (declared in the `.toc`). Route new persisted fields through `SaveAllToDB` and the `PLAYER_LOGIN` load block; write history via `AddHistory`. History is never truncated: the whole list is kept and persisted; the main window shows the newest `HISTORY_DISPLAY` (5) entries. Only sequences with `seq.mine == true` may ever be scored.
- Auto-show is a persisted user setting (default on): the `autoShow` flag gates the window auto-open in `HandleRoll`, is toggled via a checkbox in the minimap right-click menu, and round-trips through `SaveAllToDB` / the `PLAYER_LOGIN` load block (`KeepRollinDB.autoShow ~= false` so absent means on).
- Auto-roll is armed for **one game only** (user requirement): the bottom-row button toggles the in-memory `autoRoll` flag, is disabled while no sequence is active (arming ahead of a game is not allowed), `ResetSequence` clears the flag whenever a sequence ends, and it must never be written to `KeepRollinDB`. It is deliberately absent from the minimap menu.
- Slash commands: `/kr` and `/keeprollin` are the primary commands; `/rm` and `/rollmatcher` are legacy aliases from before the RollMatcher→Keep Rollin rename and must keep working (user requirement). All four share one handler (`SlashCmdList["KEEPROLLIN"]`). Docs and printed messages reference `/kr`.
- Game threshold (user requirement): rolls with a max of 1000 or less never auto-show the window, never start a new game, and can't be started from the input box. One constant, `MIN_GAME_MAX` in `KeepRollin.lua`, gates all three — keep them in sync through it.
- UI is a flat purple/violet theme. Build new controls with the existing helpers — `MakeFlatButton`, `ApplyFlatBackdrop`, `HookButtonHover` — and the `BTN_*` / `ZEBRA` color tables, rather than styling from scratch. History rows are formatted through the shared `SetHistoryRowText` in both windows.
- Full-history window (`KeepRollinHistoryWindow`): opened from the minimap right-click menu, shows the same result/amount/opponent table as the main window but scrollable over the whole history, movable and resizable (custom thin scrollbar, bottom-right grip). Its open state, position, and size are deliberately never persisted (user requirement) — keep it out of `SaveAllToDB` and the `PLAYER_LOGIN` load block. It hides during combat and returns after, like the main window.
- Dev seams (user requirement: screenshot/dev display modes must be display-only and absolutely never touch live data): `UpdateUI` and the number formatters render from `addon.dev` (`L`, `sep`, `state`) when set, falling back to live state; the slash handler dispatches unknown commands through `addon.devCommands` keyed on the first word, passing the rest of the message to the handler as one string; `Locales.lua` exposes both tables as `addon.locales`; the `CHAT_MSG_SYSTEM` handler calls the `addon.devChatDebug` hook (when set) with every raw line; `addon.ui` / `addon.historyWin` / `addon.UpdateUI` / `addon.HandleRoll` are exported for `dev/` files. The history window's `Refresh` also renders from `addon.dev.state.history` when set. Nothing may ever copy `addon.dev` values into live variables or `KeepRollinDB`. (`dev/Test.lua` is the deliberate exception to display-only: it feeds simulated rolls into `addon.HandleRoll`, the same live entry point real chat rolls take.)
- Releases: bump `## Version` in `KeepRollin.toc` and add a matching `CHANGELOG.md` entry together; the build script reads the version from the `.toc`.
- `## Interface` lists **every** client the build supports — current live plus the next patch's PTR build (e.g. `120007, 120100`) — so a single release loads un-flagged on both and needs no cutover on patch day. Prepare for an upcoming patch by appending its interface number, not by branching or by replacing the live one. Drop an old number only when that client is no longer supported. Branch per-patch only if the two clients ever need materially different code.

## Verification

- Lint from the addon folder: `luacheck .`. `.luacheckrc` whitelists the addon's own globals (`KeepRollinDB`, slash globals) and the WoW API surface it calls; add to `read_globals` when you use a new API so typos still get flagged.
- No automated tests. Verify game logic in-game with the dev-only commands (local checkouts): `/kr test <result> <max> [me|name]` (inject simulated rolls), `/kr debug` (echo raw system-chat lines), `/kr screenshot` (English fake-data display for screenshots).

## Child DOX Index

- `tools/` — [tools/AGENTS.md](tools/AGENTS.md): zero-dependency Node release-packaging script that zips the shippable addon files.
- `dev/` — [dev/AGENTS.md](dev/AGENTS.md): dev-only Lua files (screenshot mode) that load locally via the `.toc` but never ship.