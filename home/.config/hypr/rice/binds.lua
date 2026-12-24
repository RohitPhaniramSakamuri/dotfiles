-- Shortcuts for the rice. The older ones are still in hyprland.lua
-- Every shortcut has a description, which the shortcut map (Copilot key) reads live from Hyprland:
--     "Section: What it does | extra, search, words"      (the part after | is optional)
local mod = "SUPER"
local function run(keys, cmd, desc) hl.bind(keys, hl.dsp.exec_cmd(cmd), { description = desc }) end

run(mod .. " + B",         "~/.config/waybar/bar.sh toggle", "Bar: Show or hide the bar | waybar, panel, top, taskbar, battery")
run(mod .. " + N",         "swaync-client -t -sw", "Bar: Notifications | swaync, alerts, messages, do not disturb")
run(mod .. " + W",         "waypaper",          "Look: Pick a wallpaper | background, theme, colours, image")
run(mod .. " + CTRL + W",  "waypaper --random", "Look: Random wallpaper | background, theme, colours, shuffle")
run(mod .. " + SHIFT + S", "~/.config/hypr/rice/screenshot.sh area", "Screenshots and clipboard: Screenshot an area | capture, snip, satty, print, select")
run("Print",               "~/.config/hypr/rice/screenshot.sh full", "Screenshots and clipboard: Screenshot the whole screen | capture, satty, prtsc")
run(mod .. " + SHIFT + V", "cliphist list | rofi -dmenu -p Clipboard | cliphist decode | wl-copy", "Screenshots and clipboard: Clipboard history | paste, copied, cliphist")
run(mod .. " + period",    "rofimoji -a copy",  "Screenshots and clipboard: Pick an emoji | smiley, symbol, character")
run(mod .. " + SHIFT + C", "hyprpicker -a",     "Screenshots and clipboard: Copy a colour from the screen | color picker, eyedropper, hex")
run(mod .. " + L",         "pidof hyprlock || hyprlock", "Power: Lock the screen | hyprlock, password, away")
run(mod .. " + X",         "~/.config/wlogout/open.sh", "Power: Power menu | shut down, restart, reboot, log out, lock, wlogout")
run(mod .. " + SHIFT + P", "~/.config/hypr/rice/power-mode.sh", "Power: Switch power mode | battery, saver, balanced, performance, fan, speed")
hl.bind(mod .. " + F", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }), { description = "Windows: Fullscreen | maximise, full screen" })

-- Drawers (hidden workspaces): Super+key opens one, Super+Shift+key sends the window there
for _, k in ipairs({ "U", "I", "O" }) do
    hl.bind(mod .. " + " .. k, hl.dsp.workspace.toggle_special(k:lower()), { description = "Drawers: Spare drawers | hidden workspace, scratchpad, special" })
    hl.bind(mod .. " + SHIFT + " .. k, hl.dsp.window.move({ workspace = "special:" .. k:lower() }), { description = "Drawers: Send window to a spare drawer | move, hide, scratchpad" })
end
hl.bind(mod .. " + SHIFT + M", hl.dsp.window.move({ workspace = "special:m" }), { description = "Drawers: Send window to the music drawer | move, hide" })

-- Esc closes these small windows, which don't do it themselves. Every other app still gets Esc as normal
local esc_closes = { ["blueman-manager"] = true, ["org.pulseaudio.pavucontrol"] = true }
hl.bind("Escape", function()
    local w = hl.get_active_window()
    if w and esc_closes[w.class] then hl.dispatch(hl.dsp.window.close()) end
end, { non_consuming = true, description = "Windows: Close the Bluetooth or sound window | exit, blueman, mixer" })

-- Drawers with their own app: start the app if it isn't running, then open or close the drawer
local function app_drawer(name, class, cmd)
    local running = false
    for _, w in ipairs(hl.get_windows()) do
        if w.class == class then running = true end
    end
    if not running then hl.dispatch(hl.dsp.exec_cmd(cmd)) end
    hl.dispatch(hl.dsp.workspace.toggle_special(name))
end
function rice_music() app_drawer("m", "com.github.th-ch.youtube-music", "youtube-music") end
function rice_keys()  app_drawer("keys", "rice.keys", "GSK_RENDERER=cairo python3 ~/.config/hypr/rice/keys.py") end

hl.bind(mod .. " + M", rice_music, { description = "Drawers: Music | youtube, song, player" })
-- The Copilot key sends Super+Shift+F23, and F23 is key code 201
hl.bind(mod .. " + SHIFT + code:201", rice_keys, { description = "Bar: This shortcut map | help, keybinds, keys, cheat sheet, copilot" })
hl.bind(mod .. " + slash",            rice_keys, { description = "Bar: This shortcut map | help, keybinds, keys, cheat sheet, copilot" })
