-- Layout presets. On a 32:9 ultrawide (Samsung Odyssey G9 OLED 49", vars.ultrawide):
--
--   SUPER ALT 1   25 · 50 · 25   master centered, stacks left and right (default)
--   SUPER ALT 2   20 · 60 · 20   wider center
--   SUPER ALT 3   33 · 33 · 33   thirds
--   SUPER ALT 4   50 | 50        master left, stack right
--   SUPER ALT 5   scrolling      niri-style columns (25/33/50/67/75/100%)
--   SUPER ALT 6   dwindle        classic binary splits
--   SUPER ALT 7   33 · 33 · 17 · 17   four columns, left to right (scrolling; windows
--                                    after the fourth get the default 1/3 column)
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
        { name = "33 · 33 · 17 · 17", layout = "scrolling", columns = { 1 / 3, 1 / 3, 1 / 6, 1 / 6 } },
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

-- Scrolling layout: give the workspace's columns, left to right, the preset's widths
-- (fractions of the monitor). colresize acts on the focused window's column, so
-- each column is focused in turn, then focus goes back.
local function set_column_widths(ws, widths)
    local focused = hl.get_active_window()
    local columns = {} -- x position -> a window in that column
    for _, w in ipairs(hl.get_workspace_windows(ws) or {}) do
        if not w.floating and not w.hidden then
            local x = w.at.x
            columns[x] = columns[x] or w
        end
    end
    local xs = {}
    for x in pairs(columns) do
        table.insert(xs, x)
    end
    table.sort(xs)
    for i, x in ipairs(xs) do
        local width = widths[i]
        if not width then
            break
        end
        hl.dispatch(hl.dsp.focus({ window = columns[x] }))
        hl.dispatch(hl.dsp.layout(string.format("colresize %.4f", width)))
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
        hl.dispatch(hl.dsp.layout("orientation" .. preset.orientation))
        hl.dispatch(hl.dsp.layout("mfact exact " .. preset.mfact))
    elseif preset.columns then
        set_column_widths(ws, preset.columns)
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
