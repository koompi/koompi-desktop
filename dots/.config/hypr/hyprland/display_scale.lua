-- The scale a display gets when no rule names it.
--
-- Hyprland's "auto" goes by pixel density alone, so a 40-inch 4K screen (110 ppi)
-- gets 1, the scale of a desk monitor, though it is seen from about twice as far
-- and its text reads half the size. Here a display gets the scale that makes text
-- look as big from where a screen of its size is usually seen as a 27-inch 1440p
-- monitor does at arm's length, and never less than "auto" would give it, so a
-- laptop or a desk monitor keeps what it had.
--
-- A rule that names the display (monitors.lua, which Settings writes, or one in
-- custom/) always wins. Settings marks the same scale Recommended
-- (quickshell/koompi/modules/settings/display-scale.js, `recommended`); the two
-- are checked against each other by tests/test_display_scale_default.sh.

local M = {}

-- How far a screen is usually seen from, in metres, by its height in mm: a 14-inch
-- laptop, a 27-inch and a 32-inch monitor, a 40-inch, a 55-inch and a 75-inch TV.
M.DISTANCE = { { 190, 0.5 }, { 340, 0.7 }, { 400, 0.8 }, { 500, 1.1 }, { 685, 1.9 }, { 935, 2.6 } }
-- Pixels per inch times metres per unit of scale: a 27-inch 1440p monitor at 0.7 m
-- is 76, a 14-inch 1920x1200 laptop at 0.5 m 80.
M.REFERENCE = 80
-- The scales Settings offers, before each is fitted to the mode.
M.STEPS = { 1, 1.25, 1.5, 1.75, 2, 2.5, 3 }

local function clean(width, height, n)
    local scale = n / 120
    local w, h = width / scale, height / scale
    return w == math.floor(w) and h == math.floor(h)
end

-- Hyprland 0.57 keeps a scale whose 1/120 step divides the mode into whole pixels
-- and moves any other to the nearest step that does, up then down, 89 each way.
function M.snap(width, height, n)
    if clean(width, height, n) then
        return n
    end
    for i = 1, 89 do
        if clean(width, height, n + i) then
            return n + i
        end
        if n - i > 0 and clean(width, height, n - i) then
            return n - i
        end
    end
    return nil
end

local function distance(height_mm)
    local table_ = M.DISTANCE
    if height_mm <= table_[1][1] then
        return table_[1][2]
    end
    for i = 2, #table_ do
        local lo, hi = table_[i - 1], table_[i]
        if height_mm <= hi[1] then
            return lo[2] + (hi[2] - lo[2]) * (height_mm - lo[1]) / (hi[1] - lo[1])
        end
    end
    return table_[#table_][2]
end

-- The scale for a display of `width`x`height` pixels and `mm_w`x`mm_h` millimetres,
-- in 1/120 steps, or nil when it reports no believable size: nothing (0x0), or the
-- aspect ratio in centimetres that EDID allows instead of a size (16x9, 16x10).
function M.scale_n120(width, height, mm_w, mm_h)
    if not (width and height and mm_w and mm_h) or width <= 0 or height <= 0 then
        return nil
    end
    if math.min(mm_w, mm_h) < 100 then
        return nil
    end
    local ppi = math.sqrt(width * width + height * height) / (math.sqrt(mm_w * mm_w + mm_h * mm_h) / 25.4)
    if ppi < 20 or ppi > 600 then
        return nil
    end
    -- CMonitor::getDefaultScale, which "auto" uses
    local auto = ppi > 200 and 2 or ppi > 140 and 1.5 or 1
    local ideal = ppi * distance(math.min(mm_w, mm_h)) / M.REFERENCE
    local step = M.STEPS[1]
    for _, s in ipairs(M.STEPS) do
        if math.abs(s - ideal) < math.abs(step - ideal) then
            step = s
        end
    end
    local n = M.snap(width, height, math.floor(math.max(auto, step) * 120 + 0.5))
    return n
end

-- Port names and desc: prefixes any rule other than the catch-all has named, from
-- the config files and from `hyprctl eval` (Settings, koompi-displays) alike.
local named = {}

local function is_named(m)
    for _, key in ipairs(named) do
        if key == m.name then
            return true
        end
        if key:sub(1, 5) == "desc:" and (m.description or ""):sub(1, #key - 5) == key:sub(6) then
            return true
        end
    end
    return false
end

local set_rule = hl.monitor
hl.monitor = function(spec)
    if type(spec) == "table" and type(spec.output) == "string" and spec.output ~= "" then
        named[#named + 1] = spec.output
    end
    return set_rule(spec)
end

-- `always`: a config load drops every rule, this one included, so it is set again
-- even when the display already shows the scale; on a hotplug an equal scale means
-- the rule from earlier in the session already applied.
function M.apply(m, always)
    if not m or m.is_mirror or is_named(m) then
        return
    end
    local n = M.scale_n120(m.width, m.height, m.physical_width, m.physical_height)
    if not n then
        return
    end
    if not always and math.floor((m.scale or 0) * 120 + 0.5) == n then
        return
    end
    local desc = m.description or ""
    set_rule({
        output = desc ~= "" and ("desc:" .. desc) or m.name,
        mode = "preferred",
        position = "auto",
        scale = n / 120,
    })
end

function M.apply_all()
    for _, m in ipairs(hl.get_monitors()) do
        M.apply(m, true)
    end
end

hl.on("monitor.added", function(m)
    M.apply(m, false)
end)

return M
