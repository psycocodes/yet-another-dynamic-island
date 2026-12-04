#!/bin/sh
# Waybar CPU: coloured strictly by usage % (matching RAM thresholds):
#   normal (white): < 75 %    warning (yellow): >= 75 %    critical (red): >= 90 %
read -r _ u1 n1 s1 i1 w1 x1 y1 z1 _ < /proc/stat; sleep 0.5
read -r _ u2 n2 s2 i2 w2 x2 y2 z2 _ < /proc/stat
busy=$(( (u2+n2+s2+x2+y2+z2) - (u1+n1+s1+x1+y1+z1) )); idle=$(( (i2+w2) - (i1+w1) ))
use=$(( busy + idle > 0 ? 100 * busy / (busy + idle) : 0 ))
t=""; for h in /sys/class/hwmon/hwmon*; do [ "$(cat "$h/name")" = k10temp ] && t=$(( $(cat "$h/temp1_input") / 1000 )) && break; done
cls=normal
[ "$use" -ge 75 ] && cls=warning
[ "$use" -ge 90 ] && cls=critical
printf '{"text":"<span size=\\"80%%\\" alpha=\\"55%%\\">CPU</span> %s%%","class":"%s","tooltip":"CPU %s%% · %s°C"}\n' "$use" "$cls" "$use" "${t:-?}"
