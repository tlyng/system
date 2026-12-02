hl.window_rule({
    name = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({
    name = "fix-xwayland-drags",
    match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false },
    no_focus = true,
})

-- Small utility windows float centered instead of grabbing a 25% column
local floaters = {
    "^(org.pulseaudio.pavucontrol)$",
    "^(com.saivert.pwvucontrol)$",
    "^(blueman-manager)$",
    "^(nm-connection-editor)$",
    "^(org.gnome.Calculator)$",
    "^(com.gabm.satty)$",
    "^(xdg-desktop-portal-gtk)$",
    "^(hyprland-share-picker)$",
}
for i, class in ipairs(floaters) do
    hl.window_rule({
        name = "float-utility-" .. i,
        match = { class = class },
        float = true,
        center = true,
        size = "1200 800",
    })
end

hl.window_rule({
    name = "float-file-dialogs",
    match = { title = "^(Open File|Save As|Open Folder|Choose Files?|Select a File)(.*)$" },
    float = true,
    center = true,
    size = "1400 900",
})

hl.window_rule({
    name = "pip",
    match = { title = "^(Picture-in-Picture|Picture in picture)$" },
    float = true,
    pin = true,
    keep_aspect_ratio = true,
    size = "960 540",
    move = "monitor_w-990 monitor_h-570",
})

-- Blur the launcher and notifications
hl.layer_rule({ name = "blur-walker", match = { namespace = "^walker$" }, blur = true, ignore_alpha = 0.3 })
hl.layer_rule({ name = "blur-waybar", match = { namespace = "^waybar$" }, blur = true, ignore_alpha = 0.3 })
hl.layer_rule({ name = "blur-notifications", match = { namespace = "^notifications$" }, blur = true, ignore_alpha = 0.3 })
-- Caelestia: fade its panels, no animation on helper layers, blur fuzzel (clipboard/emoji)
hl.layer_rule({ name = "caelestia-panels", match = { namespace = "caelestia-(drawers|background)" }, animation = "fade" })
hl.layer_rule({ name = "caelestia-helpers", match = { namespace = "caelestia-(border-exclusion|area-picker)" }, no_anim = true })
hl.layer_rule({ name = "blur-fuzzel", match = { namespace = "^launcher$" }, blur = true, ignore_alpha = 0.3 })
-- Noctalia animates its own surfaces (Hyprland's layer animations glitch on top); blur them
hl.layer_rule({
    name = "noctalia-no-anim",
    match = { namespace = "^noctalia-(bar-.+|notification|dock|panel|attached-panel|osd|window-switcher)$" },
    no_anim = true,
})
hl.layer_rule({
    name = "noctalia-blur",
    match = { namespace = "^noctalia-(bar-.+|notification|dock|panel|attached-panel|osd|window-switcher)$" },
    blur = true,
    blur_popups = true,
    ignore_alpha = 0.5,
})
-- Noctalia's settings window
hl.window_rule({ match = { class = "dev.noctalia.Noctalia" }, float = true, size = "monitor_w*0.5625 monitor_h*0.85" })
