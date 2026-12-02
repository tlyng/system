local vars = require("vars")
local layouts = require("30-layouts")

local mod = "SUPER"
local function key(k)
    return mod .. " + " .. k
end
local exec = hl.dsp.exec_cmd
local caelestia = vars.shell == "caelestia"
local noctalia = vars.shell == "noctalia"
-- Caelestia's actions are Hyprland global shortcuts it registers ("caelestia:<name>")
local shell = function(name)
    return hl.dsp.global("caelestia:" .. name)
end
-- Noctalia's are IPC commands (`noctalia msg --help`)
local noc = function(cmd)
    return exec("noctalia msg " .. cmd)
end

-- ghostty needs GL 4.3, which virgl can't provide; use kitty inside the VM
if os.getenv("MY_VM") then
    vars.terminal = "kitty"
end

---- Apps ----
hl.bind(key("RETURN"), exec(vars.terminal))
hl.bind(key("T"), exec(vars.terminal))
if caelestia then
    hl.bind(key("SPACE"), shell("launcher"))
    hl.bind(key("P"), shell("launcher"))
elseif noctalia then
    hl.bind(key("SPACE"), noc("panel-toggle launcher"))
    hl.bind(key("P"), noc("panel-toggle launcher"))
else
    hl.bind(key("SPACE"), exec(vars.launcher))
    hl.bind(key("P"), exec(vars.launcher))
end
hl.bind(key("B"), exec(vars.browser))
hl.bind(key("W"), exec(vars.browser))
hl.bind(key("SHIFT + W"), exec("firefox"))
hl.bind(key("E"), exec(vars.fileManager))
hl.bind(key("SHIFT + E"), exec(vars.terminal .. " -e yazi"))
hl.bind(key("SHIFT + B"), exec(vars.terminal .. " -e btop"))
if caelestia then
    hl.bind(key("V"), exec("pkill fuzzel || caelestia clipboard"))
    hl.bind(key("PERIOD"), exec("pkill fuzzel || caelestia emoji -p"))
elseif noctalia then
    hl.bind(key("V"), noc("panel-toggle clipboard"))
    hl.bind(key("PERIOD"), noc("panel-toggle launcher /emo"))
else
    hl.bind(key("V"), exec("walker --provider clipboard"))
    hl.bind(key("PERIOD"), exec("walker --provider symbols"))
end
hl.bind(key("SHIFT + C"), exec("hyprpicker -a"))

---- Session ----
hl.bind(key("SHIFT + Q"), hl.dsp.exit())
hl.bind(key("SHIFT + R"), hl.dsp.reload_config())
if caelestia then
    hl.bind(key("ESCAPE"), shell("lock"))
    hl.bind(key("SHIFT + ESCAPE"), shell("session")) -- power menu
    hl.bind(key("N"), shell("sidebar")) -- notifications and quick settings
    hl.bind(key("SHIFT + N"), shell("clearNotifs"), { locked = true })
    hl.bind(key("A"), shell("showall")) -- dashboard and all panels
    -- Restart the shell (e.g. after it crashed)
    hl.bind(key("CTRL + ALT + R"), exec("systemctl --user restart caelestia"))
elseif noctalia then
    hl.bind(key("ESCAPE"), noc("session lock"))
    hl.bind(key("SHIFT + ESCAPE"), noc("panel-toggle session")) -- power menu
    hl.bind(key("N"), noc("panel-toggle control-center")) -- notifications and quick settings
    hl.bind(key("SHIFT + N"), noc("notification-clear-active"), { locked = true })
    hl.bind(key("CTRL + N"), noc("notification-dnd-toggle"))
    hl.bind(key("A"), noc("panel-toggle wallpaper"))
    hl.bind(key("O"), noc("panel-toggle omerfuyar/overview:center")) -- all workspaces (plugin)
    hl.bind(key("ALT + COMMA"), noc("settings-toggle"))
    hl.bind(key("CTRL + ALT + R"), exec("systemctl --user restart noctalia"))
else
    hl.bind(key("ESCAPE"), exec("loginctl lock-session"))
    hl.bind(key("N"), exec("makoctl dismiss"))
    hl.bind(key("SHIFT + N"), exec("makoctl dismiss --all"))
    hl.bind(key("CTRL + N"), exec("makoctl mode -t do-not-disturb"))
end
hl.bind(key("ALT + N"), exec("nightlight-toggle")) -- night light (hyprsunset) on/off

---- Screenshots / recording ----
hl.bind("Print", exec("grim -g \"$(slurp)\" - | satty --filename - --output-filename ~/Pictures/Screenshots/$(date +%F_%T).png --copy-command wl-copy --early-exit"))
hl.bind("SHIFT + Print", exec("grim - | satty --filename - --output-filename ~/Pictures/Screenshots/$(date +%F_%T).png --copy-command wl-copy --early-exit"))
hl.bind(key("Print"), exec("grim -g \"$(slurp)\" - | wl-copy"))

---- Windows ----
hl.bind(key("Q"), hl.dsp.window.close())
hl.bind(key("F"), hl.dsp.window.fullscreen())
hl.bind(key("M"), hl.dsp.window.fullscreen({ mode = "maximized" }))
hl.bind(key("SHIFT + SPACE"), hl.dsp.window.float({ action = "toggle" }))
hl.bind(key("C"), hl.dsp.window.center())
hl.bind(key("SHIFT + S"), hl.dsp.window.pin())
hl.bind(key("G"), hl.dsp.group.toggle())
hl.bind(key("TAB"), function()
    layouts.promote()
end)

local dirs = {
    { "H", "left" },
    { "J", "down" },
    { "K", "up" },
    { "L", "right" },
    { "left", "left" },
    { "down", "down" },
    { "up", "up" },
    { "right", "right" },
}
for _, d in ipairs(dirs) do
    hl.bind(key(d[1]), hl.dsp.focus({ direction = d[2] }))
    hl.bind(key("SHIFT + " .. d[1]), hl.dsp.window.swap({ direction = d[2] }))
end

-- Resize: SUPER CTRL h/l changes master or column width, j/k height
hl.bind(key("CTRL + H"), function() layouts.resize(-0.05) end, { repeating = true })
hl.bind(key("CTRL + L"), function() layouts.resize(0.05) end, { repeating = true })
hl.bind(key("CTRL + K"), hl.dsp.window.resize({ x = 0, y = -60, relative = true }), { repeating = true })
hl.bind(key("CTRL + J"), hl.dsp.window.resize({ x = 0, y = 60, relative = true }), { repeating = true })
hl.bind(key("bracketleft"), function() layouts.resize(-0.05) end, { repeating = true })
hl.bind(key("bracketright"), function() layouts.resize(0.05) end, { repeating = true })

hl.bind(key("mouse:272"), hl.dsp.window.drag(), { mouse = true })
hl.bind(key("mouse:273"), hl.dsp.window.resize(), { mouse = true })

---- Layout presets (see layouts.lua) ----
for i = 1, #layouts.presets do
    hl.bind(key("ALT + " .. i), function() layouts.apply(i) end)
end
hl.bind(key("ALT + SPACE"), function() layouts.cycle() end)

---- Workspaces ----
for i = 1, 10 do
    local k = i % 10
    hl.bind(key(k), hl.dsp.focus({ workspace = i }))
    hl.bind(key("SHIFT + " .. k), hl.dsp.window.move({ workspace = i }))
    hl.bind(key("CTRL + SHIFT + " .. k), hl.dsp.window.move({ workspace = i, follow = false }))
end
hl.bind(key("mouse_down"), hl.dsp.focus({ workspace = "e+1" }))
hl.bind(key("mouse_up"), hl.dsp.focus({ workspace = "e-1" }))
hl.bind(key("COMMA"), hl.dsp.focus({ workspace = "e-1" }))
hl.bind(key("SLASH"), hl.dsp.focus({ workspace = "e+1" }))

-- Scratchpad
hl.bind(key("S"), hl.dsp.workspace.toggle_special("scratch"))
hl.bind(key("ALT + S"), hl.dsp.window.move({ workspace = "special:scratch" }))

---- Media keys (OSD: Caelestia, Noctalia or swayosd) ----
if noctalia then
    local lr = { locked = true, repeating = true }
    hl.bind("XF86AudioRaiseVolume", noc("volume-up"), lr)
    hl.bind("XF86AudioLowerVolume", noc("volume-down"), lr)
    hl.bind("XF86AudioMute", noc("volume-mute"), { locked = true })
    hl.bind("XF86AudioMicMute", noc("mic-mute"), { locked = true })
    hl.bind("XF86MonBrightnessUp", noc("brightness-up"), lr)
    hl.bind("XF86MonBrightnessDown", noc("brightness-down"), lr)
    hl.bind("XF86AudioNext", noc("media next"), { locked = true })
    hl.bind("XF86AudioPrev", noc("media previous"), { locked = true })
    hl.bind("XF86AudioPlay", noc("media toggle"), { locked = true })
    hl.bind("XF86AudioPause", noc("media toggle"), { locked = true })
    hl.bind("XF86AudioStop", noc("media stop"), { locked = true })
elseif caelestia then
    local lr = { locked = true, repeating = true }
    hl.bind("XF86AudioRaiseVolume", exec("wpctl set-mute @DEFAULT_AUDIO_SINK@ 0; wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), lr)
    hl.bind("XF86AudioLowerVolume", exec("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), lr)
    hl.bind("XF86AudioMute", exec("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true })
    hl.bind("XF86AudioMicMute", exec("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })
    hl.bind("XF86MonBrightnessUp", shell("brightnessUp"), { locked = true })
    hl.bind("XF86MonBrightnessDown", shell("brightnessDown"), { locked = true })
    hl.bind("XF86AudioNext", shell("mediaNext"), { locked = true })
    hl.bind("XF86AudioPrev", shell("mediaPrev"), { locked = true })
    hl.bind("XF86AudioPlay", shell("mediaToggle"), { locked = true })
    hl.bind("XF86AudioPause", shell("mediaToggle"), { locked = true })
    hl.bind("XF86AudioStop", shell("mediaStop"), { locked = true })
else
    hl.bind("XF86AudioRaiseVolume", exec("swayosd-client --output-volume raise"), { locked = true, repeating = true })
    hl.bind("XF86AudioLowerVolume", exec("swayosd-client --output-volume lower"), { locked = true, repeating = true })
    hl.bind("XF86AudioMute", exec("swayosd-client --output-volume mute-toggle"), { locked = true })
    hl.bind("XF86AudioMicMute", exec("swayosd-client --input-volume mute-toggle"), { locked = true })
    hl.bind("XF86MonBrightnessUp", exec("swayosd-client --brightness raise"), { locked = true, repeating = true })
    hl.bind("XF86MonBrightnessDown", exec("swayosd-client --brightness lower"), { locked = true, repeating = true })
    hl.bind("XF86AudioNext", exec("playerctl next"), { locked = true })
    hl.bind("XF86AudioPrev", exec("playerctl previous"), { locked = true })
    hl.bind("XF86AudioPlay", exec("playerctl play-pause"), { locked = true })
    hl.bind("XF86AudioPause", exec("playerctl play-pause"), { locked = true })
end
