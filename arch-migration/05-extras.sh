#!/usr/bin/env bash
# Battery limit, a self-reversing fan curve test, an NPU test and keyboard RGB.
# Run as your normal user (it asks for sudo itself):  bash 05-extras.sh
set -u
[ "$EUID" -ne 0 ] || { echo 'Run WITHOUT sudo: bash 05-extras.sh'; exit 1; }
[ "$(cat /sys/class/power_supply/ACAD/online)" = 1 ] || { echo 'Plug in the charger first.'; exit 1; }
sudo -v || exit 1
declare -A R
put() { printf '%s' "$2" | sudo tee "$1" >/dev/null; }

echo; echo '== 1. Battery limit =='
C=/sys/class/power_supply/BAT1/charge_types
if put $C Long_Life && sleep 2 && grep -q '\[Long_Life\]' $C; then R[1-battery]="OK      $(cat $C)"; else R[1-battery]="FAILED  $(cat $C)"; fi

echo; echo '== 2. Fan curve test (about 20 seconds, then undone) =='
H=$(dirname "$(grep -lx legion_hwmon /sys/class/hwmon/hwmon*/name)")
P=$(dirname "$(grep -lx lenovo-wmi-gamezone /sys/class/platform-profile/*/name)")
T=/sys/bus/platform/drivers/legion/legion/thermalmode
curve() { local i; for i in 1 2 3 4 5 6 7 8 9 10; do cat "$H/pwm1_auto_point${i}_pwm"; done | paste -sd' '; }
rpm() { echo "$(cat "$H/fan1_input")/$(cat "$H/fan2_input") RPM"; }
OLD=$(cat "$P/profile") IDX='' WAS=''
undo_fan() {
    [ -n "$IDX" ] && put "$H/pwm1_auto_point${IDX}_pwm" "$WAS"
    IDX=''; put "$P/profile" "$OLD"
}
trap undo_fan EXIT; trap 'exit 1' INT TERM
fan_test() {
    local before after end i
    put "$P/profile" custom || { echo 'custom mode refused'; return 1; }
    sleep 3
    [ "$(cat $T)" = 255 ] || { echo "live mode is $(cat $T), not custom (255)"; return 1; }
    before=$(curve); echo "original: $before  ($(rpm))"
    read -ra p <<<"$before"
    for i in 0 1 2 3 4 5 6 7 8; do
        [ "${p[$i]}" -gt 0 ] && [ "${p[$i]}" -le 255 ] || { echo 'curve looks wrong, not writing'; return 1; }
        # Only ever raise a point, and only up to its neighbour: louder, never hotter
        if [ "${p[$i]}" -lt "${p[$((i+1))]}" ]; then IDX=$((i+1)); WAS=${p[$i]}; NEW=${p[$((i+1))]}; break; fi
    done
    [ -n "$IDX" ] || { echo 'curve is flat, nothing safe to change'; return 1; }
    put "$H/pwm1_auto_point${IDX}_pwm" "$NEW" || { echo 'write refused'; IDX=''; return 1; }
    sleep 1; after=$(curve); echo "raised point $IDX from $WAS to $NEW: $after"
    sleep 8; echo "fans now $(rpm)"
    put "$H/pwm1_auto_point${IDX}_pwm" "$WAS"; sleep 1; end=$(curve); echo "restored: $end"
    [ "$end" = "$before" ] && IDX='' || { echo 'curve did not restore exactly'; return 1; }
    [ "$after" != "$before" ] || { echo 'the write had no effect'; return 1; }
}
if [ -d "$H" ] && [ -d "$P" ] && fan_test; then R[2-fans]='OK      custom curve can be written and restored'; else R[2-fans]='FAILED  see above; fans stay on automatic'; fi
undo_fan; sleep 1; echo "power mode is back to: $(cat "$P/profile")"

echo; echo '== 3. NPU test =='
W=${NPU_TEST_DIR:-}   # folder holding an unpacked, matching xrt + xrt-plugin-amdxdna
if [ -n "$W" ]; then
    sudo bash -c "ulimit -l unlimited; exec setpriv --reuid=$(id -u) --regid=$(id -g) --init-groups env XILINX_XRT='$W/usr' LD_LIBRARY_PATH='$W/usr/lib' timeout 30 '$W/usr/bin/xrt-smi' examine" 2>&1 | sed -n '/Device/,$p;/ERROR/p' | tee /tmp/npu-test.txt
    grep -qiE 'NPU|Strix|RyzenAI' /tmp/npu-test.txt && R[3-npu]='OK      NPU answers' || R[3-npu]='FAILED  see above'
else R[3-npu]='SKIPPED set NPU_TEST_DIR to test the NPU'; fi

echo; echo '== 4. Keyboard RGB =='
if cd "$(dirname "$(readlink -f "$0")")/legion-kbd-rgb/linux" && makepkg -si --needed; then
    sudo udevadm control --reload
    sudo udevadm trigger --subsystem-match=hidraw --action=add
    sudo systemctl daemon-reload
    sudo systemctl enable --now legion-kbd-rgb-firmware.socket legion-kbd-rgb-firmware-shutdown.service
    systemctl --user daemon-reload
    systemctl --user enable --now legion-kbd-rgb
    sleep 4
    systemctl --user is-active --quiet legion-kbd-rgb && R[4-rgb]='OK      running, press Ctrl+Alt+B' || R[4-rgb]='FAILED  installed but not running'
else R[4-rgb]='FAILED  did not install'; fi

echo; echo '== Summary =='
for k in $(printf '%s\n' "${!R[@]}" | sort); do printf '%-11s %s\n' "$k" "${R[$k]}"; done
