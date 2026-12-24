-- The bar is off by default, see ~/.config/waybar/bar.sh. swaync, swayosd, cliphist, hypridle and the password prompt run as systemd user services instead
hl.on("hyprland.start", function()
    hl.exec_cmd("awww-daemon")
    hl.exec_cmd("sleep 1; waypaper --random")
    hl.exec_cmd("nm-applet --indicator")
    hl.exec_cmd("blueman-applet")
end)
