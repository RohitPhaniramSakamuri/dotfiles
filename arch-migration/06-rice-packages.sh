#!/bin/bash
# Installs the apps for the rice. Changes no settings.   bash 06-rice-packages.sh   (no sudo in front)
set -uo pipefail
[ "$EUID" -ne 0 ] || { echo 'Run without sudo; it asks for your password itself.'; exit 1; }
REPO=(waybar rofi rofimoji swaync swayosd awww hyprlock hypridle hyprpicker hyprshutdown hyprpolkitagent libnotify
  grim slurp satty cliphist wl-clipboard jq
  thunar thunar-archive-plugin file-roller gvfs tumbler ffmpegthumbnailer zathura zathura-pdf-mupdf imv mpv
  zsh zsh-autosuggestions zsh-syntax-highlighting zsh-completions eza zoxide fzf fd
  nwg-look adw-gtk-theme papirus-icon-theme ttf-jetbrains-mono-nerd inter-font
  pavucontrol blueman network-manager-applet btop xdg-user-dirs)
AUR=(wallust waypaper wlogout oh-my-posh-bin bibata-cursor-theme-bin onlyoffice-bin pear-desktop-bin)
sudo pacman -Syu --needed "${REPO[@]}" || { echo 'FAILED  Arch packages'; exit 1; }
yay -S --needed "${AUR[@]}" || echo 'FAILED  something from the AUR, see below'
missing=$(comm -23 <(printf '%s\n' "${REPO[@]}" "${AUR[@]}" | sort) <(pacman -Qq | sort) | paste -sd' ')
[ -z "$missing" ] && echo 'OK  everything is installed' || { echo "MISSING  $missing"; exit 1; }
