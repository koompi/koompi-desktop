#!/usr/bin/env bash
# The mode a display gets when no rule names it (hypr/hyprland/display_scale.lua, `mode`): its preferred size at the fastest
# refresh that size offers, so a 1080p monitor runs 75 Hz, no TV timing, and Intel sends it full-range colour instead of the
# limited range a cheap monitor shows washed out; never another size (Hyprland's highrr gave an HDMI 1024x768@75); and a
# display with no modes listed stays on "preferred". Hotplug sets the mode even when the scale is already right.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
HYPR="$REPO_ROOT/dots/.config/hypr/hyprland"

command -v lua > /dev/null || { echo "skip: no lua"; exit 0; }

out="$(lua - "$HYPR" <<'LUA'
local set, monitors, on = {}, {}, {}
hl = { on = function(name, fn) on[name] = fn end, get_monitors = function() return monitors end,
       monitor = function(spec) set[#set + 1] = spec end }
package.path = arg[1] .. "/?.lua;" .. package.path
local M = require("display_scale")
local function check(ok, text) print((ok and "ok|" or "FAIL|") .. text) end
local function mode(w, h, r, preferred) return { width = w, height = h, refresh_rate = r, preferred = preferred } end

local HDMI = { mode(1920, 1080, 60.0, true), mode(1920, 1080, 74.99), mode(1920, 1080, 59.94), mode(1280, 1024, 75.03),
               mode(1024, 768, 75.03) }
check(M.mode({ available_modes = HDMI }) == "1920x1080@74.99", "a 1080p monitor gets 1080p at 75 Hz: " .. M.mode({ available_modes = HDMI }))
local ONLY60 = { mode(2560, 1440, 59.95, true), mode(1920, 1080, 120) }
check(M.mode({ available_modes = ONLY60 }) == "2560x1440@59.95", "a faster rate at another size is not taken: " .. M.mode({ available_modes = ONLY60 }))
check(M.mode({}) == "preferred", "a display that lists no modes stays on preferred")

-- a desk monitor whose size already gives scale 1, plugged in at its 60 Hz preferred mode, on its own (no laptop screen)
monitors = { { name = "DP-1", description = "Some 24", width = 1920, height = 1080, physical_width = 531, physical_height = 299,
               x = 0, y = 0, scale = 1, transform = 0, enabled = true, refresh_rate = 60.0, available_modes = HDMI } }
on["monitor.added"](monitors[1])
check(#set == 1 and set[1].mode == "1920x1080@74.99", "a hotplug at the right scale still gets the faster mode: " .. tostring(set[1] and set[1].mode))
set = {}
monitors[1].refresh_rate = 74.99
on["monitor.added"](monitors[1])
check(#set == 0, "a display already at that mode and scale is left alone")
LUA
)"
failed=0
while IFS='|' read -r verdict text; do
    printf '%s %s\n' "$([[ $verdict == ok ]] && echo PASS || echo FAIL)" "$text"
    [[ $verdict == ok ]] || failed=1
done <<< "$out"
[[ -n $out ]] || { echo "FAIL the lua run printed nothing"; failed=1; }
(( failed )) && exit 1
echo "ok   display mode default: the preferred size at its fastest refresh, never another size"
