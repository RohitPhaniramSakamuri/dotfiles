#!/usr/bin/env bash
# Updates Arch, installs the GPU drivers and laptop basics, and gives each GPU a stable name.
# Does not touch Windows, partitions or the bootloader. Usage: sudo bash 03-drivers.sh
set -euo pipefail
[ "$EUID" -eq 0 ] || { echo 'Run with: sudo bash 03-drivers.sh'; exit 1; }
[ "$(cat /sys/class/power_supply/ACAD/online)" = 1 ] || { echo 'Plug in the charger first.'; exit 1; }

pacman -Syu --needed \
  linux-headers linux-lts-headers \
  mesa lib32-mesa vulkan-radeon lib32-vulkan-radeon \
  nvidia-open-dkms nvidia-utils lib32-nvidia-utils nvidia-prime \
  power-profiles-daemon brightnessctl playerctl wireless-regdb \
  xdg-desktop-portal-hyprland xdg-desktop-portal-gtk vulkan-tools

cat > /etc/udev/rules.d/60-gpu-names.rules <<'RULES'
SUBSYSTEM=="drm", KERNEL=="card[0-9]", ATTRS{vendor}=="0x1002", ATTRS{device}=="0x150e", SYMLINK+="dri/amd-igpu"
SUBSYSTEM=="drm", KERNEL=="card[0-9]", ATTRS{vendor}=="0x10de", ATTRS{device}=="0x2d58", SYMLINK+="dri/nvidia-dgpu"
RULES

systemctl enable power-profiles-daemon.service nvidia-powerd.service

# The driver must exist for every installed kernel before it is safe to reboot
fail=0
for k in /usr/lib/modules/*/pkgbase; do
    v=$(basename "$(dirname "$k")")
    if modinfo -k "$v" nvidia >/dev/null 2>&1; then echo "OK      NVIDIA driver built for $v"
    else echo "FAILED  no NVIDIA driver for $v"; fail=1; fi
done
[ $fail = 0 ] || { echo 'Do not reboot yet. Fix the problem above first.'; exit 1; }
mkinitcpio -P
echo; echo 'All done. Reboot now.'
