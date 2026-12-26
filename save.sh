#!/bin/bash
# Refresh this kit from the running system, then pack it.   bash save.sh   (no sudo needed)
# Also upload to GitHub:   bash save.sh --push
set -uo pipefail
K=$(cd "$(dirname "$(readlink -f "$0")")" && pwd); cd "$K" || exit 1
mkdir -p lists system/restore system/reference home apps/batman

# Packages. yay-debug is a build leftover; legion-kbd-rgb is built from arch-migration.
pacman -Qqen > lists/packages.txt
pacman -Qqem | grep -vE '^(yay|yay-debug|legion-kbd-rgb)$' > lists/aur.txt
pacman -Q > lists/all-versions.txt
systemctl list-unit-files --state=enabled --no-legend | awk '{print $1}' > lists/services-system.txt
systemctl --user list-unit-files --state=enabled --no-legend | awk '{print $1}' > lists/services-user.txt
{ lsblk -o NAME,SIZE,FSTYPE,LABEL,PARTLABEL,MOUNTPOINTS; echo; efibootmgr | grep -v PXE; } > system/reference/disk-layout.txt 2>/dev/null

# System files: "restore" is copied back by install.sh, "reference" only holds machine-specific files to read
sysfile() { local where=$1 f; shift; for f; do [ -r "$f" ] && install -Dm644 "$f" "system/$where$f"; done; }
sysfile restore /etc/systemd/system/battery-limit.service /etc/udev/rules.d/60-gpu-names.rules /etc/modprobe.d/legion-mic.conf /etc/modules-load.d/legion-laptop.conf /etc/legion_linux/settings.yaml
sysfile reference /etc/fstab /etc/kernel/cmdline /etc/default/grub /etc/mkinitcpio.conf /etc/mkinitcpio.d/linux.preset /etc/mkinitcpio.d/linux-lts.preset /etc/grub.d/15_uki /etc/pacman.conf /etc/pacman.d/mirrorlist /etc/systemd/zram-generator.conf /etc/locale.conf /etc/locale.gen /etc/vconsole.conf /etc/hostname /etc/hosts /etc/X11/xorg.conf.d/00-keyboard.conf

# Home files. ADD NEW RICE CONFIG HERE (paths relative to your home folder). Never add browser data, .ssh or anything with a login.
HOME_FILES=(.bashrc .bash_profile .config/hypr .config/kitty .config/systemd/user .config/mimeapps.list .config/easyeffects
  .config/waybar .config/hyprpanel .config/quickshell .config/caelestia .config/rofi .config/wofi .config/fuzzel .config/mako .config/dunst .config/swaync
  .config/nvim .config/fish .config/starship.toml .config/fastfetch .config/btop .config/cava .config/MangoHud .config/gtk-3.0 .config/gtk-4.0 .config/qt5ct .config/qt6ct .config/Kvantum
  .local/share/easyeffects .local/state/legion-kbd-rgb .local/state/caelestia
  .zshrc .config/wallust .config/waypaper .config/swayosd .config/wlogout .config/satty .config/zathura .config/ohmyposh .config/Thunar/uca.xml .config/xfce4/helpers.rc
  .config/youtube-music-theme.css .config/sddm-rice .local/bin/on-radeon Pictures/Wallpapers)
have=()
for f in "${HOME_FILES[@]}"; do [ -e "$HOME/$f" ] && have+=("$f"); done
rm -rf home.new && mkdir home.new && (cd "$HOME" && cp -a --parents "${have[@]}" "$K/home.new/") || { echo 'FAILED  home files'; exit 1; }
find home.new \( -name '*.bak*' -o -name '.git' \) -prune -exec rm -rf {} +
# Sign-in helpers that apps register for themselves are not part of the setup
sed -i '/=.*-url-handler\.desktop/d' home.new/.config/mimeapps.list
rm -rf home && mv home.new home

# Scripts as plain files. The two driver projects go in one archive for the offline copy only (.gitignore);
# install.sh downloads the exact versions in lists/sources.txt when the archive is missing
rm -rf arch-migration && mkdir arch-migration
find "$HOME/arch-migration" -maxdepth 1 -type f \( -name '*.sh' -o -name '*.ps1' -o -name '*.md' \) ! -name finish-move.sh ! -name install-tools.sh -exec cp -p {} arch-migration/ \;
v=$(for r in LenovoLegionLinux legion-kbd-rgb; do echo "$r $(git -C "$HOME/arch-migration/$r" remote get-url origin) $(git -C "$HOME/arch-migration/$r" rev-parse HEAD)"; done)
if [ ! -f sources.tar.gz ] || [ "$v" != "$(cat lists/sources.txt 2>/dev/null)" ]; then
    tar -C "$HOME/arch-migration" --exclude='legion-kbd-rgb/linux/pkg' --exclude='legion-kbd-rgb/linux/src' --exclude='__pycache__' -czf sources.tar.gz LenovoLegionLinux legion-kbd-rgb || { echo 'FAILED  driver sources'; exit 1; }
    echo "$v" > lists/sources.txt
fi
G="$HOME/.local/share/Steam/steamapps/compatdata/35140/pfx/drive_c/users/steamuser/Documents/Square Enix/Batman Arkham Asylum GOTY"
for f in BmGame/Config/BmEngine.ini BmGame/Config/UserEngine.ini; do [ -f "$G/$f" ] && cp "$G/$f" apps/batman/; done
for d in "$HOME"/.local/share/Steam/userdata/*/35140/remote; do [ -f "$d/Save0.sgd" ] && rm -rf apps/batman/SaveData && cp -r "$d" apps/batman/SaveData; done

# One archive: USB sticks (exFAT) reject some of the file names inside, so copy this file, not the folder
tar -C "$(dirname "$K")" --exclude=.git -czf "$K.tar.gz.new" "$(basename "$K")" && mv "$K.tar.gz.new" "$K.tar.gz" && gzip -t "$K.tar.gz" || { echo 'FAILED  final archive'; exit 1; }
echo "OK  $(wc -l < lists/packages.txt) packages, $(wc -l < lists/aur.txt) AUR, ${#have[@]} home items"
echo "OK  $(ls -lh "$K.tar.gz" | awk '{print $5, $9}')  <- offline copy"

[ "${1:-}" = --push ] || exit 0
# On a fresh clone, commit with GitHub's no-reply address so no real email is published
[ -n "$(git config user.email)" ] || { git config user.name "$(gh api user -q .login)" && git config user.email "$(gh api user -q '"\(.id)+\(.login)@users.noreply.github.com"')"; } || { echo 'FAILED  sign in first: gh auth login'; exit 1; }
git add -A
# Stop if something that looks like a password or key is about to be uploaded
if git diff --cached -U0 | grep -nIE '^\+.*(PRIVATE KEY-----|sk-[A-Za-z0-9]+-[A-Za-z0-9_-]{20}|gh[pousr]_[A-Za-z0-9]{20}|github_pat_|AKIA[A-Z0-9]{16}|psk=)' | grep -v 'grep -nIE'; then echo 'FAILED  the lines above look like secrets, nothing was uploaded'; exit 1; fi
if git diff --cached --quiet; then echo 'nothing new to commit'; else git commit -qm "Update setup $(date +%F)" || exit 1; fi
git push && echo 'OK  uploaded to GitHub'
