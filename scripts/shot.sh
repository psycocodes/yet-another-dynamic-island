#!/bin/sh
# Screenshot for the island picker. Usage: shot.sh region|window|screen|all [edit] | annotate FILE
# Saves to ~/Screenshots, copies to the clipboard, prints the saved path (nothing if cancelled).
# "edit" opens the shot in the annotator (satty if installed, else swappy).
set -u
annotate() { # satty (modern UI) when installed, swappy otherwise
    if command -v satty >/dev/null; then setsid -f satty --filename "$1" >/dev/null 2>&1
    else setsid -f swappy -f "$1" >/dev/null 2>&1; fi
}
[ "${1:-}" = annotate ] && { annotate "$2"; exit 0; }
dir=$HOME/Screenshots
mkdir -p "$dir"
name="Screenshot $(date '+%Y-%m-%d at %H.%M.%S').png"
sleep 0.25 # let the island's picker animate away first so it isn't in the shot
case "$1" in
  region|window) hyprshot -m "$1" -o "$dir" -f "$name" -s -z >/dev/null 2>&1 ;;
  screen)        hyprshot -m output -m active -o "$dir" -f "$name" -s >/dev/null 2>&1 ;;
  all)           grim "$dir/$name" && wl-copy --type image/png < "$dir/$name" ;;
  *) echo "usage: $0 region|window|screen|all [edit]" >&2; exit 2 ;;
esac
[ -s "$dir/$name" ] || exit 1 # cancelled (Esc in the selector)
[ "${2:-}" = edit ] && annotate "$dir/$name"
echo "$dir/$name"
