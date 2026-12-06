#!/usr/bin/env bash
# The colours are one fixed palette (scripts/colors/palette.json): calm greys, dark and
# light, with KOOMPI green as the one accent. No colour comes from the wallpaper.
#
# - Nothing reads the old choices (scheme type, accent, the colour-generation page), and
#   the generators that turned a wallpaper into a scheme are gone.
# - palette.json covers every colour a matugen template names, in both modes, and the
#   shell's built-in colours (before any file is written) are its dark set.
# - Text reaches 4.5:1 and graphics 3:1 on every surface, dark and light.
# - Runtime, on a throwaway HOME with real matugen and every side-effecting helper stubbed:
#   a first run ends in KOOMPI green; a new wallpaper, by any route and with any old
#   flag, leaves every generated file byte-identical; the mode still switches.
# - The migration turns a scheme-fruit-salad user (purple files) into the palette in the
#   same mode, deletes nothing, leaves their notes and config alone, keeps a copy of
#   config.json (the shell drops the keys it no longer declares), and is quiet when rerun.
#
# PATH inside each run is a stub dir alone, so the real gsettings, pkill, hyprctl and
# terminals are unreachable; applycolor.sh (which writes to every pty) is stubbed.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
COLORS="$SHELL_ROOT/scripts/colors"
PALETTE="$COLORS/palette.json"
migrations=("$REPO_ROOT"/sdata/migrations/*-fixed-palette.sh)
MIGRATION="${migrations[0]}"
[[ -f "$MIGRATION" ]] || MIGRATION=""

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }
ok() { printf 'ok   %s\n' "$1"; }

[[ -f "$PALETTE" ]] && jq -e '.dark and .light and .terminal' "$PALETTE" > /dev/null 2>&1 \
    || { fail "no palette at $PALETTE"; exit 1; }

# ---- static ----

readers="$(grep -rnE 'appearance\.palette|palette\.(type|accentColor)|wallpaperTheming' \
    "$SHELL_ROOT" "$REPO_ROOT/dots/.local/bin" "$REPO_ROOT/dots/.config/hypr" 2> /dev/null | grep -v '/translations/')"
[[ -z "$readers" ]] && ok "nothing reads appearance.palette or appearance.wallpaperTheming" \
    || fail "the old colour choices are still read: $readers"

gone=()
for path in "$COLORS/scheme_for_image.py" "$COLORS/generate_colors_material.py" "$COLORS/terminal/scheme-base.json" \
    "$SHELL_ROOT/modules/settings/AdvancedConfig.qml"; do
    [[ -e "$path" ]] && gone+=("${path#"$REPO_ROOT"/}")
done
grep -q 'AdvancedConfig' "$SHELL_ROOT/services/SettingsPages.qml" && gone+=("the Advanced page in SettingsPages.qml")
grep -q 'palette\.type\|scheme-fruit-salad\|scheme-tonal-spot' "$SHELL_ROOT/modules/settings/QuickConfig.qml" && gone+=("the scheme chooser in QuickConfig.qml")
grep -q 'accentcolor' "$SHELL_ROOT/services/launcherSearch/LauncherActions.qml" && gone+=("the accentcolor search action")
grep -qi '^materialyoucolor' "$REPO_ROOT/sdata/uv/requirements.txt" && gone+=("materialyoucolor in sdata/uv/requirements.txt")
(( ${#gone[@]} == 0 )) && ok "the scheme chooser, the accent picker, the colour page and the generators are gone" \
    || fail "still here: ${gone[*]}"

missing="$(grep -rhoE 'colors\.[a-z_]+\.' "$REPO_ROOT/dots/.config/matugen/templates" | sed 's/^colors\.//; s/\.$//' | sort -u \
    | while read -r name; do
        jq -e --arg n "$name" '(.dark[$n] | test("^#[0-9a-f]{6}$")) and (.light[$n] | test("^#[0-9a-f]{6}$"))' "$PALETTE" > /dev/null 2>&1 || printf '%s ' "$name"
    done)"
[[ -z "$missing" ]] && ok "palette.json has every colour the matugen templates name, dark and light" \
    || fail "palette.json lacks, in a mode: $missing"
[[ "$(jq -c '.dark | keys' "$PALETTE")" == "$(jq -c '.light | keys' "$PALETTE")" ]] \
    && ok "the dark and the light set have the same keys" || fail "the dark and light sets name different colours"

appearance="$SHELL_ROOT/modules/common/Appearance.qml"
drift="$(jq -r '.dark | to_entries[] | select(.key != "source_color") | "\(.key) \(.value)"' "$PALETTE" | while read -r key value; do
    prop="m3$(sed -E 's/_([a-z])/\U\1/g' <<< "$key")"
    grep -qE "property color $prop: \"$value\"" "$appearance" || printf '%s ' "$prop"
done)"
drift+="$(jq -r '.terminal | to_entries[] | "\(.key) \(.value)"' "$PALETTE" | while read -r key value; do
    grep -qiE "property color $key: \"$value\"" "$appearance" || printf '%s ' "$key"
done)"
[[ -z "$drift" ]] && ok "the shell's built-in colours are the palette's dark set" \
    || fail "Appearance.qml's defaults differ from palette.json for: $drift"

# The selected state is a raised neutral step with a green icon, never a green plate with text on it.
plates=()
grep -qF 'property color colSelected: m3colors.darkmode ? m3colors.m3surfaceContainerHighest : m3colors.m3surfaceContainerLowest' "$appearance" \
    && grep -qF 'property color colSelectionTrack: m3colors.darkmode ? m3colors.m3surfaceContainerLowest : m3colors.m3surfaceContainerHigh' "$appearance" \
    || plates+=("Appearance.qml's selection tokens")
for site in modules/common/widgets/SelectionGroupButton.qml modules/common/widgets/LightDarkPreferenceButton.qml modules/common/widgets/AddressBar.qml \
    modules/settings/QuickConfig.qml modules/settings/DisplaysScaleRow.qml modules/koompi/aiChat/ChatComposer.qml \
    modules/koompi/aiChat/feedback/CorrectionDialog.qml modules/koompi/lock/LockSurface.qml modules/koompi/sessionScreen/SessionActionButton.qml \
    modules/koompi/onScreenKeyboard/OskKey.qml modules/koompi/onScreenKeyboard/OnScreenKeyboard.qml modules/koompi/overview/OverviewWindow.qml \
    modules/koompi/overview/OverviewDeskFrame.qml modules/koompi/launchpad/LaunchpadField.qml modules/koompi/launchpad/LaunchpadRow.qml \
    modules/koompi/regionSelector/CursorGuide.qml \
    modules/koompi/wallpaperSelector/WallpaperSelectorContent.qml; do
    grep -qE 'colOnPrimary|m3onPrimary' "$SHELL_ROOT/$site" && [[ "$site" != *LightDarkPreferenceButton.qml ]] && plates+=("$site")
done
# the welcome's preview draws a green check mark in a dot, a graphic; its label is not on green
grep -q 'm3onPrimary : Appearance.colors.colOnLayer2' "$SHELL_ROOT/modules/common/widgets/LightDarkPreferenceButton.qml" && plates+=("the welcome's mode label")
(( ${#plates[@]} == 0 )) && ok "a selected chip, segment or button is a raised neutral step with a green icon, not a green plate" \
    || fail "text still sits on a green plate in: ${plates[*]}"

# ---- contrast ----

if python3 -I - "$PALETTE" << 'PY'
import json, sys

def lum(h):
    def lin(c):
        c /= 255
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (int(h.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4))
    return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)

def ratio(a, b):
    x, y = lum(a), lum(b)
    return (max(x, y) + 0.05) / (min(x, y) + 0.05)

SURFACES = ["background", "surface", "surface_container_lowest", "surface_container_low", "surface_container",
            "surface_container_high", "surface_container_highest", "surface_bright"]
TEXT = [(fg, bg) for fg in ("on_surface", "on_surface_variant", "outline", "error") for bg in SURFACES]
TEXT += [("on_primary", "primary"), ("on_primary_container", "primary_container"),
         ("on_secondary", "secondary"), ("on_secondary_container", "secondary_container"),
         ("on_tertiary", "tertiary"), ("on_tertiary_container", "tertiary_container"),
         ("on_error", "error"), ("on_error_container", "error_container"),
         ("inverse_on_surface", "inverse_surface"), ("inverse_primary", "inverse_surface"),
         ("on_primary_fixed", "primary_fixed")]
GRAPHIC = [("primary", bg) for bg in SURFACES + ["secondary_container", "primary_container"]]
# a selected segment (Appearance.colors.colSelected) is raised one step on a quiet track
# (colSelectionTrack): its label is on_surface, its icon or check the green, the unselected
# label on_surface_variant
SELECTION = {"dark": ("surface_container_highest", "surface_container_lowest"),
             "light": ("surface_container_lowest", "surface_container_high")}

palette = json.load(open(sys.argv[1]))
fails = []
for mode in ("dark", "light"):
    c = palette[mode]
    selected, track = SELECTION[mode]
    text = TEXT + [("on_surface", selected), ("on_surface_variant", track)]
    graphic = GRAPHIC + [("primary", selected)]
    for kind, pairs, floor in (("text", text, 4.5), ("graphic", graphic, 3.0)):
        for fg, bg in pairs:
            r = ratio(c[fg], c[bg])
            if r < floor:
                fails.append(f"{mode} {kind} {fg} {c[fg]} on {bg} {c[bg]} {r:.2f}:1 (needs {floor})")
for line in fails:
    print("FAIL: " + line, file=sys.stderr)
sys.exit(1 if fails else 0)
PY
then ok "contrast: text 4.5:1 and the green 3:1 on every surface and on a selected segment, dark and light"
else fail "a palette pair is under its contrast floor"
fi

# ---- runtime ----

for tool in matugen jq python3; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip runtime: $tool not installed"; exit $failed; }
done

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
stub="$tmp/bin"
mkdir -p "$stub" "$tmp/walls"

for cmd in bash sh jq matugen python3 dirname basename mkdir cat date mv rm tr xargs echo mktemp head chmod touch sed cut cp env sort; do
    path="$(type -P "$cmd")" || { fail "test host has no $cmd"; exit 1; }
    ln -s "$path" "$stub/$cmd"
done
ln -s "$REPO_ROOT/dots/.local/bin/koompi-theme" "$stub/koompi-theme"
for cmd in pkill notify-send kdialog xdg-user-dir identify kitty; do
    printf '#!/usr/bin/env bash\nexit 0\n' > "$stub/$cmd"
done
printf '#!/usr/bin/env bash\necho %s\n' "'[{\"name\":\"eDP-1\",\"width\":1920,\"height\":1200}]'" > "$stub/hyprctl"
# gsettings keeps the colour scheme in a file beside each HOME
cat > "$stub/gsettings" << 'STUB'
#!/usr/bin/env bash
file="$HOME/../gsettings-color-scheme"
case "$1 $3" in
    "get color-scheme") printf "'%s'\n" "$(cat "$file" 2> /dev/null || echo default)" ;;
    "set color-scheme") printf '%s\n' "$4" > "$file" ;;
esac
exit 0
STUB
chmod +x "$stub"/{pkill,notify-send,kdialog,xdg-user-dir,identify,kitty,hyprctl,gsettings}

# solid PNGs: a purple and an orange wallpaper, which the old pipeline made a scheme of
for spec in purple:7b3fa0 orange:e07020 teal:208080; do
    python3 -I - "$tmp/walls/${spec%%:*}.png" "${spec#*:}" << 'PY'
import struct, sys, zlib
w = h = 64
rgb = bytes.fromhex(sys.argv[2])
raw = b"".join(b"\0" + rgb * w for _ in range(h))
def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xffffffff)
png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) \
    + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b"")
open(sys.argv[1], "wb").write(png)
PY
done

# A home as the sync installs it: the shell's colour scripts and matugen's templates.
make_home() {
    local home="$1"
    mkdir -p "$home/.config/quickshell/koompi/scripts" "$home/.config/koompi" "$home/.config/hypr/custom/scripts" \
        "$home/.local/state" "$home/.cache"
    cp -r "$COLORS" "$home/.config/quickshell/koompi/scripts/colors"
    cp -r "$REPO_ROOT/dots/.config/matugen" "$home/.config/matugen"
    for helper in applycolor.sh code/material-code-set-color.sh zed/zed-set-theme.sh agents/agent-theme-sync.sh; do
        printf '#!/usr/bin/env bash\nexit 0\n' > "$home/.config/quickshell/koompi/scripts/colors/$helper"
    done
    # desk wallpapers go through this helper, never through the colours
    printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> "$HOME/../desk-wallpaper.log"\n' > "$home/.config/hypr/custom/scripts/koompi-wallpaper.sh"
    chmod +x "$home/.config/quickshell/koompi/scripts/colors"/*.sh "$home/.config/quickshell/koompi/scripts/colors"/*/*.sh \
        "$home/.config/hypr/custom/scripts/koompi-wallpaper.sh"
}

# The old pipeline needed its Python venv; passing it on lets this test show, on a tree
# from before the palette was fixed, that a wallpaper did change the colours there.
in_home() {
    local home="$1"; shift
    env -i PATH="$stub" HOME="$home" XDG_CONFIG_HOME="$home/.config" XDG_STATE_HOME="$home/.local/state" \
        XDG_CACHE_HOME="$home/.cache" XDG_DATA_DIRS="$tmp/none" PYTHONDONTWRITEBYTECODE=1 \
        ${ILLOGICAL_IMPULSE_VIRTUAL_ENV:+ILLOGICAL_IMPULSE_VIRTUAL_ENV="$ILLOGICAL_IMPULSE_VIRTUAL_ENV"} \
        "$@"
}

# every file under a home but config.json (which holds the wallpaper path), with its hash
snapshot() { (cd "$1" && find . -type f ! -path ./.config/koompi/config.json -print0 | sort -z | xargs -0 -r sha256sum); }
# the colour helpers run in the background; wait until nothing under the home changes
settle() {
    local before after still=0
    before="$(snapshot "$1")"
    for _ in $(seq 1 40); do
        sleep 0.4
        after="$(snapshot "$1")"
        if [[ "$after" == "$before" ]]; then
            (( ++still >= 3 )) && return 0
        else
            still=0
        fi
        before="$after"
    done
    return 1
}
generated() { jq -r ".$2 // empty" "$1/.local/state/quickshell/user/generated/colors.json" 2> /dev/null; }
want() { jq -r ".$1.$2" "$PALETTE"; }

home="$tmp/a/home"; mkdir -p "$tmp/a"; make_home "$home"
switchwall="$home/.config/quickshell/koompi/scripts/colors/switchwall.sh"
apply_wall="$home/.config/quickshell/koompi/scripts/colors/apply_wall.sh"
echo prefer-dark > "$tmp/a/gsettings-color-scheme"
# a fresh install's config before the palette was fixed: the shipped accent and scheme
jq -n '{appearance: {palette: {accentColor: "#00A859", type: "auto"}}, background: {wallpaperPath: ""}}' > "$home/.config/koompi/config.json"

# 1. The first run: FirstRunExperience hands switchwall the default wallpaper.
in_home "$home" bash "$switchwall" "$tmp/walls/purple.png" > "$tmp/out" 2>&1
settle "$home"
if [[ "$(generated "$home" primary)" == "$(want dark primary)" && "$(generated "$home" background)" == "$(want dark background)" ]] \
    && grep -qx "$(want dark source_color)" "$home/.local/state/quickshell/user/generated/color.txt" 2> /dev/null \
    && grep -q '^\$darkmode: True;' "$home/.local/state/quickshell/user/generated/material_colors.scss" 2> /dev/null; then
    ok "a first run ends in KOOMPI green: primary $(generated "$home" primary) on $(generated "$home" background)"
else
    fail "the first run did not end in the palette: primary '$(generated "$home" primary)', background '$(generated "$home" background)' ($(head -c 400 "$tmp/out"))"
fi

# what each consumer got: GTK, Hyprland, Qt (qt6ct and kdeglobals), the terminals
consumers=()
grep -qi "$(want dark primary)" "$home/.config/gtk-3.0/gtk.css" 2> /dev/null || consumers+=("GTK 3")
grep -qi "$(want dark primary)" "$home/.config/gtk-4.0/gtk.css" 2> /dev/null || consumers+=("GTK 4")
grep -qi "$(want dark primary | tr -d '#')" "$home/.config/hypr/hyprland/colors.lua" 2> /dev/null || consumers+=("Hyprland")
grep -qi "$(want dark background | tr -d '#')" "$home/.config/qt6ct/colors/koompi-material.conf" 2> /dev/null || consumers+=("qt6ct")
grep -q 'KoompiMaterial\|^\[Colors:Window\]' "$home/.config/kdeglobals" 2> /dev/null || consumers+=("kdeglobals")
for n in $(seq 0 15); do
    grep -qx "\$term$n: $(want terminal "term$n");" "$home/.local/state/quickshell/user/generated/material_colors.scss" 2> /dev/null \
        || { consumers+=("terminal colour $n"); break; }
done
(( ${#consumers[@]} == 0 )) && ok "GTK, Hyprland, Qt and the terminals got the palette" || fail "the palette did not reach: ${consumers[*]}"

# 2. A new wallpaper, by every route, leaves every colour file as it was.
before="$(snapshot "$home")"
routes=(
    "the wallpaper picker|$apply_wall $tmp/walls/orange.png --mode dark"
    "Ctrl+Super+T's fallback|$switchwall $tmp/walls/teal.png"
    "an old bind with a scheme and an accent|$switchwall --image $tmp/walls/purple.png --type scheme-fruit-salad --color #ff00ff"
)
for route in "${routes[@]}"; do
    # shellcheck disable=SC2086 # the route is a command line
    in_home "$home" bash ${route#*|} > "$tmp/out" 2>&1
    settle "$home"
    after="$(snapshot "$home")"
    if [[ "$after" == "$before" ]]; then
        ok "a new wallpaper from ${route%%|*} changes no colour file"
    else
        fail "a new wallpaper from ${route%%|*} changed: $(diff <(echo "$before") <(echo "$after") | grep '^>' | awk '{print $3}' | head -5 | tr '\n' ' ')"
        before="$after"
    fi
done
[[ "$(jq -r .background.wallpaperPath "$home/.config/koompi/config.json")" == "$tmp/walls/purple.png" ]] \
    && ok "the wallpaper itself still changed" || fail "the wallpaper path was not stored"

# 3. Desk wallpapers: the same pick with desks on goes to the desk, and the colours are as above.
jq '.background.workspaceWallpapers.enabled = true' "$home/.config/koompi/config.json" > "$tmp/c" && mv "$tmp/c" "$home/.config/koompi/config.json"
in_home "$home" env KOOMPI_TARGET_WORKSPACE=2 bash "$apply_wall" "$tmp/walls/orange.png" --mode dark > "$tmp/out" 2>&1
settle "$home"
if [[ "$(snapshot "$home")" == "$before" ]] && grep -q "set 2 $tmp/walls/orange.png" "$tmp/a/desk-wallpaper.log" 2> /dev/null; then
    ok "a desk's own wallpaper lands on the desk and the colours are the same as everywhere"
else
    fail "a desk wallpaper changed the colours, or did not reach the desk helper"
fi
jq '.background.workspaceWallpapers.enabled = false' "$home/.config/koompi/config.json" > "$tmp/c" && mv "$tmp/c" "$home/.config/koompi/config.json"

# 4. The mode still switches, and a wallpaper in light mode changes nothing either.
in_home "$home" koompi-theme mode light > "$tmp/out" 2>&1
settle "$home"
if [[ "$(generated "$home" primary)" == "$(want light primary)" && "$(generated "$home" background)" == "$(want light background)" ]] \
    && grep -q '^\$darkmode: False;' "$home/.local/state/quickshell/user/generated/material_colors.scss"; then
    ok "koompi theme mode light gives the light set: primary $(generated "$home" primary) on $(generated "$home" background)"
else
    fail "light mode is not the light palette: primary '$(generated "$home" primary)' ($(head -c 300 "$tmp/out"))"
fi
before="$(snapshot "$home")"
in_home "$home" bash "$apply_wall" "$tmp/walls/teal.png" --mode light > "$tmp/out" 2>&1
settle "$home"
[[ "$(snapshot "$home")" == "$before" ]] && ok "a new wallpaper in light mode changes no colour file" \
    || fail "a new wallpaper in light mode changed the colours"
out="$(in_home "$home" koompi-theme scheme scheme-fruit-salad 2>&1)" && fail "koompi theme scheme still succeeds" \
    || ok "koompi theme scheme refuses: ${out#koompi-theme: }"

# 5. The migration, on a copy of a scheme-fruit-salad user's state.
if [[ -z "$MIGRATION" ]]; then
    fail "no *-fixed-palette.sh migration in sdata/migrations"
else
    home="$tmp/b/home"; mkdir -p "$tmp/b"; make_home "$home"
    echo prefer-dark > "$tmp/b/gsettings-color-scheme"
    gen="$home/.local/state/quickshell/user/generated"
    mkdir -p "$gen" "$home/.config/hypr/custom" "$home/.local/state/quickshell/user"
    jq -n --arg wall "$tmp/walls/purple.png" '{appearance: {palette: {accentColor: "", type: "scheme-fruit-salad"},
        wallpaperTheming: {enableAppsAndShell: true, enableQtApps: true, enableTerminal: true}},
        background: {wallpaperPath: $wall}}' > "$home/.config/koompi/config.json"
    printf '{"primary": "#d2bbff", "background": "#1c1015", "on_background": "#f4dde6", "secondary_container": "#5b3f4f"}\n' > "$gen/colors.json"
    printf '$darkmode: True;\n$transparent: False;\n$primary: #d2bbff;\n$background: #1c1015;\n$term0: #2a1a22;\n' > "$gen/material_colors.scss"
    printf '#d2bbff\n' > "$gen/color.txt"
    printf 'buy rice\ncall the bank\n' > "$home/.local/state/quickshell/user/notes.txt"
    printf '[{"content": "pay rent", "done": false}]\n' > "$home/.local/state/quickshell/user/todo.json"
    printf -- '-- my binds\n' > "$home/.config/hypr/custom/keybinds.lua"
    mkdir -p "$home/.config/gtk-3.0" && printf '@define-color accent_color #d2bbff;\n' > "$home/.config/gtk-3.0/gtk.css"
    files_before="$(cd "$home" && find . -type f | sort)"
    user_before="$(cd "$home" && sha256sum .local/state/quickshell/user/notes.txt .local/state/quickshell/user/todo.json .config/hypr/custom/keybinds.lua)"
    config_before="$(jq -S . "$home/.config/koompi/config.json")"

    in_home "$home" bash -euo pipefail "$MIGRATION" > "$tmp/out" 2>&1
    status=$?
    settle "$home"
    if (( status == 0 )) && [[ "$(generated "$home" primary)" == "$(want dark primary)" && "$(generated "$home" background)" == "$(want dark background)" ]] \
        && grep -q '^\$darkmode: True;' "$gen/material_colors.scss" && ! grep -qi d2bbff "$home/.config/gtk-3.0/gtk.css"; then
        ok "the migration turns a fruit-salad user into the palette, still dark: $(tail -n1 "$tmp/out")"
    else
        fail "the migration exited $status and left primary '$(generated "$home" primary)': $(head -c 400 "$tmp/out")"
    fi
    lost="$(comm -23 <(echo "$files_before") <(cd "$home" && find . -type f | sort))"
    [[ -z "$lost" ]] && ok "the migration deleted no file" || fail "the migration deleted: $lost"
    [[ "$(cd "$home" && sha256sum .local/state/quickshell/user/notes.txt .local/state/quickshell/user/todo.json .config/hypr/custom/keybinds.lua)" == "$user_before" ]] \
        && [[ "$(jq -S . "$home/.config/koompi/config.json")" == "$config_before" ]] \
        && ok "notes, to-dos, custom binds and config.json's values are untouched" \
        || fail "the migration changed a user file"
    # the shell drops keys it no longer declares when it next writes config.json: a copy keeps them
    saved=("$home"/.local/state/koompi/backups/migrate-*-fixed-palette-config_koompi_config.json)
    [[ ${#saved[@]} == 1 && -f "${saved[0]}" && "$(jq -S . "${saved[0]}")" == "$config_before" ]] \
        && ok "config.json as it was, old colour choices included, is kept under backups" \
        || fail "no single copy of config.json under ~/.local/state/koompi/backups: ${saved[*]}"
    before="$(snapshot "$home")"
    in_home "$home" bash -euo pipefail "$MIGRATION" > "$tmp/out" 2>&1
    status=$?
    settle "$home"
    (( status == 0 )) && [[ ! -s "$tmp/out" && "$(snapshot "$home")" == "$before" ]] \
        && ok "run again, the migration does nothing" || fail "the second run exited $status or rewrote files: $(head -c 200 "$tmp/out")"
fi

(( failed )) || echo "fixed palette test passed"
exit $failed
