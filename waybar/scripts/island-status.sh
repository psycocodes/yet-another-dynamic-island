#!/bin/sh
# usage: island-status.sh button|clock
# button: notch icon for the toggle. clock: the time, only while the island is hidden (empty = module hidden).
hidden=$( [ "$(cat ~/.cache/island/hidden 2>/dev/null)" = 1 ] && echo 1 || echo 0 )
case "$1" in
  button) [ $hidden = 1 ] && printf '{"text":"󰘕","class":"hidden","tooltip":"Show the island"}\n' \
                          || printf '{"text":"󰘖","class":"shown","tooltip":"Hide the island"}\n' ;;
  clock)  [ $hidden = 1 ] && printf '{"text":"%s"}\n' "$(date '+%a %d  %H:%M')" || printf '{"text":""}\n' ;;
esac
