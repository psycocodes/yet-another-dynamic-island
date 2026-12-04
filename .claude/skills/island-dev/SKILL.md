---
name: island-dev
description: How the yet-another-dynamic-island project works and how to change it. Use this skill whenever you work in this repo (Quickshell/QML overlay for Hyprland): adding or changing an island page, module, pop-out, notification source, idle-pill indicator, singleton, helper script or config key, fixing a QML or script bug, touching the install script, waybar pairing, matugen theme or AUR package, or when the user asks what this project is, where something lives, or how to extend it. Read it before editing any .qml or script here, even for small changes, because the project has conventions (shared singletons, Theme tokens, ~/.config/island/config.json, JSON-printing scripts) that are easy to break.
---

# yet-another-dynamic-island

## What the product is

A Dynamic Island for the Linux desktop (Hyprland + [Quickshell](https://quickshell.org), written in QML). A black pill hangs from the top edge of the screen like a notch, over the waybar. It has three jobs:

1. **Idle:** show only live activity and things that need attention: clock, now-playing, mic/camera/screen-share privacy dots, low battery, phone battery, "day ended" badge. Nothing steady-state lives here.
2. **Pop-outs:** briefly expand for phone calls and file shares (KDE Connect), Discord calls, screenshots, and the voice-dictation (`hex`) view.
3. **Control center:** click it (or `qs -c island ipc call island toggle`) and it expands into a macOS-style panel: Wi-Fi, Bluetooth, volume/brightness, media, tasks from an Obsidian daily note, calendar, file shelf, phone, power menu.

Target users are Linux ricers who want an iOS/macOS feel that follows their wallpaper (matugen). It is **Linux/Hyprland only**; do not add macOS/Windows code paths. It is **not a general notification centre**: `Events.onNote` deliberately drops notifications it doesn't recognise. Don't "fix" that without asking.

Design values that should guide every change:
- **Small, quiet, Apple-like.** The idle pill is 27 px tall. A new indicator needs to be worth that space; most new features belong in a control-center page or a pop-out instead.
- **Degrade quietly.** Every external tool (`kdeconnect-cli`, `satty`, `hex`, `matugen`, `brightnessctl`…) may be missing on a stranger's machine. The feature should hide or show an empty state, never crash or spam errors.
- **No machine-specific paths.** This repo is public and installed by strangers. User settings go in `~/.config/island/config.json`; user data in `~/.local/share/island/`; cache in `~/.cache/island/`.

## Mental model (30 seconds)

- `shell.qml` creates one `Island` window **per screen** and an IPC handler (`qs -c island ipc call island <toggle|togglePage|open|shot>`).
- `Island.qml` is a state machine. `mode` is chosen by priority: `call` > `shot` > `hex` > `control` > `toast` > `idle`, and each mode shows one child (IdleBar, ShotBar, HexScope, ControlCenter, Notice).
- **State is shared, windows are not.** Anything the second monitor must also show lives in a **singleton** (`Events`, `Tasks`, `Cal`, `Phone`, `Media`, `Sys`, `Privacy`, `Config`, `Theme`), never in a window or page. Window-local state (is this screen's panel expanded) stays in `Island.qml`.
- `modules/ControlCenter.qml` owns `page` (`main | wifi | bt | android | calendar | power | audio | shelf`). Each page is a `ColumnLayout` in `modules/` shown by `visible: root.page === "x"`.
- Slow or external work goes in `scripts/` (shell/Python) and is run with `Process`; the script prints **one JSON line** and the singleton parses it.

Read `references/architecture.md` for the full file map and the data flow of each feature. Read `references/recipes.md` before you implement any of the common changes listed below.

## Who uses this skill

Two kinds of people: the maintainer, and **users building their own modules** on top of the island (a page for their own service, a pop-out for another app). For both, work in a git clone, not in the installed copy: `install.sh` overwrites files in `~/.config/quickshell/island`. The quickest loop is `ln -s <clone> ~/.config/quickshell/island` so the running island hot-reloads your edits; then commit in the clone. Keep personal choices (paths, accounts, app names) in `Config`/`config.json` rather than in the module, so the module can be shared as a pull request.

## Which recipe do I need?

| You want to… | Go to (references/recipes.md) |
|---|---|
| Add a control-center page | "Add a page" |
| Add a pop-out (toast/call) or a new notification source | "Add a pop-out" |
| Add shared state backed by a script or service | "Add a singleton" |
| Add a script | "Add a helper script" |
| Add a user setting | "Add a config key" |
| Add an idle-pill indicator | "Add an idle indicator" |
| Add an IPC command or keybind | "Add an IPC command" |
| Change colours/theme | `docs/matugen.md` + `Theme.qml` |
| Change install, waybar pairing, packaging | "Packaging and install" |

## Rules that prevent the usual breakage

- **Colours and fonts come from `Theme`** (`Theme.pill`, `Theme.fill`, `Theme.text`, `Theme.danger`…, `Theme.font`, `Theme.iconFont`). They are matugen-driven, so a hardcoded hex breaks theming on someone's light wallpaper. A few legacy status colours (`#e06c66`, `#ff453a`) exist; prefer `Theme.danger` / `Theme.success` for new code.
- **Reuse components before drawing new ones:** `PageHeader`, `ListRow`+`Detail`+`Action`, `WidePill`, `SliderPill`, `RoundToggle`, `IconButton`, `Glyph` (icons), `MediaCard`. The look is consistent because pages are assembled from these (see `BtPage.qml`, the smallest complete page).
- **Icons are Nerd Font glyphs** (private-use Unicode, often invisible in editors and diffs). Copy one from an existing file or write it as an escape, and render it through `Glyph` (it centres by ink) or a `Text` with `font.family: Theme.iconFont`. Never put an emoji in a layout that needs alignment.
- **Reach scripts via `Events.scripts + "/name.sh"`**, never a literal path; the shell may live in `~/.config/quickshell/island` or `/etc/xdg/quickshell/island`.
- **Settings via `Config`** (`Config.qml` + `config.example.json` + the README table, all three). Don't read environment variables for new options.
- **`Process.environment` needs parentheses:** `environment: ({ KEY: value })`.
- **Singletons are created lazily on first reference.** A singleton that must start working at launch (a `FileView`, a polling `Process`) needs something at startup to touch it, or it sits idle until a page opens. `Theme` pulls in `Config`, and `IdleBar.qml` touches `Media`, `Sys`, `Phone`, `Tasks`.
- **Poll sparingly.** The idle window repaints on every animation frame it contains; avoid looping animations in the idle pill (there is a comment about this in `IdleBar.qml`), and start/stop scanners in `onVisibleChanged` like `BtPage` does.
- **Comments say why, in one line.** Match the surrounding terse style; don't add banners or restate the code.

## Verify your change

There is no test framework and you shouldn't launch a second full island: it would stack a second window over the user's and likely clash over the notification-server name.

- **Scripts with logic** have a `test` subcommand: `python3 scripts/tasks.py test`, `shelf.py test`, `cal.py test`. Add the same when you write a parser. Check `sh -n script.sh` for shell syntax.
- **Singletons and pure QML logic:** copy the file (plus a tiny `qmldir`) into a scratch directory with a 10-line `shell.qml` that logs values and calls `Qt.quit()`, then `qs -p <dir>/shell.qml`. Touch the singleton early (`Component.onCompleted`), since they load lazily. This is how `Config.qml` was verified.
- **A page or visual change:** Quickshell normally hot-reloads a config when its files change. If the user's island runs from `~/.config/quickshell/island`, tell them to copy or `./install.sh` your change and look; say plainly that you could not see the result.
- **Don't launch long-lived `qs` from your own shell.** Anything started from an agent session dies when the session restarts; the user's island is started by Hyprland (`exec-once = qs -c island`).
- After a change, state what you did not verify (e.g. "not rendered on a real screen").

## Git hygiene

The project history is many small commits, one concern each ("Add Obsidian daily-note tasks card", "Take fonts from the user config"). Keep to that: a new page, a config key, a script, and its docs are separate commits. Update `README.md` and `config.example.json` in the same change as the feature they describe.
