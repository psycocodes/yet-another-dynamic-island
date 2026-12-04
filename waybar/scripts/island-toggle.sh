#!/bin/sh
# Hide/show the quickshell island. The island watches this flag file; signal 9 refreshes the waybar modules.
f=~/.cache/island/hidden
mkdir -p ~/.cache/island
[ "$(cat "$f" 2>/dev/null)" = 1 ] && echo 0 > "$f" || echo 1 > "$f"
pkill -RTMIN+9 waybar
