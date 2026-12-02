-- Layout presets. On a 32:9 ultrawide (Samsung Odyssey G9 OLED 49", vars.ultrawide):
--
--   SUPER ALT 1   25 · 50 · 25   master centered, stacks left and right (default)
--   SUPER ALT 2   20 · 60 · 20   wider center
--   SUPER ALT 3   33 · 33 · 33   thirds
--   SUPER ALT 4   50 | 50        master left, stack right
--   SUPER ALT 5   scrolling      niri-style columns (25/33/50/67/75/100%)
--   SUPER ALT 6   dwindle        classic binary splits
--   SUPER ALT 7   33 · 33 · 17 · 17   four columns, left to right: every window is a
--                                    master, side by side (orientation top). Windows
--                                    opened later go to a row below; press again.
--
-- On other screens (laptops):
--
--   SUPER ALT 1   55 | 45        master left, stack right (default)
--   SUPER ALT 2   scrolling
--   SUPER ALT 3   dwindle
--
--   SUPER ALT Space               cycle presets
--
-- Presets apply to the active workspace only.

local vars = require("vars")

local M = {}

if vars.ultrawide then
    M.presets = {
        { name = "25 · 50 · 25", layout = "master", orientation = "center", mfact = 0.50 },
        { name = "20 · 60 · 20", layout = "master", orientation = "center", mfact = 0.60 },
        { name = "33 · 33 · 33", layout = "master", orientation = "center", mfact = 0.34 },
        { name = "50 | 50", layout = "master", orientation = "left", mfact = 0.50 },
        { name = "scrolling", layout = "scrolling" },
        { name = "dwindle", layout = "dwindle" },
        { name = "33 · 33 · 17 · 17", layout = "master", orientation = "top", mfact = 1 / 3, columns = { 1 / 3, 1 / 3, 1 / 6, 1 / 6 } },
    }
else
    M.presets = {
        { name = "55 | 45", layout = "master", orientation = "left", mfact = 0.55 },
        { name = "scrolling", layout = "scrolling" },
        { name = "dwindle", layout = "dwindle" },
    }
end

local current = {} -- workspace id -> preset index
local rules = {} -- workspace id -> workspace rule handle

-- Tiled windows of a workspace, left to right (then top to bottom)
local function tiled(ws)
    local list = {}
    for _, w in ipairs(hl.get_workspace_windows(ws) or {}) do
        if not w.floating and not w.hidden then
            table.insert(list, w)
        end
    end
    table.sort(list, function(a, b)
        if a.at.x ~= b.at.x then
            return a.at.x < b.at.x
        end
        return a.at.y < b.at.y
    end)
    return list
end

local function layoutmsg(msg)
    hl.dispatch(hl.dsp.layout(msg))
end

-- Master layout with orientation top: the masters are the windows in the top row
local function masters_in_top_row(windows)
    local top, count = math.huge, 0
    for _, w in ipairs(windows) do
        top = math.min(top, w.at.y)
    end
    for _, w in ipairs(windows) do
        if w.at.y == top then
            count = count + 1
        end
    end
    return count
end

-- Number of master windows: all of them (columns preset) or one (the others).
-- Counted with orientation top, so removemaster/addmaster never run out of windows.
local function set_masters(ws, all)
    layoutmsg("orientationtop")
    local windows = tiled(ws)
    local masters = masters_in_top_row(windows)
    if #windows < 2 then
        return
    end
    if all then
        for _ = masters + 1, #windows do
            layoutmsg("addmaster")
        end
    else
        for _ = 2, masters do
            layoutmsg("removemaster")
        end
    end
end

-- Columns side by side (all masters, orientation top): resize each window but the
-- last, left to right, to its share of the width; the window to its right gives or
-- takes the difference (smart_resizing), so the last ends up with what is left.
local function set_column_widths(ws, widths)
    local focused = hl.get_active_window()
    local windows = tiled(ws)
    local total = 0
    for _, w in ipairs(windows) do
        total = total + w.size.x
    end
    for i = 1, #windows - 1 do
        local width = widths[i]
        if not width then
            break
        end
        local w = windows[i]
        hl.dispatch(hl.dsp.focus({ window = w }))
        hl.dispatch(hl.dsp.window.resize({ x = math.floor(width * total - w.size.x), y = 0, relative = true }))
    end
    if focused then
        hl.dispatch(hl.dsp.focus({ window = focused }))
    end
end

local function notify(text)
    hl.exec_cmd("notify-send -a hyprland -t 1200 -h string:x-canonical-private-synchronous:layout 'Layout' '" .. text .. "'")
end

local function set_workspace_layout(ws, layout)
    if ws.tiled_layout == layout then
        return
    end

    if rules[ws.id] then
        rules[ws.id]:set_enabled(false)
    end
    rules[ws.id] = hl.workspace_rule({ workspace = tostring(ws.id), layout = layout })

    -- Re-setting general.layout makes Hyprland re-match workspace layouts
    hl.config({ general = { layout = "master" } })
    -- ...and do it now, so layout messages below reach the new layout
    hl.exec_scheduled_prop_refresh_immediately()
end

function M.apply(index)
    local preset = M.presets[index]
    local ws = hl.get_active_workspace()
    if not preset or not ws then
        return
    end

    set_workspace_layout(ws, preset.layout)

    if preset.layout == "master" then
        set_masters(ws, preset.columns ~= nil)
        layoutmsg("orientation" .. preset.orientation)
        layoutmsg("mfact exact " .. preset.mfact)
        if preset.columns then
            set_column_widths(ws, preset.columns)
        end
    end

    current[ws.id] = index
    notify(preset.name)
end

function M.cycle()
    local ws = hl.get_active_workspace()
    if not ws then
        return
    end
    local index = (current[ws.id] or 1) % #M.presets + 1
    M.apply(index)
end

-- Grow/shrink the focused area: master width in master, column width in scrolling
function M.resize(delta)
    local ws = hl.get_active_workspace()
    if ws and ws.tiled_layout == "scrolling" then
        hl.dispatch(hl.dsp.layout(delta > 0 and "colresize +conf" or "colresize -conf"))
    elseif ws and ws.tiled_layout == "master" then
        hl.dispatch(hl.dsp.layout(string.format("mfact %+.2f", delta)))
    else
        hl.dispatch(hl.dsp.window.resize({ x = delta * 1000, y = 0, relative = true }))
    end
end

-- Promote focused window to the big center slot (master) / center the column (scrolling)
function M.promote()
    local ws = hl.get_active_workspace()
    if ws and ws.tiled_layout == "scrolling" then
        hl.dispatch(hl.dsp.layout("center"))
    else
        hl.dispatch(hl.dsp.layout("swapwithmaster"))
    end
end

return M
