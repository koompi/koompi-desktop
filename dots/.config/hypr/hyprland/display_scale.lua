-- The scale and the place a display gets when no rule names it.
--
-- Hyprland's "auto" goes by pixel density alone, so a 40-inch 4K screen (110 ppi)
-- gets 1, the scale of a desk monitor, though it is seen from about twice as far
-- and its text reads half the size. Here a display gets the scale that makes text
-- look as big from where a screen of its size is usually seen as a 27-inch 1440p
-- monitor does at arm's length, and never less than "auto" would give it, so a
-- laptop or a desk monitor keeps what it had.
--
-- A display that reports no believable size gets 1, or 1.5 from 4K up: "auto"
-- divides by the size, so a size of 0x0 is an endless density and a 1080p screen
-- on such a cable came up at 2, as a 960x540 desktop.
--
-- A rule that names the display (monitors.lua, which Settings writes, or one in
-- custom/) always wins. Settings marks the same scale Recommended
-- (quickshell/koompi/modules/settings/display-scale.js, `recommended`) and
-- `koompi display scale reset` goes back to it (koompi-displays-scale); the three
-- are checked against each other by tests/test_display_scale_default.sh.
--
-- The mode: the display's own size at the fastest refresh that size offers (`mode`).
-- On Intel the TV timings, 1080p at 60 among them, go out as limited-range colour,
-- which a monitor that ignores the signal for it shows washed out, black as grey; a
-- faster rate of the same size is no TV timing, so it goes out in full range.
--
-- The place: a laptop with one more display has that display above its own screen,
-- centred, the laptop's screen right under it (`arrange`). A display no rule names
-- is put there, and so is a pair whose saved places overlap or do not touch: every
-- display's rule carries a place, and the laptop's is the one it had beside the
-- display it was last arranged with.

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

-- "WxH@R" for the preferred size at its highest refresh, or "preferred" when the
-- display lists no modes.
function M.mode(m)
    local modes = type(m.available_modes) == "table" and m.available_modes or {}
    local size
    for _, md in ipairs(modes) do
        if type(md) == "table" and md.preferred then size = md; break end
    end
    if not size then return "preferred" end
    local best = size
    for _, md in ipairs(modes) do
        if type(md) == "table" and md.width == size.width and md.height == size.height
            and (md.refresh_rate or 0) > (best.refresh_rate or 0) then
            best = md
        end
    end
    return string.format("%dx%d@%.2f", best.width, best.height, best.refresh_rate or 60)
end

-- true when the display already runs `mode` (a "WxH@R" from M.mode, or "preferred")
local function runs(m, mode)
    local w, h, r = tostring(mode):match("^(%d+)x(%d+)@([%d.]+)$")
    if not w then return true end
    return tonumber(w) == m.width and tonumber(h) == m.height and math.abs((m.refresh_rate or 0) - tonumber(r)) < 0.05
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
-- in 1/120 steps. One that reports no believable size, nothing (0x0) or the aspect
-- ratio in centimetres that EDID allows instead of a size (16x9, 16x10), goes by
-- its pixels alone.
function M.scale_n120(width, height, mm_w, mm_h)
    if not (width and height) or width <= 0 or height <= 0 then
        return nil
    end
    mm_w, mm_h = mm_w or 0, mm_h or 0
    local ppi = 0
    if math.min(mm_w, mm_h) >= 100 then
        ppi = math.sqrt(width * width + height * height) / (math.sqrt(mm_w * mm_w + mm_h * mm_h) / 25.4)
    end
    if ppi < 20 or ppi > 600 then
        return M.snap(width, height, math.min(width, height) >= 2000 and 180 or 120)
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

-- Every rule other than the catch-all, by the port name or desc: prefix it names,
-- from the config files and from `hyprctl eval` (Settings, koompi-displays) alike.
local named = {}

-- the last rule that names the display, or nil
local function rule_of(m)
    for i = #named, 1, -1 do
        local key = named[i].output
        if key == m.name then
            return named[i]
        end
        if key:sub(1, 5) == "desc:" and (m.description or ""):sub(1, #key - 5) == key:sub(6) then
            return named[i]
        end
    end
    return nil
end

local set_rule = hl.monitor
hl.monitor = function(spec)
    if type(spec) == "table" and type(spec.output) == "string" and spec.output ~= "" then
        named[#named + 1] = spec
    end
    return set_rule(spec)
end

local function own_key(m)
    local desc = m.description or ""
    return desc ~= "" and ("desc:" .. desc) or m.name
end

-- `always`: a config load drops every rule, this one included, so it is set again
-- even when the display already shows the scale; on a hotplug an equal scale means
-- the rule from earlier in the session already applied.
function M.apply(m, always)
    if not m or m.is_mirror or rule_of(m) then
        return
    end
    local n = M.scale_n120(m.width, m.height, m.physical_width, m.physical_height)
    if not n then
        return
    end
    local mode = M.mode(m)
    if not always and math.floor((m.scale or 0) * 120 + 0.5) == n and runs(m, mode) then
        return
    end
    set_rule({
        output = own_key(m),
        mode = mode,
        position = "auto",
        scale = n / 120,
    })
end

-- What a display shows once its rule applies: the rule's own numbers where it gives
-- them, the display's where it does not. nil for a mirror.
local function planned(m)
    local rule, fresh = rule_of(m), false
    if not rule then
        local n = M.scale_n120(m.width, m.height, m.physical_width, m.physical_height)
        if not n then
            return nil
        end
        rule, fresh = { output = own_key(m), mode = M.mode(m), scale = n / 120 }, true
    end
    if (rule.mirror or "") ~= "" then
        return nil
    end
    local w, h = tostring(rule.mode or ""):match("^(%d+)x(%d+)")
    w, h = tonumber(w) or m.width, tonumber(h) or m.height
    if (tonumber(rule.transform) or m.transform or 0) % 2 == 1 then
        w, h = h, w
    end
    local scale = type(rule.scale) == "number" and rule.scale or m.scale or 1
    local x, y = tostring(rule.position or ""):match("^(-?%d+)x(-?%d+)$")
    return { m = m, rule = rule, fresh = fresh, scale = scale, x = tonumber(x), y = tonumber(y),
             w = math.floor(w / scale + 0.5), h = math.floor(h / scale + 0.5) }
end

local function touching(a, b)
    local over_x = math.min(a.x + a.w, b.x + b.w) - math.max(a.x, b.x)
    local over_y = math.min(a.y + a.h, b.y + b.h) - math.max(a.y, b.y)
    return (over_x == 0 and over_y > 0) or (over_y == 0 and over_x > 0)
end

local function place(d, x, y, always)
    local same = math.floor((d.m.scale or 0) * 120 + 0.5) == math.floor(d.scale * 120 + 0.5)
    if not always and same and d.m.x == x and d.m.y == y and runs(d.m, d.rule.mode) then
        return
    end
    local rule = {}
    for k, v in pairs(d.rule) do
        rule[k] = v
    end
    rule.position = x .. "x" .. y
    set_rule(rule)
end

-- true when it placed the pair, scale included, so nothing is left for `apply`
-- ponytail: a laptop and one more display only; with more, each keeps its rule
function M.arrange(always)
    local laptop, other
    for _, m in ipairs(hl.get_monitors()) do
        if not m.is_mirror and m.enabled ~= false and not (rule_of(m) or {}).disabled then
            local name = m.name or ""
            if name:match("^eDP%-") or name:match("^LVDS%-") or name:match("^DSI%-") then
                if laptop then return false end
                laptop = m
            else
                if other then return false end
                other = m
            end
        end
    end
    local below, above = laptop and planned(laptop), other and planned(other)
    if not (below and above) then
        return false
    end
    if not above.fresh and not (below.x and above.x and not touching(below, above)) then
        return false
    end
    local wide = math.max(below.w, above.w)
    place(above, math.floor((wide - above.w) / 2), 0, always)
    place(below, math.floor((wide - below.w) / 2), above.h, always)
    return true
end

function M.apply_all()
    if M.arrange(true) then
        return
    end
    for _, m in ipairs(hl.get_monitors()) do
        M.apply(m, true)
    end
end

hl.on("monitor.added", function(m)
    if not M.arrange(false) then
        M.apply(m, false)
    end
end)

return M
