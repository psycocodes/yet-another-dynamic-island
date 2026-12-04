# Architecture and file map

## Contents
- Files
- Data flow per feature
- Island modes and sizes
- Where user data lives
- Known rough edges

## Files

Repo root is the Quickshell config directory (`qs -c island` runs `shell.qml` from it).

| File | Role |
|---|---|
| `shell.qml` | `ShellRoot`: IPC handler (`island`: `toggle`, `togglePage`, `open`, `shot`) and one `Island` per screen via `Variants`. |
| `Island.qml` | The `PanelWindow` (layer-shell, overlay). Chooses `mode`, animates the pill, wires IPC to this screen. Per-screen state only. |
| `Config.qml` | Reads `~/.config/island/config.json` (live reload). Missing file/keys = defaults. |
| `Theme.qml` | Colours from `~/.cache/matugen/colors-quickshell.json` (live), fonts from `Config`, layout scale. |
| `Events.qml` | Pop-out queue (`push`, `dismiss`, `act`), KDE Connect events (via `busctl monitor`), Discord call detection (notification server), screenshot job, `hex` state poll, the hide flag (`~/.cache/island/hidden`). |
| `Privacy.qml` | Mic / camera / screen-share activity from PipeWire. |
| `Phone.qml` | KDE Connect device state from `scripts/phone.sh`. |
| `Tasks.qml` | Today's tasks from the Obsidian daily note via `scripts/tasks.py`. |
| `Cal.qml` | Calendar events from iCal URLs via `scripts/cal.py`. |
| `Media.qml` | MPRIS now-playing. |
| `Sys.qml` | Battery, power profile, default audio output kind (`scripts/audio-kind.sh`). |
| `qmldir` | Registers the singletons. **A new singleton must be added here** (`singleton Name 1.0 Name.qml`). |
| `modules/IdleBar.qml` | Idle pill content. |
| `modules/ControlCenter.qml` | Expanded panel: main page + hosts every sub-page; polls Wi-Fi/brightness. |
| `modules/*Page.qml` | Sub-pages: `WifiPage`, `BtPage`, `AndroidPage`, `AudioPage`, `CalendarPage`, `PowerPage`, `ShelfPage`. |
| `modules/Notice.qml` | The pop-out for calls and toasts. |
| `modules/ShotBar.qml`, `HexScope.qml`, `HexBars.qml` | Screenshot picker, dictation view. |
| `modules/{PageHeader,ListRow,Detail,Action,WidePill,SliderPill,RoundToggle,IconButton,Glyph,Ear,MediaCard,TasksCard,AppleBattery,PrivacyIcons}.qml` | Reusable pieces. |
| `scripts/` | Helpers run through `Process`. `phone.sh`, `cal.py`, `tasks.py`, `shelf.py`, `shot.sh`, `power.sh`, `audio-kind.sh`, `mixmic.sh`, `bt-toggle.sh`, `setup-windows-reboot.sh`. |
| `assets/` | `discord.svg` (GPL-3.0 Papirus-derived; keep the credit in the README). |
| `config.example.json`, `install.sh` | User config template; installer (`--waybar`, `--matugen`, `--no-shell`). |
| `waybar/` | Optional matching bar config + its scripts (`island-status.sh`/`island-toggle.sh` write and read the hide flag). |
| `extras/matugen/` | Templates and config snippet. |
| `docs/`, `packaging/aur/` | Matugen guide; PKGBUILD for the (not yet published) AUR package. |

## Data flow per feature

- **Hide/show:** waybar button → `waybar/scripts/island-toggle.sh` writes `~/.cache/island/hidden` and signals waybar → `Events` watches the file → `Island.tucked` retracts the idle pill. The waybar clock shows only while hidden.
- **Phone call/share:** KDE Connect D-Bus signal → `busctl monitor` in `Events` → `Events.onBus` → `Events.push({kind:"call"|"toast",…})` → `Island.mode` changes → `Notice` renders buttons from `notice.actions` → a click calls `Events.act(name)`.
- **Discord call:** notification arrives at `Events`' `NotificationServer` → `onNote` matches app name + text → `push` a call. All other notifications are dropped on purpose.
- **Screenshot:** `Print` → IPC `shot` → `Island.shooting` → `ShotBar` → `Events.shoot(mode, edit)` → `scripts/shot.sh` prints the saved path → toast with thumbnail and actions (`edit`, `phone`, `folder`).
- **Tasks:** `Tasks.run(cmd)` → `scripts/tasks.py` (env `ISLAND_VAULT` from `Config.vault`) → JSON → `Tasks.tasks`; a `FileView` on the daily note triggers refresh on edit.
- **Theme:** matugen writes the JSON → `Theme`'s `FileView` reloads → every `Theme.*` binding updates.
- **Control-center polling:** `ControlCenter` runs one `nmcli`/`brightnessctl` poll every 5 s plus after each action.

## Island modes and sizes

Priority: `call` > `shot` > `hex` > `control` > `toast` > `idle`. Pill width/height/corner radius are switched on `mode` in `Island.qml` (idle 27 px tall; control 340 px wide, 600 px when `ControlCenter.wide`). The window itself is 680×640 and a `mask` makes everything outside the pill click-through. A page that needs the wide layout must be added to `ControlCenter.wide`.

## Where user data lives

| Path | What |
|---|---|
| `~/.config/island/config.json` | Settings (`Config`). |
| `~/.local/share/island/calendars.txt` (+ `calendar-colors.json`, `calendar-hidden.json`) | iCal URLs and per-calendar choices. |
| `~/.local/share/island/pinned.txt` | Shelf pins. |
| `~/.cache/island/hidden` | Hide flag. |
| `~/.cache/matugen/colors-quickshell.json` | Palette. |
| `~/Screenshots` | Screenshots (also read by the shelf; changing it means changing both `shot.sh` and `shelf.py`). |

## Known rough edges (don't be surprised)

- A few colours are still hardcoded in pages (`#0a84ff`, `#e06c66`, `#ff453a`, `#30d158`).
- `ControlCenter` calls `pavucontrol`, `blueberry`, `nmgui`, `kdeconnect-app`, `xdg-open` for its "open app" buttons; these are not configurable yet.
- Power → "Restart to Windows" needs a one-time root setup; without it, the page shows a toast.
- `Events.act("silence")` mutes Discord by matching PipeWire sink-input names with `awk`; fragile by nature.
