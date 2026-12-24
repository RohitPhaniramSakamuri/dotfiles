#!/bin/bash
# Fans at full speed, on or off.   bash fans-max.sh [on|off|toggle|status]
# Full speed needs Lenovo's custom power mode; "off" puts the previous mode back.
L=/sys/bus/platform/devices/PNP0C09:00
H=$(dirname "$(grep -lx legion_hwmon /sys/class/hwmon/hwmon*/name 2>/dev/null)")
P=$(dirname "$(grep -lx lenovo-wmi-gamezone /sys/class/platform-profile/*/name 2>/dev/null)")
S=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/fans-max.previous-mode
[ -e "$L/fan_fullspeed" ] && [ -e "$H/fan1_input" ] && [ -e "$P/profile" ] || { echo 'Legion fan driver not found'; exit 1; }

put() { echo "$2" | sudo tee "$1" >/dev/null; }
status() { echo "full speed: $([ "$(cat $L/fan_fullspeed)" = 1 ] && echo ON || echo off) | fans $(cat "$H/fan1_input")/$(cat "$H/fan2_input") RPM | CPU $(($(cat "$H/temp1_input")/1000))C | power mode $(cat "$P/profile")"; }
off() {
    local ok=0 old
    put $L/fan_fullspeed 0 || ok=1
    old=$(cat "$S" 2>/dev/null); [ -n "$old" ] && [ "$old" != custom ] || old=balanced
    # Leave the mode alone if Fn+Q already changed it
    if [ "$(cat "$P/profile")" = custom ]; then put "$P/profile" "$old" || ok=1; fi
    sleep 1
    [ "$(cat $L/fan_fullspeed)" = 0 ] || ok=1
    [ $ok = 0 ] && rm -f "$S" || echo 'Did not switch off cleanly. Restart the laptop to reset the fans.'
    return $ok
}
on() {
    [ "$(cat $L/fan_fullspeed)" = 1 ] && { echo 'already on'; return 0; }
    [ "$(cat /sys/class/power_supply/ACAD/online)" = 1 ] || { echo 'Plug in the charger first.'; return 1; }
    cat "$P/profile" > "$S"
    trap 'echo; off; exit 1' INT TERM
    put "$P/profile" custom && sleep 3 && [ "$(cat $L/thermalmode)" = 255 ] || { echo 'custom mode was refused, undoing'; off; return 1; }
    put $L/fan_fullspeed 1 && sleep 1 && [ "$(cat $L/fan_fullspeed)" = 1 ] || { echo 'full speed was refused, undoing'; off; return 1; }
    echo 'spinning up...'; sleep 8
    trap - INT TERM
}
case ${1:-toggle} in
    on) on ;;
    off) off ;;
    toggle) if [ "$(cat $L/fan_fullspeed)" = 1 ]; then off; else on; fi ;;
    status) ;;
    *) echo 'use: on, off, toggle or status'; exit 2 ;;
esac
r=$?; status; exit $r
