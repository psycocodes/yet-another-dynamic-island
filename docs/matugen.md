# Theming the island with matugen

[matugen](https://github.com/InioX/matugen) turns a wallpaper (or one colour) into a Material You palette and renders it into template files.
The island reads one of those files, so its colours follow your wallpaper and update live when you change it.
This is optional: without matugen the island uses the built-in black and white fallback colours.

## 1. Install matugen

```sh
sudo pacman -S matugen        # Arch (extra repo); other distros: see the matugen README
```

## 2. Install the templates

The easy way:

```sh
./install.sh --no-shell --matugen
```

It copies two templates to `~/.config/matugen/templates/` and appends their sections to `~/.config/matugen/config.toml`.
Your `config.toml` is backed up first, and sections that already exist are left alone.

To do it by hand, copy `extras/matugen/quickshell-colors.json` (and `waybar-colors.css` if you use the bundled waybar config) to `~/.config/matugen/templates/`, then add this to `~/.config/matugen/config.toml`:

```toml
[templates.quickshell]
input_path = './templates/quickshell-colors.json'
output_path = '~/.cache/matugen/colors-quickshell.json'

# only for the bundled waybar config
[templates.waybar]
input_path = './templates/waybar-colors.css'
output_path = '~/.cache/matugen/colors-waybar.css'
post_hook = 'pkill -SIGUSR2 waybar'   # reload waybar so it picks up the new colours
```

## 3. Generate a palette

```sh
matugen image ~/Pictures/wallpaper.jpg          # from a wallpaper
matugen color hex "#6750A4"                     # from one colour
matugen image wall.jpg -m light                 # light instead of dark (default: dark)
matugen image wall.jpg -t scheme-vibrant        # other styles: scheme-expressive, scheme-monochrome, ...
```

The island watches `~/.cache/matugen/colors-quickshell.json` and recolours immediately. No restart needed.

## How the island uses the palette

`extras/matugen/quickshell-colors.json` maps eight island colours to Material roles:

| Island colour | Material role | Used for |
|---|---|---|
| `bg` | `surface` | island background |
| `pill` | `surface_container_high` | cards, buttons, list rows |
| `pillHover` | `surface_container_highest` | hovered cards and buttons |
| `fill` | `primary` | active toggles, sliders, progress |
| `fillText` | `on_primary` | text and icons on `fill` |
| `text` | `on_surface` | main text |
| `subtext` | `on_surface_variant` | secondary text |
| `accent` | `error` | destructive buttons, the recording indicator, the "day ended" badge |

Two status colours, `danger` (red) and `success` (green), are derived in `Theme.qml` from `accent` and `fill`, so they shift with the theme as well.

Example for `matugen color hex "#6750A4"` in dark mode:

```json
{ "bg": "#141218", "pill": "#2b292f", "pillHover": "#36343a", "fill": "#cfbdfe",
  "fillText": "#36275d", "text": "#e6e0e9", "subtext": "#cac4cf", "accent": "#ffb4ab" }
```

## Customising

- **Change a mapping:** edit `~/.config/matugen/templates/quickshell-colors.json`. Any [matugen colour role](https://github.com/InioX/matugen/wiki) works, for example `{{colors.tertiary.default.hex}}` for `fill`. The next `matugen` run applies it.
- **Skip matugen and pick colours by hand:** write `~/.cache/matugen/colors-quickshell.json` yourself with the same eight keys (`#rrggbb` values). Missing keys keep their fallback colour. Nothing regenerates it, so it stays as you wrote it.
- **Fonts** are not part of the palette. Set them in `~/.config/island/config.json`.

## Waybar

The bundled waybar config imports `~/.cache/matugen/colors-waybar.css`.
`install.sh --waybar` creates a black and white placeholder for that file when it doesn't exist, because waybar rejects the whole stylesheet if the import is missing.
The first `matugen` run replaces it.

## Troubleshooting

- **Colours don't change:** check that `~/.cache/matugen/colors-quickshell.json` was updated (`ls -l`), and that your `config.toml` has the `[templates.quickshell]` section.
- **Waybar didn't recolour:** run `pkill -SIGUSR2 waybar`, or add the `post_hook` shown above.
- **Island stays black and white:** the JSON file is missing or not valid JSON. The island silently keeps its fallback colours.
