# Recipes

## Contents
- Add a page
- Add a pop-out
- Add a singleton
- Add a helper script
- Add a config key
- Add an idle indicator
- Add an IPC command
- Packaging and install

Each recipe lists every place that must change. Missing one of them is the usual bug.

## Add a page

1. Create `modules/FooPage.qml`, a `ColumnLayout` with `signal back()` (and `signal openApp()` if it has a "full app" button). Copy the shape of `modules/BtPage.qml`: a `PageHeader { title; onBack: root.back() }`, then content built from `ListRow`/`Detail`/`Action`, `SliderPill`, `RoundToggle`.
2. Do work only while visible: `onVisibleChanged: { if (visible) start(); else stop() }` (BtPage scans only while open; PowerPage resets its armed state).
3. In `modules/ControlCenter.qml`:
   - add the instance next to the others: `FooPage { visible: root.page === "foo"; Layout.fillWidth: true; onBack: root.page = "main" }`
   - add `"foo"` to the comment on `property string page`, and to `readonly property bool wide` if the page lays out sideways (calendar, shelf, audio do);
   - add an entry point on the main page: a `WidePill` (`onToggled`/`onOpened: root.page = "foo"`), an `IconButton`, or a row action.
4. `qs -c island ipc call island open foo` then works with no extra code (the page name is just a string). Add it to the page list in `shell.qml`'s comment and the README.
5. Subscribe to shared state by reading singletons (`Phone.battery`), not by duplicating polls.

## Add a pop-out

A pop-out is `Events.push(n)` with `n = { kind: "toast"|"call", source, title, subtitle, icon, image?, url?, number?, actions: [names] }`. Toasts last 6 s; `call` jumps the queue and lasts 30 s.

- **New source.** For a D-Bus signal add a `--match` to the `busctl monitor` command in `Events.qml` and a branch in `onBus`. For a desktop notification add a branch in `onNote` (everything else is dropped on purpose). Then `push(...)`.
- **New button.** Each action name needs both: an entry in `Notice.qml`'s `looks` map (`name: [glyph, colour, rotation]`) and a branch in `Events.act(a)`. `act` calls `dismiss()` at the end.
- Use `Theme.danger`/`Theme.success`/`Theme.pillHover` for button colours, as `looks` does.
- Don't give a toast an action the machine can't perform: check the tool exists or hide the button.

## Add a singleton

```qml
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// What it holds, and who reads it (one line).
Singleton {
    id: root
    property var items: []
    function reload() { job.running = true }
    Process {
        id: job
        command: [Events.scripts + "/foo.py", "list"]
        stdout: StdioCollector {
            onStreamFinished: { try { root.items = JSON.parse(text).items } catch (e) {} }
        }
    }
    Timer { interval: 60000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.reload() }
}
```

Then: register it in `qmldir` (`singleton Foo 1.0 Foo.qml`), make sure something reachable at startup references it (see the lazy-loading rule in SKILL.md), and read it from pages as `Foo.items`. Pages in `modules/` can see singletons because they `import ".."`.

For file-backed state use `FileView` with `watchChanges: true; onFileChanged: reload()` (see `Events.qml`'s hide flag and `Theme.qml`). The watch only works if the file exists, so create it first.

## Add a helper script

- Put it in `scripts/`, `chmod +x`, start with a usage comment, call it as `Events.scripts + "/foo.sh"`.
- Output **one line of JSON** on stdout; on failure print `{"error": "short human message"}` and exit non-zero. The UI shows the message, so write it for the user.
- Tolerate missing tools: test with `command -v`, print an empty-state result, no prompts, no `sudo` unless the user explicitly set it up (see `power.sh`/`setup-windows-reboot.sh`).
- Use `$HOME`, never a literal home path. User data goes under `~/.local/share/island/`.
- Files the user also syncs or edits (the Obsidian note) are written atomically: temp file in the same directory, then rename (`tasks.py`).
- Python scripts with logic get a `test` subcommand like `tasks.py`, `shelf.py`, `cal.py` (run it before committing).
- Long-lived listeners (`audio-kind.sh`) print one line per change and are restarted by a `Timer` when they exit.

## Add a config key

All four, in one commit:

1. `Config.qml`: add `property <type> name: <default>` in the `JsonAdapter` and a `readonly property <type> name: c.name` above it (wrap with `expand()` for paths).
2. `config.example.json`: add the key with its default.
3. `README.md`: add a row to the configuration table.
4. Use it as `Config.name`. Scripts get it through `Process { environment: ({ ISLAND_X: Config.name }) }` (see `Tasks.qml`).

Verify with a scratch harness: no file, partial file, invalid JSON, and an edit while running must all leave defaults intact. A bad config file must never break the island.

## Add an idle indicator

Add one `Ind { visible: <condition>; text: "<glyph>"; color: ... }` to the `Row` in `modules/IdleBar.qml`. Only for live activity or something needing attention, and only when the condition is false most of the time, because every visible item widens the pill. Do not add looping animations here (they repaint the whole window each frame); use a static glyph or a one-shot animation.

## Add an IPC command

1. `shell.qml`: add a `signal` and a function to the `IpcHandler` (`function foo(): void { fooRequested() }`).
2. `Island.qml`: handle it in the `Connections { target: ipc }` block. Check `Hyprland.focusedMonitor?.name === win.screen?.name` so only the focused screen reacts (copy `onToggled`). Anything that must act on every screen is handled in a singleton instead.
3. Document the command and a sample Hyprland `bind` in the README.

## Packaging and install

- `install.sh` copies `*.qml qmldir modules scripts assets`. A **new top-level directory** must be added there **and** to the `cp -r` line in `packaging/aur/PKGBUILD`.
- New waybar script: put it in `waybar/scripts/` (installed by `--waybar`) and reference it as `~/.config/waybar/scripts/...` in `waybar/config.jsonc` (the installer rewrites `~/.config/waybar`).
- New matugen colour: add the key to `extras/matugen/quickshell-colors.json`, the adapter and readonly property in `Theme.qml` (with a sane fallback value), and the table in `docs/matugen.md`.
- Never overwrite user files: `install.sh` backs up waybar/matugen files and keeps an existing `config.json`. Keep that behaviour.
- If dependencies change, update the README requirements, the PKGBUILD `depends`/`optdepends`, and tell the user that `.SRCINFO` must be regenerated (`makepkg --printsrcinfo > .SRCINFO` in the AUR clone).
