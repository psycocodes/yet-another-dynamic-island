# yet-another-dynamic-island

A dynamic-island style overlay for Hyprland, written in QML for [Quickshell](https://quickshell.org).
It sits over your bar and expands for media, audio, Wi-Fi, Bluetooth, your phone (KDE Connect), calendar, daily tasks, a file shelf, screenshots and power actions.

**Linux only.** It needs Quickshell, Wayland layer-shell and Hyprland. There is no macOS or Windows build.

## Requirements

Required:
- [Quickshell](https://quickshell.org) and Hyprland
- PipeWire with `pactl`, NetworkManager (`nmcli`), BlueZ, `systemd`/`loginctl`
- `wl-clipboard`, `grim`, `python3`

Optional (each feature quietly does nothing without its tool):
- `matugen`: wallpaper-based colours (see below). Without it the island uses built-in fallback colours.
- KDE Connect (`kdeconnect-cli`, `busctl`): phone page, battery and call banners
- `satty` (or `swappy`): annotate screenshots
- `sshfs`: mount phone storage
- `hex`: the author's voice-input tool; its mic view shows only if `hex status --json` works

## Install

```sh
git clone https://github.com/psycocodes/yet-another-dynamic-island ~/.config/quickshell/island
qs -c island
```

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

| What | How |
|---|---|
| Tasks card | Set `ISLAND_VAULT` to your Obsidian vault. Today's tasks are read from `Daily/YYYY-MM-DD.md`. Unset, the card shows a hint. Export it in the environment Hyprland starts Quickshell from. |
| Calendar | Open the calendar page and press **+**, then paste a Google Calendar *Secret address in iCal format*. URLs are stored in `~/.local/share/island/calendars.txt`. |
| File shelf | Pinned paths live in `~/.local/share/island/pinned.txt`. |
| Colours | Optional. Copy `extras/matugen/quickshell-colors.json` to `~/.config/matugen/templates/` and add `extras/matugen/config-snippet.toml` to your matugen config. The island reads `~/.cache/matugen/colors-quickshell.json`. |
| Restart to Windows | Optional, dual-boot GRUB only. Run `sudo sh scripts/setup-windows-reboot.sh` once. It edits `/etc/default/grub` and adds a sudoers rule; read the script first. |

## Known limitations

- Discord's accept button only focuses the app, and WhatsApp call banners don't work.
- Tested on one Arch + Hyprland setup only. Expect missing-tool errors on others, and please open an issue.

## Credits

`assets/discord.svg` is derived from the Papirus icon theme (GPL-3.0).
