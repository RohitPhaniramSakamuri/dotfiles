-- Window look. Colours come from the wallpaper (rice/colors.lua is written by wallust).
package.loaded["rice.colors"] = nil
local ok, c = pcall(require, "rice.colors")
if not ok then c = { background = "rgb(1a1a1a)", foreground = "rgb(dddddd)", color11 = "rgb(33ccff)", color12 = "rgb(00ff99)", color13 = "rgb(33ccff)" } end

hl.config({
    general = {
        gaps_in = 4, gaps_out = 8, border_size = 2,
        col = { active_border = { colors = { c.color11, c.color13, c.color12 }, angle = 45 }, inactive_border = c.background },
    },
    decoration = {
        rounding = 12, rounding_power = 3,
        dim_inactive = true, dim_strength = 0.1, dim_special = 0.3,
        blur = { enabled = true, size = 4, passes = 3, noise = 0.01, popups = true, popups_ignorealpha = 0.6 },
        shadow = { enabled = true, range = 20, render_power = 4, color = 0x00000040 },
    },
    misc = { disable_hyprland_logo = true, disable_splash_rendering = true, allow_session_lock_restore = true },
})

hl.curve("decel",     { type = "bezier", points = { { 0.05, 1.15 }, { 0.1, 1 } } })
hl.curve("bounce",    { type = "bezier", points = { { 0.1, 1.2 },   { 0, 1 } } })
hl.curve("accel",     { type = "bezier", points = { { 0.3, 0 },     { 0.8, 0.15 } } })
hl.curve("expo",      { type = "bezier", points = { { 0.16, 1 },    { 0.3, 1 } } })
hl.animation({ leaf = "windows",          enabled = true, speed = 5,   bezier = "bounce", style = "gnomed" })
hl.animation({ leaf = "windowsIn",        enabled = true, speed = 5,   bezier = "bounce", style = "gnomed" })
hl.animation({ leaf = "windowsOut",       enabled = true, speed = 3,   bezier = "accel",  style = "gnomed" })
hl.animation({ leaf = "fade",             enabled = true, speed = 3,   bezier = "expo" })
hl.animation({ leaf = "layersIn",         enabled = true, speed = 3,   bezier = "bounce", style = "slide" })
hl.animation({ leaf = "layersOut",        enabled = true, speed = 1.6, bezier = "accel",  style = "slide" })
hl.animation({ leaf = "workspaces",       enabled = true, speed = 5,   bezier = "decel",  style = "slide" })
hl.animation({ leaf = "workspacesIn",     enabled = true, speed = 5,   bezier = "decel",  style = "slide" })
hl.animation({ leaf = "workspacesOut",    enabled = true, speed = 5,   bezier = "decel",  style = "slide" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 5,   bezier = "decel",  style = "slidevert" })

for _, l in ipairs({ "waybar", "rofi", "swaync-control-center", "swaync-notification-window", "swayosd", "logout_dialog" }) do
    hl.layer_rule({ match = { namespace = l }, blur = true, ignore_alpha = 0.4 })
end
hl.layer_rule({ match = { namespace = "swaync-control-center" }, animation = "slide right" })
