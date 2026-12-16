#!/usr/bin/env bash
# A display no rule names gets a scale for its size and the distance it is seen from (hypr/hyprland/display_scale.lua):
# a 40-inch 4K screen no longer gets "auto"'s 1, a laptop or desk monitor keeps what "auto" gave, one that reports no size
# gets 1 or, from 4K up, 1.5 instead of "auto"'s 2, Settings marks the same scale Recommended (display-scale.js) and
# `koompi display scale reset` goes back to it (koompi-displays-scale). Then, in a nested Hyprland, the config loads with it, a rule that
# names a display keeps it, and a display no rule names gets the scale.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
HYPR="$REPO_ROOT/dots/.config/hypr/hyprland"
JS="$REPO_ROOT/dots/.config/quickshell/koompi/modules/settings/display-scale.js"

command -v lua > /dev/null || { echo "skip: no lua"; exit 0; }
command -v node > /dev/null || { echo "skip: no node, Settings' recommended scale unchecked"; exit 0; }

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

# name, pixels, millimetres, the scale in 1/120 steps
CASES='14-inch 1920x1200 laptop|1920|1200|300|190|180
13-inch 2560x1600 laptop|2560|1600|286|179|240
24-inch 1080p|1920|1080|531|299|120
27-inch 1440p|2560|1440|597|336|120
27-inch 4K|3840|2160|597|336|180
32-inch 4K|3840|2160|708|398|150
34-inch 3440x1440|3440|1440|800|335|120
40-inch 4K|3840|2160|885|498|180
43-inch 4K|3840|2160|952|535|180
50-inch 4K|3840|2160|1107|623|200
55-inch 4K TV|3840|2160|1210|680|240
75-inch 4K TV|3840|2160|1650|928|240
40-inch 1080p TV|1920|1080|885|498|120
43-inch 1440p|2560|1440|952|535|120
a size given as a 16:9 aspect|3840|2160|160|90|180
4K with no size|3840|2160|0|0|180
1440p with no size|2560|1440|0|0|120
1080p with no size|1920|1080|0|0|120
1366x768 with no size|1366|768|0|0|120'

lua_out="$(CASES="$CASES" lua - "$HYPR" <<'LUA'
local set = {}
hl = { on = function() end, get_monitors = function() return {} end,
       monitor = function(spec) set[#set + 1] = spec end }
package.path = arg[1] .. "/?.lua;" .. package.path
local M = require("display_scale")
for line in os.getenv("CASES"):gmatch("[^\n]+") do
    local name, w, h, mw, mh = line:match("^([^|]+)|(%d+)|(%d+)|(%d+)|(%d+)|")
    print(name .. "|" .. (M.scale_n120(tonumber(w), tonumber(h), tonumber(mw), tonumber(mh)) or 0))
end

local function tv(extra)
    local m = { name = "HDMI-A-1", description = "LG TV 0x01", width = 3840, height = 2160,
                physical_width = 885, physical_height = 498, scale = 1 }
    for k, v in pairs(extra or {}) do m[k] = v end
    return m
end
local function check(ok, text) print((ok and "ok|" or "FAIL|") .. text) end

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })
local before = #set
M.apply(tv())
local rule = set[#set]
check(#set == before + 1 and rule.output == "desc:LG TV 0x01" and rule.scale == 1.5 and rule.mode == "preferred",
    "a 40-inch 4K display no rule names gets 1.5, by its description, at its preferred mode")
before = #set
M.apply(tv({ scale = 1.5 }))
check(#set == before, "a hotplug that already shows the scale sets nothing")
M.apply(tv({ scale = 1.5 }), true)
check(#set == before + 1, "a config load sets the rule again, since it dropped every rule")
before = #set
M.apply(tv({ is_mirror = true }), true)
check(#set == before, "a mirror is left to its source")
hl.monitor({ output = "desc:LG TV", mode = "3840x2160@60", position = "0x0", scale = 1 })
before = #set
M.apply(tv(), true)
check(#set == before, "a rule naming the display by a description prefix keeps it")
hl.monitor({ output = "DP-2", mode = "preferred", position = "auto", scale = 1 })
before = #set
M.apply(tv({ name = "DP-2", description = "Other 0x02" }), true)
check(#set == before, "a rule naming the display's port keeps it")
LUA
)" || { echo "FAIL: display_scale.lua did not run: $lua_out" >&2; exit 1; }

js_out="$(CASES="$CASES" node - "$JS" <<'NODE'
const fs = require("fs");
const lib = new Function(fs.readFileSync(process.argv[2], "utf8").replace(/^\.pragma library\s*$/m, "") + "\nreturn { recommended };")();
for (const line of process.env.CASES.split("\n")) {
    const [name, width, height, physicalWidth, physicalHeight] = line.split("|");
    console.log(name + "|" + lib.recommended({ width: +width, height: +height, physicalWidth: +physicalWidth, physicalHeight: +physicalHeight }));
}
NODE
)" || { echo "FAIL: display-scale.js did not run: $js_out" >&2; exit 1; }

while IFS='|' read -r name width height mm_w mm_h want; do
    got_jq="$(jq -n "{width: $width, height: $height, physicalWidth: $mm_w, physicalHeight: $mm_h}" | bash "$REPO_ROOT/dots/.local/bin/koompi-displays-scale" _recommended)"
    [[ $got_jq == "$want" ]] || fail "$name: scale reset goes to ${got_jq}/120, wanted $want/120 as the default gives"
    got_lua="$(grep -F -m1 "$name|" <<< "$lua_out" | cut -d'|' -f2)"
    got_js="$(grep -F -m1 "$name|" <<< "$js_out" | cut -d'|' -f2)"
    [[ $got_lua == "$want" ]] || fail "$name: the default scale is ${got_lua}/120, wanted $want/120"
    [[ $got_js == "$want" ]] || fail "$name: Settings recommends ${got_js}/120, wanted $want/120 as the default gives"
done <<< "$CASES"
while IFS='|' read -r verdict text; do
    [[ $verdict == ok ]] && echo "ok   $text" || fail "$text"
done < <(grep -E '^(ok|FAIL)\|' <<< "$lua_out")
(( failed )) || echo "ok   $(wc -l <<< "$CASES") displays: the default scale, Settings' Recommended and scale reset agree"

# In Hyprland itself: the config loads with the module, a display no rule names gets the scale, one a rule names keeps it.
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cat > "$tmp/nested.sh" <<'SH'
set -uo pipefail
for name in SCALE-1 SCALE-2; do hyprctl output create headless "$name" > /dev/null; done
for _ in $(seq 1 40); do (( $(hyprctl monitors -j | jq '[.[] | select(.name | startswith("SCALE-"))] | length') == 2 )) && break; sleep 0.25; done
hyprctl eval 'hl.monitor({output = "SCALE-2", mode = "preferred", position = "auto", scale = 1})' > /dev/null
sleep 0.5
fake() { printf 'require("hyprland.display_scale").apply({name = "%s", description = "", width = 3840, height = 2160, physical_width = 885, physical_height = 498, scale = 1}, true)' "$1"; }
hyprctl eval "$(fake SCALE-1)" > /dev/null
hyprctl eval "$(fake SCALE-2)" > /dev/null
sleep 1
hyprctl monitors -j | jq -c '[.[] | select(.name | startswith("SCALE-")) | {name, width, height, scale}]'
hyprctl configerrors 2> /dev/null | tr '\n' ' '
SH
nested="$("$REPO_ROOT/tests/with-nested-hyprland.sh" bash "$tmp/nested.sh")"
status=$?
if [[ $status == 77 ]]; then
    echo "skip: no Hyprland or kwin_wayland; the rule in Hyprland itself is unchecked"
else
    monitors_json="$(head -n 1 <<< "$nested")"
    scale_of() { jq -r --arg n "$1" '.[] | select(.name == $n) | .scale' <<< "$monitors_json" 2> /dev/null; }
    [[ $(scale_of SCALE-1) == 1.5 ]] || fail "in Hyprland a 40-inch 4K display no rule names did not get 1.5: $nested"
    [[ $(scale_of SCALE-2) == 1 ]] || fail "in Hyprland a display a rule names did not keep its scale: $nested"
    errors="$(tail -n +2 <<< "$nested" | tr -d '[:space:]')"
    [[ -z $errors ]] || fail "the config loaded with errors: $(tail -n +2 <<< "$nested")"
    (( failed )) || echo "ok   in Hyprland the config loads, a display no rule names gets 1.5 and one a rule names keeps 1"
fi

(( failed == 0 )) || exit 1
