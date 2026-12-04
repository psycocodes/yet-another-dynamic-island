# yet-another-dynamic-island

A dynamic-island style overlay for Hyprland, written in QML for [Quickshell](https://quickshell.org).
It sits over your bar and expands for media, audio, Wi-Fi, Bluetooth, your phone (KDE Connect), calendar, daily tasks, a file shelf, screenshots and power actions.

**Linux only.** It needs Quickshell, Wayland layer-shell and Hyprland. There is no macOS or Windows build.

## Requirements

Required:
- [Quickshell](https://quickshell.org) and Hyprland
- PipeWire with `pactl`, NetworkManager (`nmcli`), BlueZ, `systemd`/`loginctl`
- `wl-clipboard`, `hyprshot`, `grim`, `python3`

Optional (each feature quietly does nothing without its tool):
- `matugen`: wallpaper-based colours ([guide](docs/matugen.md)). Without it the island uses built-in fallback colours.
- KDE Connect (`kdeconnect-cli`, `busctl`): phone page, battery and call banners
- `satty` (or `swappy`): annotate screenshots
- `sshfs`: mount phone storage
- `hex`: the author's voice-input tool; its mic view shows only if `hex status --json` works

## Install

**Script** (any distro):

```sh
git clone https://github.com/psycocodes/yet-another-dynamic-island
cd yet-another-dynamic-island
./install.sh                         # shell + starter config
./install.sh --waybar --matugen      # also the matching waybar config and the matugen templates
qs -c island
```

`--waybar` backs up your existing `config.jsonc` and `style.css` first. Re-running the script is safe and never overwrites your `config.json`.

Start it with Hyprland and bind the keys (classic `hyprland.conf` syntax):

```conf
exec-once = qs -c island
bind = SUPER, N, exec, qs -c island ipc call island toggle
bind = SUPER SHIFT, F, exec, qs -c island ipc call island togglePage shelf
bind = , Print, exec, qs -c island ipc call island shot
```

IPC target `island`: `toggle`, `togglePage <page>`, `open <page>`, `shot`.
Pages: `main`, `wifi`, `bt`, `android`, `calendar`, `audio`, `power`, `shelf`.

## Configuration

Your settings live in `~/.config/island/config.json` (created by `install.sh`, never overwritten, reloaded live when you save). Any key you leave out keeps its default. Template: [config.example.json](config.example.json).

| Key | Default | Meaning |
|---|---|---|
| `font` | `"SF Pro"` | UI font. A missing font falls back to your system sans. |
| `iconFont` | `"JetBrainsMono Nerd Font Propo"` | Icon font. Use a *Propo* Nerd Font so icons stay centred. |
| `endOfDayHour` | `14` | After this hour, an empty task list shows the badge on the idle pill. |
| `vault` | `""` | Obsidian vault. Today's tasks come from `<vault>/Daily/YYYY-MM-DD.md`. `~/` works. Falls back to the `ISLAND_VAULT` environment variable. |
| `fileManager` | `"nautilus"` | Opens a screenshot's folder. Must support `--select` (nautilus, dolphin). |
| `discordCommand` | `"vesktop"` | Launched to focus Discord during a call banner. |

Other data:

| What | How |
|---|---|
| Calendar | Open the calendar page and press **+**, then paste a Google Calendar *Secret address in iCal format*. URLs are stored in `~/.local/share/island/calendars.txt`. |
| File shelf | Pinned paths live in `~/.local/share/island/pinned.txt`. |
| Colours | Optional, follow your wallpaper: [docs/matugen.md](docs/matugen.md). |
| Waybar | `./install.sh --waybar` installs a bar with workspaces, CPU, RAM, battery and a button that hides or shows the island. While hidden, the bar shows its own clock. Edit `~/.config/waybar/config.jsonc` freely. Needs a Nerd Font for the icons. |
| Restart to Windows | Optional, dual-boot GRUB only. Run `sudo sh scripts/setup-windows-reboot.sh` once. It edits `/etc/default/grub` and adds a sudoers rule; read the script first. |

## Build your own modules

The repo ships an agent skill, [`.claude/skills/island-dev/SKILL.md`](.claude/skills/island-dev/SKILL.md), that teaches a coding agent (Claude Code reads it automatically when you open this repo) what the island is for, how it is wired, and the step-by-step recipe for each kind of change: a new page, pop-out, shared singleton, helper script, setting or idle indicator. Other agents can be pointed at the same file.

Typical loop:

```sh
git clone https://github.com/psycocodes/yet-another-dynamic-island ~/code/island
mv ~/.config/quickshell/island ~/.config/quickshell/island.bak 2>/dev/null   # if you ran install.sh before
ln -s ~/code/island ~/.config/quickshell/island   # the running island hot-reloads as you edit
# then ask your agent: "add a weather page to the island"
```

Keep your changes in your clone (or a fork) and commit them; `install.sh` copies files over the install directory and would overwrite edits made there. Send a pull request if the module is useful to others.

## Known limitations

- Discord's accept button only focuses the app, and WhatsApp call banners don't work.
- Tested on one Arch + Hyprland setup only. Expect missing-tool errors on others, and please open an issue.

## Credits

`assets/discord.svg` is derived from the Papirus icon theme (GPL-3.0).
