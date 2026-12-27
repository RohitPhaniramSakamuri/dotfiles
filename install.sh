#!/bin/bash
# Rebuild the setup on a fresh Arch install. Run as your normal user, never with sudo.
#   bash install.sh system    packages, settings, home files, services; then restart
#   bash install.sh hardware  after the restart, from the desktop: fans, keyboard lights, battery limit, sound
#   bash install.sh check     compare this machine with the kit; changes nothing
set -uo pipefail
K=$(cd "$(dirname "$(readlink -f "$0")")" && pwd); cd "$K" || exit 1
[ "$EUID" -ne 0 ] || { echo 'Run as your normal user, without sudo.'; exit 1; }
die() { echo "FAILED  $*"; exit 1; }
SERVICES=(bluetooth NetworkManager sddm power-profiles-daemon nvidia-powerd fstrim.timer cups.socket cups.path systemd-timesyncd battery-limit)
RICE=(bar-auto swaync swayosd cliphist hyprpolkitagent hypridle)
RGB=$HOME/arch-migration/legion-kbd-rgb/linux

# Fan driver and keyboard lights: from the offline archive, or the same exact versions from GitHub
sources() {
    if [ -f sources.tar.gz ]; then tar -C "$1" -xzf sources.tar.gz; return; fi
    local name url commit
    while read -r name url commit; do
        git clone -q "$url" "$1/$name" && git -C "$1/$name" checkout -q "$commit" || return 1
    done < lists/sources.txt
}

system() {
    [ "$(cat /sys/class/dmi/id/product_name)" = 83Q6 ] || die 'this is not the Legion 83Q6 the kit was made for'
    [ "$(id -un)" = phani ] || die 'use the username phani; saved paths depend on it'
    [ "$(cat /sys/class/power_supply/ACAD/online)" = 1 ] || die 'plug in the charger first'
    ping -c1 -W5 archlinux.org >/dev/null 2>&1 || die 'no internet; connect with: nmtui'
    echo '== Packages =='
    grep -q '^\[multilib\]' /etc/pacman.conf || sudo sed -i '/^#\[multilib\]$/,/^#Include/ s/^#//' /etc/pacman.conf
    grep -q '^\[multilib\]' /etc/pacman.conf || die 'could not enable multilib in /etc/pacman.conf'
    sudo pacman -Syu --needed $(cat lists/packages.txt) || die 'packages (a renamed or removed package? edit lists/packages.txt)'
    echo '== System settings =='
    (cd system/restore && find . -type f) | while read -r f; do sudo install -Dm644 "system/restore/$f" "/${f#./}" || exit 1; done || die 'system files'
    echo '== Home files =='
    local b; b=$HOME/before-restore-$(date +%Y%m%d-%H%M%S); mkdir -p "$b"
    (cd home && find . \( -type f -o -type l \) -printf '%P\n') | while read -r f; do [ -e "$HOME/$f" ] && (cd "$HOME" && cp -a --parents "$f" "$b/"); done
    rmdir "$b" 2>/dev/null || echo "your previous files are in $b"
    # Pictures and Videos live on the data drive when it is connected; a folder that already has files is left alone
    local d; for d in Pictures Videos; do
        [ -d "/data/$d" ] && [ ! -L "$HOME/$d" ] || continue
        rmdir "$HOME/$d" 2>/dev/null; [ -e "$HOME/$d" ] && echo "NOTE    ~/$d has files, not linked to /data/$d" || ln -s "/data/$d" "$HOME/$d"
    done
    # tar, because cp refuses to copy into a linked folder
    tar -C home -cf - . | tar -C "$HOME" --keep-directory-symlink --no-overwrite-dir -xpf - || die 'home files'
    if [ -d "$HOME/arch-migration" ]; then echo '~/arch-migration already exists, left alone'; else cp -a arch-migration "$HOME/" && sources "$HOME/arch-migration" || die 'arch-migration'; fi
    echo '== Services =='
    sudo systemctl enable "${SERVICES[@]}" || die 'services'
    echo '== AUR =='
    if ! command -v yay >/dev/null; then
        local t; t=$(mktemp -d); git clone --depth 1 https://aur.archlinux.org/yay.git "$t/yay" && (cd "$t/yay" && makepkg -si) || die 'yay'
        rm -rf "$t"
    fi
    # wlogout's signing key is kept here because key servers can hang; makepkg still checks the exact fingerprint
    gpg --import lists/wlogout-key.asc || die 'wlogout signing key'
    [ ! -s lists/aur.txt ] || yay -S --needed $(cat lists/aur.txt) || die 'AUR packages'
    echo '== Drivers =='
    local k v; for k in /usr/lib/modules/*/pkgbase; do v=$(basename "$(dirname "$k")"); modinfo -k "$v" nvidia >/dev/null 2>&1 && echo "OK      NVIDIA for $v" || die "no NVIDIA driver for $v, do not restart yet"; done
    sudo mkinitcpio -P || die 'boot images, do not restart yet'
    sudo bash arch-migration/boot-menu.sh || echo 'NOTE    boot menu left as it was; Arch still starts'
    echo; echo 'Done. Restart, log in to Hyprland, then run: bash install.sh hardware'
}

rice() {
    mkdir -p ~/Pictures/{Wallpapers,Screenshots}
    systemctl --user enable --now "${RICE[@]}"
    local k; while read -r k v; do gsettings set org.gnome.desktop.interface "$k" "$v"; done <<< $'color-scheme prefer-dark\ngtk-theme adw-gtk3-dark\nicon-theme Papirus-Dark\ncursor-theme Bibata-Modern-Classic\ncursor-size 24\nfont-name Inter 11'
    bash "$HOME/.config/sddm-rice/install.sh" || echo 'FAILED  login screen theme (the plain one still works)'
    # YouTube Music: wallpaper colours and synced lyrics. Its own folder holds your sign-in, so it is never saved in this kit
    local y="$HOME/.config/YouTube Music/config.json"
    [ -e "$y" ] || { mkdir -p "$(dirname "$y")"; printf '{"options":{"themes":["%s/.config/youtube-music-theme.css"],"hideMenu":true,"hideMenuWarned":true,"autoUpdates":false},"plugins":{"synced-lyrics":{"enabled":true}}}\n' "$HOME" > "$y"; }
}

hardware() {
    [ -n "${WAYLAND_DISPLAY:-}" ] || die 'run this from a terminal on the Hyprland desktop'
    echo '== Fans =='; sudo bash "$HOME/arch-migration/04-fans.sh" || die 'fan driver'
    echo '== Keyboard lights =='
    (cd "$RGB" && makepkg -sif --needed) || die 'keyboard lights'
    sudo udevadm control --reload; sudo udevadm trigger --subsystem-match=hidraw --action=add
    sudo systemctl daemon-reload; sudo systemctl enable --now legion-kbd-rgb-firmware.socket legion-kbd-rgb-firmware-shutdown.service
    systemctl --user daemon-reload; systemctl --user enable --now legion-kbd-rgb easyeffects
    echo '== Desktop look =='; rice
    echo '== Battery limit =='; echo Long_Life | sudo tee /sys/class/power_supply/BAT1/charge_types >/dev/null
    echo '== Microphone =='
    local s; s=$(pactl list sources short | awk '/alsa_input.pci-0000_c3_00.6/{print $2}')
    [ -n "$s" ] && pactl set-source-volume "$s" 40% && pactl set-source-mute "$s" 0 && pactl set-default-source "$s"
    echo; check
}

check() {
    local bad=0 f v m
    t() { if eval "$2" >/dev/null 2>&1; then echo "OK      $1"; else echo "FAILED  $1"; bad=1; fi; }
    m=$(comm -23 <(cat lists/packages.txt lists/aur.txt | sort) <(pacman -Qq | sort) | paste -sd' '); t "all packages installed ${m:+(missing: $m)}" '[ -z "$m" ]'
    while read -r f; do t "/${f#./}" "cmp -s 'system/restore/$f' '/${f#./}'"; done < <(cd system/restore && find . -type f)
    # Skipped: easyeffectsrc changes with the output device, the others with every wallpaper
    m=$(cd home && find . \( -type f -o -type l \) ! -name easyeffectsrc ! -name 'colors*' ! -name mimeapps.list ! -name '*.pyc' ! -name youtube-music-theme.css ! -path './.config/hypr/wallpaper' ! -path './.config/waypaper/config.ini' -printf '%P\n' | while read -r f; do [ "$(readlink "$f")" = "$(readlink "$HOME/$f")" ] && { [ -L "$f" ] || cmp -s "$f" "$HOME/$f"; } || echo "$f"; done | paste -sd' '); t "home files match the kit ${m:+(changed since: $m)}" '[ -z "$m" ]'
    for f in "${SERVICES[@]}" legion-kbd-rgb-firmware.socket legion-kbd-rgb-firmware-shutdown.service; do t "service $f" "systemctl is-enabled $f"; done
    for f in legion-kbd-rgb easyeffects "${RICE[@]}"; do t "user service $f running" "systemctl --user is-active $f"; done
    for f in /usr/lib/modules/*/pkgbase; do v=$(basename "$(dirname "$f")"); t "NVIDIA + fan drivers for $v" "modinfo -k $v nvidia && modinfo -k $v legion-laptop"; done
    t 'boot menu: Linux first, then LTS' '[ "$(grep -oE "arch-linux(-lts)?\.efi$" /etc/grub.d/15_uki | paste -sd,)" = arch-linux.efi,arch-linux-lts.efi ]'
    t 'fan sensors' 'grep -lx legion_hwmon /sys/class/hwmon/hwmon*/name'
    t 'GPU names' '[ -e /dev/dri/amd-igpu ] && [ -e /dev/dri/nvidia-dgpu ]'
    t 'battery limit' "grep -q '\[Long_Life\]' /sys/class/power_supply/BAT1/charge_types"
    t 'dead mic driver blocked' "! grep -qE '^snd_acp(70|_pci) ' /proc/modules"
    t 'Hyprland config valid' 'Hyprland --verify-config -c ~/.config/hypr/hyprland.lua'
    [ $bad = 0 ] && echo 'Everything matches the kit.' || echo 'Some items need attention (see FAILED above).'
    return $bad
}
case ${1:-} in system) system ;; hardware) hardware ;; check) check ;; *) sed -n '2,6p' "$0"; exit 2 ;; esac
