#!/bin/sh
# Install the island for the current user.
#   ./install.sh                 shell + a starter config (only if you have none)
#   ./install.sh --waybar        also install the matching waybar config (your old one is backed up)
#   ./install.sh --matugen       also install the matugen templates (your config.toml is backed up)
#   ./install.sh --no-shell      skip the shell itself (the AUR package already installed it)
# Safe to re-run. Your ~/.config/island/config.json is never overwritten.
set -eu

here=$(dirname "$(readlink -f "$0")")
cfg=${XDG_CONFIG_HOME:-$HOME/.config}
stamp=$(date +%Y%m%d-%H%M%S)
shell=1 waybar=0 matugen=0
[ -e "$here/shell.qml" ] || shell=0   # packaged copy: the package already installed the shell
for a in "$@"; do
    case $a in
        --waybar) waybar=1 ;; --matugen) matugen=1 ;; --no-shell) shell=0 ;;
        *) sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2 ;;
    esac
done

# back up a file before replacing it with a different one
put() { # put SRC DEST
    if [ -e "$2" ] && ! cmp -s "$1" "$2"; then cp -p "$2" "$2.bak-$stamp"; echo "backed up $2 -> $2.bak-$stamp"; fi
    cp "$1" "$2"
}

if [ $shell = 1 ]; then
    dest=$cfg/quickshell/island
    mkdir -p "$dest"
    cp -r "$here"/*.qml "$here"/qmldir "$here"/modules "$here"/scripts "$here"/assets "$dest"/
    echo "shell installed: $dest   (run: qs -c island)"
fi

mkdir -p "$cfg/island"
if [ -e "$cfg/island/config.json" ]; then echo "kept your config: $cfg/island/config.json"
else cp "$here/config.example.json" "$cfg/island/config.json"; echo "config created: $cfg/island/config.json"; fi

if [ $matugen = 1 ]; then
    mkdir -p "$cfg/matugen/templates"
    cp "$here/extras/matugen/quickshell-colors.json" "$here/extras/matugen/waybar-colors.css" "$cfg/matugen/templates/"
    conf=$cfg/matugen/config.toml
    backed=0; [ -e "$conf" ] || backed=1 # nothing to back up yet
    for t in quickshell waybar; do
        grep -q "^\[templates.$t\]" "$conf" 2>/dev/null && continue
        [ $backed = 0 ] && [ -e "$conf" ] && cp -p "$conf" "$conf.bak-$stamp" && backed=1
        awk -v t="$t" '$0=="[templates." t "]"{p=1} p&&$0==""{exit} p' "$here/extras/matugen/config-snippet.toml" >> "$conf"
        echo >> "$conf"
    done
    echo "matugen templates installed; generate colours with: matugen image <wallpaper>"
fi

if [ $waybar = 1 ]; then
    wb=$cfg/waybar
    mkdir -p "$wb/scripts" "$HOME/.cache/matugen"
    for f in config.jsonc style.css; do
        sed "s|~/.config/waybar|$wb|g" "$here/waybar/$f" > "$wb/.$f.new"
        put "$wb/.$f.new" "$wb/$f"; rm "$wb/.$f.new"
    done
    cp "$here"/waybar/scripts/*.sh "$wb/scripts/"
    # style.css imports this file; waybar rejects the whole stylesheet if it is missing
    [ -e "$HOME/.cache/matugen/colors-waybar.css" ] || cp "$here/waybar/colors-fallback.css" "$HOME/.cache/matugen/colors-waybar.css"
    echo "waybar config installed: $wb   (restart waybar: pkill waybar; waybar &)"
fi
