#!/bin/sh
# Session/power actions for the island. Usage: power.sh lock|sleep|logout|reboot|poweroff|windows|windows-ready
case "$1" in
  lock)     loginctl lock-session ;;
  sleep)    loginctl lock-session; sleep 1; systemctl suspend ;;
  logout)   hyprctl dispatch 'hl.dsp.exit()' ;;
  reboot)   systemctl reboot ;;
  poweroff) systemctl poweroff ;;
  # boots Windows once (GRUB then goes back to the normal default); needs setup-windows-reboot.sh run once
  windows)  sudo -n /usr/local/bin/island-reboot-windows && systemctl reboot ;;
  windows-ready) [ -x /usr/local/bin/island-reboot-windows ] ;; # set up? (a sudo -l probe would spam the auth log)
  *) echo "usage: $0 lock|sleep|logout|reboot|poweroff|windows|windows-ready" >&2; exit 1 ;;
esac
