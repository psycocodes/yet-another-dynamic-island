#!/bin/sh
# Prints the default output kind (speaker|wired|bt|bt-call|hdmi) now and on every change. Event-driven: no polling.
kind() {
  s=$(pactl get-default-sink 2>/dev/null)
  case $s in
    bluez_*) pactl list sinks | awk -v n="$s" '$1=="Name:"{on=($2==n)} on&&/api.bluez5.profile/{if($3~/headset|hfp|head-unit/)c=1} END{print c?"bt-call":"bt"}' ;;
    *) p=$(pactl list sinks | awk -v n="$s" '$1=="Name:"{on=($2==n)} on&&/Active Port:/{print $3; exit}')
       case $p in *headphone*) echo wired ;; *hdmi*) echo hdmi ;; *) echo speaker ;; esac ;;
  esac
}
kind
# server = default sink changed, card = profile/port change, sink new/remove = device (dis)connected. "change on sink" is skipped: it fires on every volume tick.
pactl subscribe | while read -r l; do
  case $l in *"on server"*|*"on card"*|*"'new' on sink "*|*"'remove' on sink "*) kind ;; esac
done
