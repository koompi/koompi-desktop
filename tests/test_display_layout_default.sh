#!/usr/bin/env bash
# Where a display goes when no rule places it (hypr/hyprland/display_scale.lua, `arrange`): a laptop's one other display sits
# above the laptop's own screen, centred, at the scale for its size, and the laptop's screen right under it; a saved pair that
# touches is left alone, one that overlaps or leaves a gap is put the same way
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
HYPR="$REPO_ROOT/dots/.config/hypr/hyprland"

command -v lua > /dev/null || { echo "skip: no lua"; exit 0; }

out="$(lua - "$HYPR" <<'LUA'
local set, monitors = {}, {}
hl = { on = function() end, get_monitors = function() return monitors end,
       monitor = function(spec) set[#set + 1] = spec end }
package.path = arg[1] .. "/?.lua;" .. package.path

local function check(ok, text) print((ok and "ok|" or "FAIL|") .. text) end
local function display(base, extra)
    local m = {}
    for k, v in pairs(base) do m[k] = v end
    for k, v in pairs(extra or {}) do m[k] = v end
    return m
end
local LAPTOP = { name = "eDP-1", description = "BOE 0x0CE0", width = 1920, height = 1200, physical_width = 300,
                 physical_height = 190, x = 0, y = 0, scale = 1, transform = 0, enabled = true, refresh_rate = 60.0 }
local HDMI = { name = "DP-1", description = "IPS Inc. HDMI 0000000000001", width = 1920, height = 1080, physical_width = 0,
               physical_height = 0, x = 1920, y = 0, scale = 2, transform = 0, enabled = true, refresh_rate = 60.0 }
local LAPTOP_RULE = { output = "desc:BOE 0x0CE0", mode = "1920x1200@60", position = "0x0", scale = 1, transform = 0, vrr = 1 }

-- a config load with these displays attached and these rules in the files; returns the rules the module set, by output
local function load(displays, rules, hotplug)
    package.loaded.display_scale = nil
    set, monitors = {}, displays
    hl.monitor = function(spec) set[#set + 1] = spec end
    local M = require("display_scale")
    hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })
    for _, rule in ipairs(rules) do hl.monitor(rule) end
    local before = #set
    if hotplug then
        if not M.arrange(false) then M.apply(displays[#displays], false) end
    else
        M.apply_all()
    end
    local by = { count = #set - before }
    for i = before + 1, #set do by[set[i].output] = set[i] end
    return by
end

local got = load({ display(LAPTOP), display(HDMI) }, { LAPTOP_RULE })
local top, low = got["desc:IPS Inc. HDMI 0000000000001"] or {}, got["desc:BOE 0x0CE0"] or {}
check(top.scale == 1, "a 1080p display that reports no size gets 1, where \"auto\" gave it 2: " .. tostring(top.scale))
check(top.position == "0x0" and low.position == "0x1080",
    "a display no rule names goes above the laptop's screen: " .. tostring(top.position) .. " over " .. tostring(low.position))
check(low.mode == "1920x1200@60" and low.scale == 1 and low.vrr == 1 and got.count == 2,
    "the laptop's saved rule moves whole: its mode, scale and the keys Settings does not write")

got = load({ display(LAPTOP), display(HDMI, { description = "Panasonic PT-LB306", width = 1024, height = 768, scale = 1 }) }, { LAPTOP_RULE })
top, low = got["desc:Panasonic PT-LB306"] or {}, got["desc:BOE 0x0CE0"] or {}
check(top.position == "448x0" and low.position == "0x768", "a narrower display is centred over the laptop: "
    .. tostring(top.position) .. " over " .. tostring(low.position))

got = load({ display(LAPTOP), display(HDMI, { width = 3840, height = 2160 }) }, { LAPTOP_RULE })
top, low = got["desc:IPS Inc. HDMI 0000000000001"] or {}, got["desc:BOE 0x0CE0"] or {}
check(top.scale == 1.5 and top.position == "0x0" and low.position == "320x1440",
    "a wider display has the laptop centred under it, by its size at its scale: " .. tostring(top.scale) .. " "
    .. tostring(top.position) .. " over " .. tostring(low.position))

got = load({ display(LAPTOP, { description = "" }), display(HDMI, { description = "" }) }, {})
check((got["DP-1"] or {}).position == "0x0" and (got["eDP-1"] or {}).position == "320x1080" and (got["eDP-1"] or {}).scale == 1.5,
    "with no rule at all both get their scale and place, by port when there is no description")

local saved = { output = "desc:Panasonic PT-LB306", mode = "1024x768@60", position = "0x0", scale = 1, transform = 0 }
got = load({ display(LAPTOP, { y = 1080 }), display(HDMI, { description = "Panasonic PT-LB306", width = 1024, height = 768, scale = 1, x = 0 }) },
    { saved, display(LAPTOP_RULE, { position = "0x1080" }) })
top, low = got["desc:Panasonic PT-LB306"] or {}, got["desc:BOE 0x0CE0"] or {}
check(top.position == "448x0" and low.position == "0x768" and top.mode == "1024x768@60",
    "a saved pair with a gap between them (the laptop's place was saved beside a taller display) is closed up: "
    .. tostring(top.position) .. " over " .. tostring(low.position))

got = load({ display(LAPTOP), display(HDMI, { scale = 1 }) },
    { LAPTOP_RULE, { output = "desc:IPS Inc. HDMI", mode = "1920x1080@60", position = "0x600", scale = 1, transform = 0 } })
check(got.count == 2, "a saved pair that overlaps is put above and below")

got = load({ display(LAPTOP), display(HDMI, { scale = 1 }) },
    { LAPTOP_RULE, { output = "desc:IPS Inc. HDMI", mode = "1920x1080@60", position = "1920x0", scale = 1, transform = 0 } })
check(got.count == 0, "a saved pair that touches, side by side, is left as saved")

got = load({ display(LAPTOP), display(HDMI, { scale = 1 }) },
    { LAPTOP_RULE, { output = "desc:IPS Inc. HDMI", mode = "1920x1080@60", position = "auto", scale = 1 } })
check(got.count == 0, "a rule that leaves the place to Hyprland is left to it")

got = load({ display(LAPTOP), display(HDMI), display(HDMI, { name = "DP-2", description = "Other 0x02" }) }, { LAPTOP_RULE })
check(got.count == 2 and (got["desc:Other 0x02"] or {}).position == "auto" and got["desc:BOE 0x0CE0"] == nil,
    "with three displays each keeps its rule and only the scale is set")

got = load({ display(LAPTOP), display(HDMI, { is_mirror = true }) }, { LAPTOP_RULE })
check(got.count == 0, "a mirror is left to its source")

got = load({ display(LAPTOP), display(HDMI), display(HDMI, { name = "DP-2", description = "Off 0x03" }) },
    { LAPTOP_RULE, { output = "desc:Off 0x03", disabled = true } })
check(got.count == 2 and (got["desc:BOE 0x0CE0"] or {}).position == "0x1080", "a display a rule turns off does not count as a third")

got = load({ display(LAPTOP, { y = 1080 }), display(HDMI, { x = 0, scale = 1 }) }, { LAPTOP_RULE }, true)
check(got.count == 0, "a display plugged in again that already stands there sets nothing")
got = load({ display(LAPTOP), display(HDMI) }, { LAPTOP_RULE }, true)
check(got.count == 2, "a display plugged in for the first time is placed")
LUA
)" || { echo "FAIL: display_scale.lua did not run: $out" >&2; exit 1; }

failed=0
while IFS='|' read -r verdict text; do
    if [[ $verdict == ok ]]; then echo "ok   $text"; else echo "FAIL: $text" >&2; failed=1; fi
done <<< "$out"
grep -q '^ok|' <<< "$out" || { echo "FAIL: no check ran: $out" >&2; exit 1; }
(( failed == 0 )) || exit 1
