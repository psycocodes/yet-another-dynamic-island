#!/bin/sh
# What your microphone sends: "mic" (normal), "device" (what the PC plays), "both" (mic + PC audio).
# Usage: mixmic.sh mic|device|both|status
# device/both build a virtual source "Island Mic" (a null sink fed by loopbacks, its monitor remapped
# as a real input) and make it the default input, so every app picks it up. "mic" removes it all and
# restores the input you had before. State: ~/.cache/island/mixmic = "<mode> <real-mic> <module ids...>"
set -u
state=$HOME/.cache/island/mixmic
mkdir -p "$(dirname "$state")"

teardown() {
    [ -s "$state" ] || return 0
    read -r _ mic mods < "$state"
    for m in $mods; do pactl unload-module "$m" 2>/dev/null; done
    [ -n "$mic" ] && pactl set-default-source "$mic" 2>/dev/null
    rm -f "$state"
}

case "${1:-status}" in
status) [ -s "$state" ] && cut -d' ' -f1 "$state" || echo mic ;;
mic)    teardown ;;
device|both)
    teardown
    mic=$(pactl get-default-source)
    spk=$(pactl get-default-sink)
    case "$spk" in island_mix*) echo "default output is the mix itself" >&2; exit 1 ;; esac
    mods=$(pactl load-module module-null-sink sink_name=island_mix \
        sink_properties=device.description=Island-Mix) || exit 1
    mods="$mods $(pactl load-module module-remap-source master=island_mix.monitor source_name=island_mic \
        source_properties=device.description=Island-Mic)"
    mods="$mods $(pactl load-module module-loopback source="$spk.monitor" sink=island_mix \
        latency_msec=30 source_dont_move=true sink_dont_move=true)"
    [ "$1" = both ] && mods="$mods $(pactl load-module module-loopback source="$mic" sink=island_mix \
        latency_msec=30 source_dont_move=true sink_dont_move=true)"
    echo "$1 $mic $mods" > "$state"
    # the source appears a moment after the module loads and WirePlumber may re-pick the default while
    # the loopbacks link up, so set it, check it stuck, and retry
    for _ in 1 2 3 4 5 6 7 8 9 10; do
        sleep 0.3
        pactl set-default-source island_mic 2>/dev/null
        sleep 0.2
        [ "$(pactl get-default-source)" = island_mic ] && break
    done ;;
*) echo "usage: $0 mic|device|both|status" >&2; exit 1 ;;
esac
