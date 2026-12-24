-- Which apps float, and where they open
for _, cls in ipairs({ "waypaper", "org.pulseaudio.pavucontrol", "blueman-manager", "nm-connection-editor", "nwg-look", "imv", "file-roller", "org.gnome.FileRoller" }) do
    hl.window_rule({ match = { class = "(?i)^(" .. cls .. ")$" }, float = true, center = true, size = "(monitor_w*0.6) (monitor_h*0.65)" })
end
hl.window_rule({ match = { class = "^(com.gabm.satty)$" }, float = true, center = true, size = "(monitor_w*0.85) (monitor_h*0.85)" })
hl.window_rule({ match = { title = "^(Picture-in-Picture)$" }, float = true, pin = true, size = "(monitor_w*0.3) (monitor_h*0.3)", move = "((monitor_w*1)-window_w-12) ((monitor_h*1)-window_h-12)" })
hl.window_rule({ match = { class = "(?i)^(thunar)$" }, opacity = "0.9 0.85" })
hl.window_rule({ match = { title = "(?i)^(File Operation Progress|Rename.*)$" }, float = true })
-- Music lives in the Super+M drawer; Super+M starts it if it is not running (see binds.lua)
hl.window_rule({ match = { class = "^(com.github.th-ch.youtube-music)$" }, workspace = "special:m silent", opacity = "0.92 0.92" })
hl.workspace_rule({ workspace = "special:m", gaps_out = 60 })
-- Shortcut map (Copilot key)
hl.window_rule({ match = { class = "^(rice.keys)$" }, workspace = "special:keys silent", float = true, center = true, size = "(monitor_w*0.6) (monitor_h*0.82)" })
