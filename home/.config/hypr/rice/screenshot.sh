#!/bin/bash
# area: drag a box, then edit. full: whole screen, then edit.
mkdir -p ~/Pictures/Screenshots
if [ "$1" = area ]; then g=$(slurp -d) || exit 0; sleep 0.1; grim -g "$g" - | ~/.local/bin/on-radeon satty --filename -
else grim - | ~/.local/bin/on-radeon satty --filename -; fi
