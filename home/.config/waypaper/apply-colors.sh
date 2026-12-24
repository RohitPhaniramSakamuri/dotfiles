#!/bin/bash
# Runs after every wallpaper change: recolour everything from the new image
[ -f "$1" ] || exit 1
wallust run -q -s "$1" || { notify-send 'Colours not changed' "wallust could not read $(basename "$1")"; exit 1; }
ln -sfn "$1" ~/.config/hypr/wallpaper
hyprctl reload config-only >/dev/null
pkill -USR1 -x kitty
pkill -USR2 -x waybar
swaync-client -rs >/dev/null 2>&1
systemctl --user restart swayosd
# Login screen (SDDM cannot read the home folder, so it gets copies)
L=/var/lib/sddm-rice
if [ -w $L ]; then
    cp "$1" $L/background.new && chmod 644 $L/background.new && mv $L/background.new $L/background
    install -m644 ~/.config/sddm-rice/theme.conf.user $L/theme.conf.user
fi
exit 0
