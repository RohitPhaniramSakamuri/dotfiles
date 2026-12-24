#!/bin/bash
# Install the login screen.        bash ~/.config/sddm-rice/install.sh        (asks for your password)
# Back to the plain one:           bash ~/.config/sddm-rice/install.sh undo
# The themes are from github.com/Darkkal44/qylock (GPL-3.0), fixed to one version. Names must match Main.qml
set -euo pipefail
THEMES=(pixel-sakura forest last-of-us man-bicycle)
COMMIT=4bf1400a0383695fb6d3e12b28c35f996a3db9a4
S=$(cd "$(dirname "$(readlink -f "$0")")" && pwd); T=/usr/share/sddm/themes/rice; C=/etc/sddm.conf.d/10-rice.conf; Q=~/.cache/qylock
[ "$(id -u)" != 0 ] || { echo 'Run this without sudo.'; exit 1; }
if [ "${1:-}" = undo ]; then sudo rm -f "$C"; echo 'OK  plain login screen from the next restart'; exit 0; fi

if [ "$(git -C "$Q" rev-parse HEAD 2>/dev/null)" != $COMMIT ]; then
    echo 'Downloading the themes (about 150 MB)...'
    mkdir -p "$Q"; git -C "$Q" init -q
    git -C "$Q" remote get-url origin >/dev/null 2>&1 || git -C "$Q" remote add origin https://github.com/Darkkal44/qylock
    git -C "$Q" sparse-checkout set --no-cone /LICENSE "${THEMES[@]/#//themes/}"
    git -C "$Q" fetch -q --depth 1 --filter=blob:none origin $COMMIT
    git -C "$Q" checkout -qf FETCH_HEAD
fi
for t in "${THEMES[@]}"; do [ -s "$Q/themes/$t/Main.qml" ] || { echo "FAILED  $t did not download"; exit 1; }; done

sudo pacman -S --needed --noconfirm qt6-5compat qt6-svg qt6-multimedia-ffmpeg
sudo rm -rf "$T.new"; sudo install -d -m755 "$T.new/qylock" /etc/sddm.conf.d
sudo install -m644 "$S"/{Main.qml,Fallback.qml,theme.conf,metadata.desktop} "$T.new/"
sudo cp -r --no-preserve=mode,ownership "$Q/LICENSE" "${THEMES[@]/#/$Q/themes/}" "$T.new/qylock/"
sudo rm -rf "$T"; sudo mv "$T.new" "$T"
# The videos play on the Radeon, so the login screen doesn't wake the RTX for them
printf '[Theme]\nCurrent=rice\nCursorTheme=Bibata-Modern-Classic\n\n[General]\nGreeterEnvironment=QT_FFMPEG_DECODING_HW_DEVICE_TYPES=vaapi,LIBVA_DRIVER_NAME=radeonsi,VK_DRIVER_FILES=/usr/share/vulkan/icd.d/radeon_icd.json,__EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json\n' | sudo tee "$C" >/dev/null
[ -d /usr/lib/qt6/qml/Qt5Compat/GraphicalEffects ] || { echo 'FAILED  qt6-5compat is missing'; exit 1; }
for t in "${THEMES[@]}"; do [ -r "$T/qylock/$t/Main.qml" ] || { echo "FAILED  $t"; exit 1; }; done
echo "OK  ${#THEMES[@]} login themes installed. Log out to see one of them"
