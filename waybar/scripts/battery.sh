#!/bin/sh
# Waybar battery: like the built-in module, plus a "saver" class (yellow) in power-saver mode.
b=/sys/class/power_supply/BAT0
[ -r "$b/capacity" ] || { echo '{"text":""}'; exit 0; }
cap=$(cat "$b/capacity"); st=$(cat "$b/status")
saver=$( [ "$(powerprofilesctl get 2>/dev/null)" = power-saver ] && echo 1 )
# green = charging/plugged, red blinking = about to die, yellow = power saver, else plain
if [ "$st" = Charging ] || [ "$st" = Full ] || [ "$st" = "Not charging" ]; then cls=charging
elif [ "$cap" -le 15 ]; then cls=critical
elif [ -n "$saver" ]; then cls=saver
else cls=normal; fi
[ "$st" = "Not charging" ] && st="Plugged in"
tip="$cap% · $st$( [ -n "$saver" ] && echo ' · Power saver')"
printf '{"text":"<span size=\\"80%%\\" alpha=\\"55%%\\">BAT</span> %s%%","class":"%s","tooltip":"%s"}\n' "$cap" "$cls" "$tip"
