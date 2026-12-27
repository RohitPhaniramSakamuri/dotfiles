#!/bin/bash
# The bar is off by default (OLED). It comes on by itself at the BAR_AT battery levels, and a warning pops up at the WARN_AT levels.
#   bar.sh toggle   Super+B: show or hide it. Your choice wins until the battery reaches the next of those levels
#   bar.sh watch    run by bar-auto.service
# The warning shows the live percentage and stays until you close it or plug in.
BAR_AT=(20 15 10 5)
WARN_AT=(15 10 5)
BAT=${BAR_BATTERY:-/sys/class/power_supply/BAT1}
AUTO=$XDG_RUNTIME_DIR/bar-shown-by-battery   # exists while the watcher, not you, put the bar up
NOTE=$XDG_RUNTIME_DIR/battery-warning-id     # the warning on screen, so a restarted watcher can remove it
on() { systemctl --user is-active -q waybar; }

count() { local c=$1 n=0 l; shift; for l; do [ "$c" -le "$l" ] && n=$((n + 1)); done; echo $n; }
# level PERCENT PREVIOUS LEVELS...: how many levels have been reached. The reading can wobble by 1%,
# so while discharging it only counts as recovered when it is 2% above a level
level() {
    local c=$1 was=$2 n; shift 2; n=$(count "$c" "$@")
    [ $discharging = 1 ] && [ "$n" -lt "$was" ] && n=$(count $((c - 2)) "$@")
    echo "$n"
}

note() {   # note PERCENT [options]: critical = no timeout, and it also shows in Do not disturb
    local c=$1 text='Plug in the charger.'; shift
    [ "$c" -le "${WARN_AT[-1]}" ] && text='Plug in now. The laptop turns itself off at 2%.'
    notify-send -a Battery -u critical -i battery-caution -h boolean:SWAYNC_BYPASS_DND:true "$@" "Battery $c%" "$text"
}
shown() { [ -n "$waiter" ] && kill -0 "$waiter" 2>/dev/null; }   # the waiter ends when the warning is closed
clear_note() {
    [ -s "$NOTE" ] && gdbus call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications \
        --method org.freedesktop.Notifications.CloseNotification "$(<"$NOTE")" >/dev/null 2>&1
    shown && kill "$waiter"; waiter=; rm -f "$NOTE"
}

watch() {
    local c s now bar=0 warned=0 last= discharging=0; waiter=
    rm -f "$AUTO"; clear_note
    while :; do
        c=$(<"$BAT/capacity"); s=$(<"$BAT/status")
        if [[ $c =~ ^[0-9]+$ ]]; then
            case $s in Discharging) discharging=1 ;; Charging|Full|'Not charging') discharging=0 ;; esac   # anything else: as before

            now=$(level "$c" $bar "${BAR_AT[@]}")
            if [ "$now" -gt $bar ]; then on || { touch "$AUTO"; systemctl --user start waybar; }
            elif [ "$now" = 0 ] && [ -e "$AUTO" ]; then rm -f "$AUTO"; systemctl --user stop waybar; fi
            bar=$now

            now=$(level "$c" $warned "${WARN_AT[@]}")
            if [ $discharging = 0 ]; then [ $warned = 0 ] || clear_note; warned=0
            elif [ "$now" -gt $warned ]; then
                clear_note; note "$c" -w -p > "$NOTE" & waiter=$!; last=$c; warned=$now
            else
                if shown && [ "$c" != "$last" ] && [ -s "$NOTE" ]; then note "$c" -r "$(<"$NOTE")"; last=$c; fi
                [ "$now" -lt $warned ] && warned=$now
            fi
        fi
        sleep "${BAR_INTERVAL:-10}"
    done
}

case ${1:-} in
toggle)
    rm -f "$AUTO"
    if on; then systemctl --user stop waybar; else systemctl --user start waybar; fi ;;
watch) watch ;;
*) sed -n '2,5p' "$0"; exit 2 ;;
esac
