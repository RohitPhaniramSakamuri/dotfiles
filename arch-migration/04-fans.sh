#!/usr/bin/env bash
# Tests LenovoLegionLinux v0.2.0 read-only, then installs it via DKMS so it survives kernel updates.
# Never forces the driver and never changes a fan curve. Usage: sudo bash 04-fans.sh
set -euo pipefail
[ "$EUID" -eq 0 ] || { echo 'Run with: sudo bash 04-fans.sh'; exit 1; }
SRC="$(cd "$(dirname "$0")" && pwd)/LenovoLegionLinux/kernel_module"
NAME=LenovoLegionLinux VER=0.2.0 K=$(uname -r)
[ -f "$SRC/legion-laptop.c" ] || { echo "Driver source missing: $SRC"; exit 1; }

show() {
    local h
    for h in /sys/class/hwmon/hwmon*; do
        [ "$(cat "$h/name")" = legion_hwmon ] || continue
        for f in "$h"/fan*_input "$h"/temp*_input; do [ -e "$f" ] && echo "  $(basename "$f") ($(cat "${f%_input}_label" 2>/dev/null || true)) = $(cat "$f" 2>/dev/null || echo unreadable)"; done
        return 0
    done
    return 1
}

if ! lsmod | grep -q '^legion_laptop'; then
    echo "== Read-only test on $K =="
    T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
    cp -r "$SRC/." "$T"
    make -C "/usr/lib/modules/$K/build" M="$T" modules >"$T/log" 2>&1 || { tail -20 "$T/log"; exit 1; }
    for d in $(modinfo -F depends "$T/legion-laptop.ko" | tr , ' '); do modprobe "$d"; done
    insmod "$T/legion-laptop.ko" ec_readonly=1
    sleep 2
    dmesg | grep -i legion | tail -15
    if ! dmesg | grep -q 'Using configuration for system: T3CN' || ! show; then
        rmmod legion_laptop || true
        echo 'FAILED  laptop not recognised, nothing was installed.'; exit 1
    fi
    rmmod legion_laptop
    echo 'OK      recognised as T3CN'
fi

echo '== Installing =='
if [ ! -d "/usr/src/$NAME-$VER" ]; then
    mkdir -p "/usr/src/$NAME-$VER"
    cp -r "$SRC/." "/usr/src/$NAME-$VER/"
    sed -i "s/DKMS_VERSION/$VER/" "/usr/src/$NAME-$VER/dkms.conf"
fi
for p in /usr/lib/modules/*/pkgbase; do dkms install "$NAME/$VER" -k "$(basename "$(dirname "$p")")"; done
echo legion-laptop > /etc/modules-load.d/legion-laptop.conf
modprobe legion-laptop
sleep 2
show || { echo 'FAILED  installed but no sensors.'; exit 1; }
dkms status
echo 'All done.'
