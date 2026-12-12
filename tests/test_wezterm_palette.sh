#!/usr/bin/env bash
# WezTerm draws on the fixed palette (scripts/colors/palette.json), dark and light.
#
# - Dark is the default whatever the system appearance: the founder's green text,
#   #00ff66, on the palette's darkest surface. Light is dark palette green on the
#   palette's light surface, chosen by the one `local scheme` line at the top.
# - No text is neutral white or grey, and ANSI 7 and 15 are green, not white.
# - Text, every ANSI colour, the selection, the cursor and the tabs reach 4.5:1 on
#   what they are drawn on (WCAG AA), in both schemes.
set -uo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
WEZTERM="$ROOT/dots/.config/wezterm/wezterm.lua"
PALETTE="$ROOT/dots/.config/quickshell/koompi/scripts/colors/palette.json"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

for tool in lua jq; do
    command -v "$tool" > /dev/null || { echo "skip: no $tool to read wezterm.lua and the palette"; exit 0; }
done

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/home"

pal() { jq -r ".$1" "$PALETTE"; }

# loads the file as wezterm would, with only what it calls stubbed; HOME is a
# throwaway so the text-size read finds nothing of the founder's
read -r -d '' CHECK <<'LUA'
package.preload.wezterm = function()
  return { config_builder = function() return {} end,
           add_to_config_reload_watch_list = function() end }
end
local config = dofile(os.getenv('WEZ_FILE'))
local c = config.colors
local bad = {}
local function say(fmt, ...) bad[#bad + 1] = string.format(fmt, ...) end
if type(c) ~= 'table' then print('no config.colors'); os.exit(1) end

local function rgb(hex)
  local r, g, b = tostring(hex):lower():match('^#(%x%x)(%x%x)(%x%x)$')
  if not r then return nil end
  return tonumber(r, 16), tonumber(g, 16), tonumber(b, 16)
end
local function lum(hex)
  local function lin(v) v = v / 255; return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4 end
  local r, g, b = rgb(hex)
  return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
end
local function ratio(a, b)
  local x, y = lum(a), lum(b)
  if x < y then x, y = y, x end
  return (x + 0.05) / (y + 0.05)
end
-- near-black text (on the cursor) is fine; white and grey text are not
local function neutral(hex)
  local r, g, b = rgb(hex)
  return math.max(r, g, b) - math.min(r, g, b) < 16 and lum(hex) > 0.03
end
local function green(hex)
  local r, g, b = rgb(hex)
  return g - math.max(r, b) >= 16
end
local function text(name, fg, bg)
  if not rgb(fg) or not rgb(bg) then say('%s: %s on %s is not #rrggbb', name, tostring(fg), tostring(bg)); return end
  if neutral(fg) then say('%s is neutral white or grey (%s)', name, fg) end
  local r = ratio(fg, bg)
  if r < 4.5 then say('%s %s on %s is %.2f:1, under 4.5', name, fg, bg, r) end
end

text('foreground', c.foreground, c.background)
text('selection_fg', c.selection_fg, c.selection_bg)
text('cursor_fg', c.cursor_fg, c.cursor_bg)
if #(c.ansi or {}) ~= 8 or #(c.brights or {}) ~= 8 then
  say('expected 8 ansi and 8 brights, got %d and %d', #(c.ansi or {}), #(c.brights or {}))
else
  for i = 1, 8 do
    text('ansi ' .. (i - 1), c.ansi[i], c.background)
    text('ansi ' .. (i + 7), c.brights[i], c.background)
  end
  for _, i in ipairs({ 7, 15 }) do
    local hex = i == 7 and c.ansi[8] or c.brights[8]
    if rgb(hex) and not green(hex) then say('ansi %d (%s) is not green-tinted', i, hex) end
  end
end
local tabs = c.tab_bar or {}
for _, k in ipairs({ 'active_tab', 'inactive_tab', 'inactive_tab_hover', 'new_tab', 'new_tab_hover' }) do
  if tabs[k] then text(k, tabs[k].fg_color, tabs[k].bg_color) else say('tab_bar.%s is missing', k) end
end

print(string.format('%s %s %s %s %s %s', c.foreground, c.background, c.cursor_bg, c.selection_bg,
  c.split, tostring(config.window_background_opacity)))
for _, line in ipairs(bad) do print('BAD ' .. line) end
os.exit(#bad == 0 and 0 or 1)
LUA

check() {
    HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/home/.config" WEZ_FILE="$1" lua -e "$CHECK" 2>&1
}

# --- dark, the shipped default ---
out="$(check "$WEZTERM")" || fail "dark scheme: $(grep '^BAD\|rror' <<< "$out" | sed 's/^BAD //' | paste -sd ';' -)"
read -r fg bg cursor selection split opacity <<< "$(head -1 <<< "$out")"
[[ "$fg" == '#00ff66' ]] || fail "dark text is $fg; the founder's word is #00ff66, green on black"
[[ "$bg" == "$(pal dark.surface_container_lowest)" ]] \
    || fail "dark background is $bg, not the palette's darkest surface $(pal dark.surface_container_lowest)"
greens=" $(pal dark.primary) $(pal dark.inverse_primary) "
for part in "cursor $cursor" "selection $selection" "split $split"; do
    [[ "$greens" == *" ${part#* } "* ]] || fail "dark ${part% *} is ${part#* }, not a palette green ($greens)"
done
echo "ok   dark: #00ff66 on $bg, cursor $cursor, selection $selection, split $split, at opacity $opacity"

# --- light, by changing the one line ---
grep -c "^local scheme = 'dark'$" "$WEZTERM" | grep -qx 1 \
    || fail "wezterm.lua has no single \"local scheme = 'dark'\" line to switch"
(( $(grep -n "^local scheme = 'dark'$" "$WEZTERM" | cut -d: -f1) <= 10 )) \
    || fail "the scheme line is not at the top of wezterm.lua, where someone opening it finds it"
sed "s/^local scheme = 'dark'$/local scheme = 'light'/" "$WEZTERM" > "$tmp/light.lua"
(( $(diff "$WEZTERM" "$tmp/light.lua" | grep -c '^>') == 1 )) || fail "switching to light changed more than one line"
out="$(check "$tmp/light.lua")" || fail "light scheme: $(grep '^BAD\|rror' <<< "$out" | sed 's/^BAD //' | paste -sd ';' -)"
read -r fg bg cursor selection split opacity <<< "$(head -1 <<< "$out")"
[[ "$bg" == "$(pal light.surface)" ]] || fail "light background is $bg, not the palette's light surface $(pal light.surface)"
[[ "$fg" == "$(pal light.primary)" ]] || fail "light text is $fg, not the palette's dark green $(pal light.primary)"
[[ "$opacity" == 1* ]] || fail "light is see-through ($opacity); over a dark wallpaper its contrast is gone"
echo "ok   light: $fg on $bg, cursor $cursor, selection $selection, opaque"

echo "ok   both schemes: no white or grey text, ANSI 7 and 15 green, every text colour at 4.5:1 or more"
