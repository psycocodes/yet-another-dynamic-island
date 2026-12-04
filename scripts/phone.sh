#!/usr/bin/env bash
# KDE Connect helper for the island. Usage: phone.sh <action> [args]
# status prints one JSON line; the other actions act on the first paired phone.
set -u
dest=org.kde.kdeconnect
prop() { # prop <subpath> <interface> <name>
    gdbus call --session --dest $dest --object-path "/modules/kdeconnect/devices/$id$1" \
        --method org.freedesktop.DBus.Properties.Get "$2" "$3" 2>/dev/null
}
# first paired *phone* (reachable or not), so the page can show "disconnected" too
id=""
# daemon.devices(onlyReachable=false, onlyPaired=true); kdeconnect-cli takes ~2s here
for d in $(gdbus call --session --dest $dest --object-path /modules/kdeconnect --method org.kde.kdeconnect.daemon.devices false true 2>/dev/null | grep -oE "[[:alnum:]_]{16,}"); do
    t=$(gdbus call --session --dest $dest --object-path /modules/kdeconnect/devices/$d \
        --method org.freedesktop.DBus.Properties.Get org.kde.kdeconnect.device type 2>/dev/null)
    case "$t" in *phone*) id=$d; break ;; esac
done
[[ "$id" =~ ^[[:alnum:]_-]+$ ]] || id=""

case "${1:-status}" in
status)
    [ -z "$id" ] && { echo '{"id":"","reachable":false}'; exit 0; }
    name=$(prop "" org.kde.kdeconnect.device name | sed -E "s/^\(<'(.*)'>,\)$/\1/")
    reach=$(prop "" org.kde.kdeconnect.device isReachable | grep -q true && echo true || echo false)
    bat=$(prop /battery org.kde.kdeconnect.device.battery charge | grep -oE -- '-?[0-9]+' | head -1)
    chg=$(prop /battery org.kde.kdeconnect.device.battery isCharging | grep -q true && echo true || echo false)
    net=$(prop /connectivity_report org.kde.kdeconnect.device.connectivity_report cellularNetworkType | sed -E "s/^\(<'(.*)'>,\)$/\1/")
    sig=$(prop /connectivity_report org.kde.kdeconnect.device.connectivity_report cellularNetworkStrength | grep -oE -- '-?[0-9]+' | head -1)
    jq -cn --arg id "$id" --arg name "$name" --argjson reach "$reach" --arg bat "${bat:--1}" \
        --argjson chg "$chg" --arg net "$net" --arg sig "${sig:--1}" \
        '{id:$id,name:$name,reachable:$reach,battery:($bat|tonumber),charging:$chg,network:$net,signal:($sig|tonumber)}'
    ;;
ring)    kdeconnect-cli -d "$id" --ring ;;
ping)    kdeconnect-cli -d "$id" --ping-msg "Ping from $(uname -n)" ;;
clip)    kdeconnect-cli -d "$id" --send-clipboard ;;
share)   kdeconnect-cli -d "$id" --share "$2" ;; # path or URL
file)    f=$(zenity --file-selection --title="Send to phone" 2>/dev/null) && kdeconnect-cli -d "$id" --share "$f" ;;
browse)  # mount over sshfs, then open in Nautilus (the default folder handler here is an editor)
         command -v sshfs >/dev/null || { echo "Browsing needs sshfs: sudo pacman -S sshfs"; exit 3; }
         sftp() { gdbus call --session --dest $dest --object-path "/modules/kdeconnect/devices/$id/sftp" --method "org.kde.kdeconnect.device.sftp.$1"; }
         sftp mountAndWait | grep -q true || { sftp getMountError | sed -E "s/^\('(.*)',\)$/\1/"; exit 4; }
         setsid -f nautilus "$(sftp mountPoint | sed -E "s/^\('(.*)',\)$/\1/")" >/dev/null 2>&1 ;;
sms)     kdeconnect-cli -d "$id" --send-sms "$3" --destination "$2" ;; # sms <number> <text>
refresh) kdeconnect-cli --refresh ;;
restart) pkill -x kdeconnectd; sleep 0.5; kdeconnect-cli --refresh >/dev/null 2>&1 ;; # D-Bus activation starts a fresh daemon
*) echo "usage: $0 status|ring|ping|clip|share X|file|browse|sms NUM TEXT|refresh|restart" >&2; exit 1 ;;
esac
