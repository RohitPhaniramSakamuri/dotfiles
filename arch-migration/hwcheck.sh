#!/usr/bin/env bash
# Read-only hardware check for the Legion 5 15AGP11 (83Q6). Works on the Arch live USB and
# after install; items that need extra packages show as MISSING until installed.
# Usage: sudo bash hwcheck.sh | tee hwcheck.txt
ok()  { printf 'OK       %s\n' "$*"; }
bad() { printf 'MISSING  %s\n' "$*"; }
pci() { # id, label, expected driver
    local d drv
    for d in /sys/bus/pci/devices/*; do
        [ "$(cat "$d/vendor"):$(cat "$d/device")" = "$1" ] || continue
        drv=$(basename "$(readlink "$d/driver" 2>/dev/null)" 2>/dev/null)
        if [ "$drv" = "$3" ]; then ok "$2 -> $drv"; else bad "$2: driver '${drv:-none}', expected $3"; fi
        return
    done
    bad "$2: not on the PCI bus"
}
echo "Kernel $(uname -r) | $(cat /sys/class/dmi/id/product_version) | BIOS $(cat /sys/class/dmi/id/bios_version)"

echo; echo '== dGPU sleep (read first: later checks can wake it) =='
for d in /sys/bus/pci/devices/*; do
    [ "$(cat "$d/vendor")" = 0x10de ] && [[ "$(cat "$d/class")" == 0x03* ]] || continue
    echo "NVIDIA ${d##*/}: runtime_status=$(cat "$d/power/runtime_status") control=$(cat "$d/power/control")  (goal when idle: suspended / auto)"
done

echo; echo '== Drivers =='
pci 0x1002:0x150e 'Radeon 880M iGPU'   amdgpu
pci 0x10de:0x2d58 'RTX 5070 dGPU'      nvidia
pci 0x1022:0x17f0 'Ryzen AI NPU'       amdxdna
pci 0x10ec:0x8922 'RTL8922AE Wi-Fi 7'  rtw89_8922ae
pci 0x10ec:0x8168 'Realtek Ethernet'   r8169
pci 0x1022:0x15e3 'Realtek HD audio'   snd_hda_intel

echo; echo '== Which GPU drives which screen =='
for c in /sys/class/drm/card*-*; do
    [ -e "$c/status" ] || continue
    printf '%-20s %-13s %s\n' "${c##*/}" "$(cat "$c/status")" "$(basename "$(readlink -f "$c/device/device/driver")")"
done

echo; echo '== Features =='
[ -e /dev/accel/accel0 ] && ok 'NPU device node' || bad 'NPU device node /dev/accel/accel0'
ls /sys/class/bluetooth 2>/dev/null | grep -q hci && ok 'Bluetooth' || bad 'Bluetooth'
[ -n "$(ls /dev/video* 2>/dev/null)" ] && ok "Cameras: $(cat /sys/class/video4linux/*/name | sort -u | paste -sd,)" || bad 'Cameras'
[ -n "$(ls /sys/class/backlight 2>/dev/null)" ] && ok "Backlight: $(ls /sys/class/backlight | paste -sd,)" || bad 'Backlight control'
[ -e /dev/tpmrm0 ] && ok 'TPM 2.0' || bad 'TPM 2.0'
[ -e /sys/firmware/acpi/platform_profile ] && ok "Power modes: $(cat /sys/firmware/acpi/platform_profile_choices) (now $(cat /sys/firmware/acpi/platform_profile))" || bad 'Power modes (platform_profile)'
grep -qs 048D /sys/bus/hid/devices/*/uevent && ok 'Keyboard RGB controller 048D:C615' || bad 'Keyboard RGB controller'
echo "Sleep modes: $(cat /sys/power/mem_sleep)   (s2idle is the only one this firmware offers)"
echo "CPU scaling: $(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_driver 2>/dev/null)   (goal: amd-pstate-epp)"
found=0
for h in /sys/class/hwmon/hwmon*; do
    for f in "$h"/fan*_input; do [ -e "$f" ] && found=1 && ok "Fan: $(cat "$h/name") $(basename "$f") = $(cat "$f" 2>/dev/null) RPM"; done
done
[ $found = 1 ] || bad 'Fan sensors'
echo; echo '== Kernel errors about this hardware =='
dmesg --level=err,warn 2>/dev/null | grep -iE 'amdgpu|nvidia|nvrm|xdna|rtw89|bluetooth|snd|legion|lenovo|firmware' | tail -n 30
