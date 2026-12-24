#!/bin/bash
# The bar is off by default (OLED). It comes on by itself when the battery is at 20% or less.
#   bar.sh toggle   Super+B: show or hide it. Your choice wins until the battery next crosses 20%
#   bar.sh watch    run by bar-auto.service
LOW=20
CAP=${BAR_CAPACITY_FILE:-/sys/class/power_supply/BAT1/capacity}
AUTO=$XDG_RUNTIME_DIR/bar-shown-by-battery   # exists while the watcher, not you, put the bar up
on() { systemctl --user is-active -q waybar; }

case ${1:-} in
toggle)
    rm -f "$AUTO"
    if on; then systemctl --user stop waybar; else systemctl --user start waybar; fi ;;
watch)
    was=normal; rm -f "$AUTO"
    while :; do
        c=$(<"$CAP") && [ -n "$c" ] && { [ "$c" -le $LOW ] && now=low || now=normal; } || now=$was
        if [ $now != $was ]; then
            if [ $now = low ]; then on || { touch "$AUTO"; systemctl --user start waybar; }
            elif [ -e "$AUTO" ]; then rm -f "$AUTO"; systemctl --user stop waybar; fi
            was=$now
        fi
        sleep "${BAR_INTERVAL:-20}"
    done ;;
*) sed -n '2,4p' "$0"; exit 2 ;;
esac
