#!/bin/bash
# Install the login screen theme.   bash ~/.config/sddm-rice/install.sh         (asks for your password)
# Back to the plain one:            bash ~/.config/sddm-rice/install.sh undo
set -euo pipefail
S=$(cd "$(dirname "$(readlink -f "$0")")" && pwd); T=/usr/share/sddm/themes/rice; D=/var/lib/sddm-rice; C=/etc/sddm.conf.d/10-rice.conf
[ "$(id -u)" != 0 ] || { echo 'Run this without sudo.'; exit 1; }
if [ "${1:-}" = undo ]; then sudo rm -f "$C"; echo 'OK  plain login screen from the next restart'; exit 0; fi
sudo install -d -m755 "$T" /etc/sddm.conf.d
sudo install -m644 "$S"/{Main.qml,theme.conf,metadata.desktop} "$T/"
# Only this folder belongs to you, so wallpaper changes can update the picture and colours without a password
sudo install -d -m755 -o "$(id -un)" -g "$(id -gn)" "$D"
sudo ln -sfn "$D/theme.conf.user" "$T/theme.conf.user"
[ ! -f "$S/theme.conf.user" ] || install -m644 "$S/theme.conf.user" "$D/theme.conf.user"
W=~/.config/hypr/wallpaper; [ ! -f "$W" ] || install -m644 "$(readlink -f "$W")" "$D/background"
printf '[Theme]\nCurrent=rice\nCursorTheme=Bibata-Modern-Classic\n' | sudo tee "$C" >/dev/null
for f in "$T/Main.qml" "$T/metadata.desktop" "$C"; do [ -s "$f" ] || { echo "FAILED  $f"; exit 1; }; done
echo 'OK  the new login screen shows after the next restart or log out'
