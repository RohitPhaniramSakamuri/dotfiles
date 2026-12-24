#!/usr/bin/env bash
# Suspends the laptop, then reports battery drain, real deep-sleep time and what still works.
# Usage: bash sleep-test.sh     (--check runs the checks without sleeping)
B=/sys/class/power_supply/BAT1 G=/sys/bus/pci/devices/0000:c2:00.0
charge() { cat $B/energy_now 2>/dev/null; }
checks() {
    ip route get 1.1.1.1 >/dev/null 2>&1 && ping -c1 -W5 archlinux.org >/dev/null 2>&1 && echo 'OK      internet' || echo 'FAILED  internet'
    bluetoothctl show 2>/dev/null | grep -q 'Powered: yes' && echo 'OK      Bluetooth' || echo 'OFF     Bluetooth'
    wpctl inspect @DEFAULT_AUDIO_SINK@ >/dev/null 2>&1 && echo 'OK      sound device' || echo 'FAILED  sound device'
    [ "$(cat /sys/class/drm/card*-eDP-1/status)" = connected ] && echo 'OK      screen' || echo 'FAILED  screen'
    echo "        RTX before being used: $(cat $G/power/runtime_status)"
    timeout 20 nvidia-smi -L >/dev/null 2>&1 && echo 'OK      RTX wakes for apps' || echo 'FAILED  RTX does not respond'
}
[ "$1" = --check ] && { checks; exit; }
[ "$(cat /sys/class/power_supply/ACAD/online)" = 0 ] || { echo 'Unplug the charger first, so battery drain can be measured.'; exit 1; }
e1=$(charge); t1=$(date +%s); ok1=$(cat /sys/power/suspend_stats/success)
echo 'Going to sleep. Wait 10+ minutes, then wake it with the power button.'; sleep 3
systemctl suspend || exit 1
for _ in $(seq 60); do sleep 1; [ "$(cat /sys/power/suspend_stats/success)" != "$ok1" ] && break; done
[ "$(cat /sys/power/suspend_stats/success)" != "$ok1" ] || { echo "FAILED  it never slept (last failure: $(cat /sys/power/suspend_stats/last_failed_dev))"; exit 1; }
sleep 10
e2=$(charge); t2=$(date +%s); hw=$(cat /sys/power/suspend_stats/last_hw_sleep 2>/dev/null || echo 0)
awk -v a="$e1" -v b="$e2" -v s=$((t2-t1)) -v h="$hw" -v f="$(cat $B/energy_full)" 'BEGIN{printf "Elapsed %.1f min, deep sleep %.1f min (%.0f%%)\nUsed %.2f Wh = %.2f W average, about %.1f%% battery per 8 hours\n", s/60, h/6e7, h/1e4/s, (a-b)/1e6, (a-b)/1e6/(s/3600), (a-b)/f*100*8*3600/s}'
checks
