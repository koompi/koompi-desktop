#!/usr/bin/env bash
# The glass's edges are pixel perfect (the founder, 2026-12-17). The bar and what is cut from its glass draw the
# blurred wallpaper themselves (BarGlass.qml), cut to their shape by its antialiased coverage, and Hyprland blurs none
# of their layers: its blur went under a pixel or not, a whole pixel at a time past ignore_alpha, and with xray a round
# corner's antialiased pixels lit up into a bright, stepped rim over a dark window.
# Static: rules.lua turns Hyprland's blur off for each of those layers.
# Rendered: the shell in the repo's Hyprland nested in a headless KWin (tests/with-nested-hyprland.sh; the session:
# tests/glass-edges-session.sh), on the dusk wallpaper, a black kitty tiled under the bar. Across each far corner of
# the island (Day) and of the right panel, every row and column through the corner is read from outside in: at the
# edge, the first pixel the surface touches and the two after it, none is brighter than both its neighbours by more
# than a level (a rim), and the edge ramps up to the glass.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
RULES="$REPO_ROOT/dots/.config/hypr/hyprland/rules.lua"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=$((failed + 1)); }

for ns in bar barMenu island dock sidebarRight launchpad; do
    grep -qxF "hl.layer_rule({ match = { namespace = \"quickshell:$ns\" }, blur = false})" "$RULES" \
        || fail "rules.lua lets Hyprland blur quickshell:$ns, whose glass the shell draws"
done
(( failed )) || echo "ok   rules.lua: Hyprland blurs none of the layers whose glass the shell draws"

for tool in Hyprland hyprctl kwin_wayland dbus-run-session qs jq kitty grim magick python3; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, the glass's edges not rendered"; exit $(( failed > 0 )); }
done
[[ -f "$SHELL_ROOT/modules/common/widgets/shapes/material-shapes.js" ]] || { echo "skip: the shapes submodule is not checked out"; exit $(( failed > 0 )); }

OUT="$(mktemp -d)"
trap '(( failed )) && echo "kept $OUT" >&2 || rm -rf "$OUT"' EXIT
core=()
command -v prlimit > /dev/null 2>&1 && core=(prlimit --core=1 --)
GE_OUT="$OUT" GE_REPO="$REPO_ROOT" "${core[@]}" bash "$REPO_ROOT/tests/with-nested-hyprland.sh" bash "$REPO_ROOT/tests/glass-edges-session.sh"
rc=$?
(( rc == 77 )) && { echo "skip: Hyprland or KWin missing"; exit $(( failed > 0 )); }
(( rc == 0 )) || fail "the nested session ended with $rc"

for shot in desk island panel; do
    [[ -s "$OUT/$shot.png" ]] || { fail "no $shot shot"; continue; }
    magick "$OUT/$shot.png" -grayscale Rec709Luma -depth 8 "gray:$OUT/$shot.gray" || fail "$shot: no luma"
done
read -r W H < <(magick identify -format '%w %h' "$OUT/desk.png" 2> /dev/null)

# corners.py W H DESK SHOT SIDE: SIDE is the edge the surface hangs from beside the bar ("none" for the island, "right"
# for the panel); prints "name rims worst diagonal..." for each far corner
corners() {
    python3 -I - "$W" "$H" "$OUT/desk.gray" "$OUT/$1.gray" "$2" << 'PY'
import sys
W, H = int(sys.argv[1]), int(sys.argv[2])
desk, shot = open(sys.argv[3], "rb").read(), open(sys.argv[4], "rb").read()
side = sys.argv[5]
at = lambda img, x, y: img[y * W + x]
on = lambda x, y: abs(at(shot, x, y) - at(desk, x, y)) > 6
# the surface below the bar: rows where it covers more than 100 pixels, the widest run in each
rows = {}
for y in range(48, H):
    xs = [x for x in range(W) if on(x, y)]
    if len(xs) > 100:
        rows[y] = (xs[0], xs[-1])
if not rows:
    sys.exit("no surface")
# its foot: the lowest row of the body, before a fillet narrows it at the screen's edge
y1 = max(rows)
while y1 - 1 in rows and rows[y1 - 1][1] - rows[y1 - 1][0] > rows[y1][1] - rows[y1][0] + 30:
    y1 -= 1
mid = rows[y1 - 40] if y1 - 40 in rows else rows[y1]
far = [("bottom-left", mid[0], 1)] + ([] if side == "right" else [("bottom-right", mid[1], -1)])
R = 28
for name, cx, sx in far:
    rims, worst = 0, 0
    for axis in (0, 1):
        for i in range(R):
            pts = [(cx + sx * (j - 3), y1 - i) if axis == 0 else (cx + sx * i, y1 - (j - 3)) for j in range(R + 3)]
            pts = [(x, y) for x, y in pts if 0 <= x < W and 0 <= y < H]
            vals = [at(shot, x, y) for x, y in pts]
            k = next((j for j, p in enumerate(pts) if on(*p)), None)
            if k is None:
                continue
            for j in range(max(1, k - 1), min(len(vals) - 1, k + 3)):
                e = vals[j] - max(vals[j - 1], vals[j + 1])
                if e > 1:
                    rims += 1
                    worst = max(worst, e)
    diag = [at(shot, cx + sx * (d - 2), y1 - (d - 2)) for d in range(14)]
    print(name, rims, worst, *diag)
PY
}

check() { # $1 shot, $2 side, $3 what
    local out name rims worst diag
    out="$(corners "$1" "$2" 2>&1)" || { fail "$3: no corner read ($out)"; return; }
    while read -r name rims worst diag; do
        if [[ $rims == 0 ]]; then
            echo "ok   $3, $name corner over a dark window: no rim pixel; diagonal out->in $diag"
        else
            fail "$3, $name corner over a dark window: $rims rim pixels, the worst $worst levels over both neighbours; diagonal out->in $diag"
        fi
    done <<< "$out"
}
[[ -s "$OUT/island.gray" ]] && check island none "the island"
[[ -s "$OUT/panel.gray" ]] && check panel right "the right panel"

plain="$(sed 's/\x1b\[[0-9;]*m//g' "$OUT/qs.log" 2> /dev/null)"
errors="$(grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|is not a type|is not defined|module .* is not installed' <<< "$plain" | grep -E 'Glass|BarDropShape|BarHungShape|background/' | head -5)"
[[ -z $errors ]] || fail "the glass logged errors: $errors"

(( failed )) && exit 1
echo "ok   the glass's edges: no rim on the island's or the right panel's corners over a dark window"
