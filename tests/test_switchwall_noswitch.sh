#!/usr/bin/env bash
# switchwall.sh --noswitch is what koompi-theme runs. A config with no wallpaper
# yet once made jq print `null`, which was then stored as the wallpaper path. The
# palette is fixed now, so --noswitch renders it whether or not a wallpaper is set,
# and needs no Python venv (the image-derived generator that did is gone).
#
# Runs a copy of the colors/ tree with every side-effecting helper stubbed, on a
# throwaway config. Nothing here touches the real session or ~/.config.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
COLORS="$REPO_ROOT/dots/.config/quickshell/koompi/scripts/colors"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
stub="$tmp/bin"; mark="$tmp/mark"
mkdir -p "$stub" "$mark" "$tmp/home" "$tmp/config/koompi" "$tmp/config/hypr/custom/scripts" "$tmp/state" "$tmp/cache"

# The script under test, beside stand-ins for the helpers it forks.
cp -r "$COLORS" "$tmp/colors"
for helper in applycolor.sh code/material-code-set-color.sh zed/zed-set-theme.sh agents/agent-theme-sync.sh; do
    printf '#!/usr/bin/env bash\nexit 0\n' > "$tmp/colors/$helper"
done
chmod +x "$tmp/colors"/*.sh "$tmp/colors"/*/*.sh
switchwall="$tmp/colors/switchwall.sh"

# PATH is the stub dir alone, so the real pkill, matugen and gsettings are
# unreachable. Coreutils and jq come in by symlink.
for cmd in bash jq dirname basename mkdir cat date mv rm tr xargs mktemp head chmod touch sed; do
    path="$(command -v "$cmd")" || fail "test host has no $cmd"
    ln -s "$path" "$stub/$cmd"
done
for cmd in matugen python3 pkill notify-send kdialog xdg-user-dir; do
    printf '#!/usr/bin/env bash\ntouch "%s/%s"\nexit 0\n' "$mark" "$cmd" > "$stub/$cmd"
    chmod +x "$stub/$cmd"
done
cat > "$stub/gsettings" <<'STUB'
#!/usr/bin/env bash
[[ "$1" == get ]] && echo "'prefer-dark'"
exit 0
STUB
cat > "$stub/hyprctl" <<'STUB'
#!/usr/bin/env bash
echo '[{"name":"eDP-1","width":1920,"height":1080}]'
STUB
chmod +x "$stub/gsettings" "$stub/hyprctl"

config="$tmp/config/koompi/config.json"
img="$tmp/wall.png"; : > "$img"

run_switchwall() {
    rm -f "$mark"/*
    env -i PATH="$stub" HOME="$tmp/home" \
        XDG_CONFIG_HOME="$tmp/config" XDG_STATE_HOME="$tmp/state" XDG_CACHE_HOME="$tmp/cache" \
        bash "$switchwall" "$@" > "$tmp/out" 2> "$tmp/err"
}

# matugen's config, which switchwall.sh checks for before it renders anything
mkdir -p "$tmp/config/matugen" && : > "$tmp/config/matugen/config.toml"

# 1. No wallpaper chosen yet: the palette is still written out, and "null" is not stored.
jq -n '{background: {}}' > "$config"
run_switchwall --noswitch
status=$?
(( status == 0 )) || fail "--noswitch with no wallpaper exited $status: $(cat "$tmp/err")"
stored="$(jq -r '.background.wallpaperPath // "unset"' "$config")"
[[ "$stored" == unset ]] || fail "wallpaperPath was written as '$stored' on a config that never had one"
[[ -e "$mark/matugen" ]] || fail "matugen did not render the palette with no wallpaper set"

# 2. Wallpaper set, no venv anywhere (as from a plain terminal): the run completes.
jq -n --arg img "$img" '{background: {wallpaperPath: $img}}' > "$config"
run_switchwall --noswitch
status=$?
(( status == 0 )) || fail "run with no venv exited $status: $(cat "$tmp/err")"
[[ -e "$mark/matugen" ]] || fail "matugen did not run"
[[ -f "$tmp/state/quickshell/user/generated/material_colors.scss" ]] || fail "material_colors.scss was not written"
[[ "$(jq -r '.background.wallpaperPath' "$config")" == "$img" ]] || fail "wallpaperPath changed on --noswitch"


printf 'switchwall --noswitch test passed\n'
