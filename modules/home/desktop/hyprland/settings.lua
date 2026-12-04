local vars = require("vars")
local vm = os.getenv("MY_VM") ~= nil

hl.config({
    general = {
        gaps_in = 6,
        gaps_out = 12,
        border_size = 2,
        resize_on_border = true,
        layout = "master",
    },

    decoration = {
        rounding = 10,
        rounding_power = 2,
        active_opacity = 1.0,
        inactive_opacity = 0.96,
        shadow = {
            enabled = true,
            range = 12,
            render_power = 3,
        },
        blur = {
            enabled = true,
            size = 8,
            passes = 3,
            vibrancy = 0.17,
            -- frosted shell popups over the wallpaper
            popups = true,
        },
        -- Dim unfocused windows a touch; nice on a huge OLED
        dim_inactive = true,
        dim_strength = 0.08,
    },

    -- Ultrawide: center master at 50% with 25% stacks either side; a lone window
    -- sits centered instead of stretching 49" wide. Otherwise master left, 55%.
    master = {
        orientation = vars.ultrawide and "center" or "left",
        mfact = vars.ultrawide and 0.5 or 0.55,
        slave_count_for_center_master = 0,
        always_keep_position = true,
        new_status = "slave",
        new_on_top = false,
        smart_resizing = true,
    },

    -- Niri-style scrolling: layout preset SUPER ALT 5 on an ultrawide, SUPER ALT 2 elsewhere
    scrolling = {
        column_width = 0.333,
        fullscreen_on_one_column = false,
        explicit_column_widths = "0.25, 0.333, 0.5, 0.667, 0.75, 1.0",
        focus_fit_method = 1,
    },

    dwindle = {
        preserve_split = true,
    },

    input = {
        kb_layout = vars.kbLayout,
        kb_options = vars.kbOptions,
        repeat_delay = 200,
        repeat_rate = 40,
        follow_mouse = 1,
        sensitivity = 0,
        touchpad = {
            natural_scroll = true,
        },
    },

    misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        force_default_wallpaper = 0,
        focus_on_activate = true,
        -- VRR only for fullscreen apps (games/video); avoids OLED flicker on desktop
        vrr = 2,
    },

    cursor = {
        no_hardware_cursors = vm and 1 or 2,
        hide_on_key_press = true,
    },

    ecosystem = {
        no_update_news = true,
        no_donation_nag = true,
    },
})

-- Weak GPU (vars.lightEffects): no blur, shadows or inactive dimming/transparency
if vars.lightEffects then
    hl.config({
        decoration = {
            inactive_opacity = 1.0,
            dim_inactive = false,
            shadow = { enabled = false },
            blur = { enabled = false },
        },
    })
end

-- Snappy, Omarchy-ish animations
hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("almostLinear", { type = "bezier", points = { { 0.5, 0.5 }, { 0.75, 1 } } })
hl.curve("quick", { type = "bezier", points = { { 0.15, 0 }, { 0.1, 1 } } })
hl.curve("easy", { type = "spring", mass = 1, stiffness = 238.1191, damping = 24.21279333 })

hl.animation({ leaf = "global", enabled = true, speed = 10, bezier = "default" })
hl.animation({ leaf = "border", enabled = true, speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows", enabled = true, speed = 4.79, spring = "easy" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 4.1, spring = "easy", style = "popin 87%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.49, bezier = "linear", style = "popin 87%" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 1.73, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 1.46, bezier = "almostLinear" })
hl.animation({ leaf = "fade", enabled = true, speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "layers", enabled = true, speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 4, bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 1.5, bezier = "linear", style = "fade" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 1.94, bezier = "almostLinear", style = "slide" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 3, bezier = "easeOutQuint", style = "slidevert" })

hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
