#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 KOOMPI
# SPDX-License-Identifier: GPL-3.0-only
#
# The appmenu plugin has to be rebuilt for every Hyprland, on two routes: ./setup into the user's
# lib dir, and the package's pacman hook into /usr/lib. Both run plugins/koompi-appmenu/rebuild,
# which must produce the plugin and its note of the Hyprland it was built for, and never fail
# (a failed pacman hook, or a failed setup step, would cost far more than a missing menu).
# Compilers, make and pkg-config are stubbed; the real build is test_appmenu_plugin.sh's.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
PLUGIN="$REPO_ROOT/plugins/koompi-appmenu"
PKG="$REPO_ROOT/sdata/dist-arch/koompi-appmenu"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

[[ -x "$PLUGIN/rebuild" ]] || { fail 'plugins/koompi-appmenu/rebuild is missing or not executable'; exit 1; }

mkdir -p "$tmp/bin"
cat > "$tmp/bin/pkg-config" <<'EOF'
#!/usr/bin/env bash
[[ "$1" == --modversion ]] && { echo 9.9.9; exit 0; }
exit 0
EOF
printf '#!/usr/bin/env bash\nexit 0\n' > "$tmp/bin/g++"
cp "$tmp/bin/g++" "$tmp/bin/cc"
cat > "$tmp/bin/make" <<'EOF'
#!/usr/bin/env bash
[[ "$1" == -C ]] && printf 'stub-plugin\n' > "$2/koompi-appmenu.so"
exit 0
EOF
chmod +x "$tmp/bin"/*

rebuild() { env PATH="$tmp/bin:$PATH" KOOMPI_APPMENU_SRC="$PLUGIN" KOOMPI_APPMENU_DIR="$tmp/out" "$PLUGIN/rebuild" > "$tmp/log" 2>&1; }

rebuild || fail 'rebuild exited non-zero on the happy path, which would fail the pacman transaction'
[[ -x "$tmp/out/koompi-appmenu.so" ]] || fail 'rebuild did not install an executable plugin'
[[ "$(cat "$tmp/out/koompi-appmenu.hyprland" 2>/dev/null)" == 9.9.9 ]] || fail 'rebuild did not note the Hyprland it built for'
compgen -G "$tmp/out/.koompi-appmenu*" > /dev/null && fail 'rebuild left a half-written file behind'

# a build that breaks after a Hyprland API change keeps the old plugin and its old note
printf '#!/usr/bin/env bash\nexit 2\n' > "$tmp/bin/make"
printf 'previous\n' > "$tmp/out/koompi-appmenu.so"
printf '1.0.0\n' > "$tmp/out/koompi-appmenu.hyprland"
rebuild || fail 'rebuild exited non-zero after a failed build'
[[ "$(cat "$tmp/out/koompi-appmenu.so")" == previous ]] || fail 'a failed rebuild clobbered the working plugin'
[[ "$(cat "$tmp/out/koompi-appmenu.hyprland")" == 1.0.0 ]] || fail 'a failed rebuild rewrote the note, so the config would load a stale plugin'

rm -f "$tmp/bin/g++"
rebuild || fail 'rebuild exited non-zero with no compiler'
[[ "$(cat "$tmp/out/koompi-appmenu.so")" == previous ]] || fail 'rebuild removed the plugin when it could not build one'

# every source file travels: the rebuild copies its list, the package installs its own
for file in "$PLUGIN"/*; do
    name="$(basename -- "$file")"
    [[ $name == rebuild ]] && continue
    grep -qw -- "$name" "$PLUGIN/rebuild" || fail "rebuild does not copy $name"
    grep -q "_files=(.*\b$name\b" "$PKG/PKGBUILD" || fail "the package does not ship $name for the hook's rebuild"
done

hook="$PKG/koompi-appmenu.hook"
[[ -f "$hook" ]] || fail 'the pacman hook is missing'
grep -q '^Target = hyprland$' "$hook" || fail 'the hook does not trigger on hyprland'
grep -q '^Operation = Upgrade$' "$hook" || fail 'the hook does not trigger on upgrade'
grep -q '^Exec = /usr/lib/koompi/hyprland/koompi-appmenu-rebuild$' "$hook" || fail 'the hook does not run the rebuild script'
# shellcheck disable=SC2016 # the PKGBUILD's own text, not expanded here
{
    grep -qF '_lib="$pkgdir/usr/lib/koompi/hyprland"' "$PKG/PKGBUILD" || fail 'the package does not install into /usr/lib/koompi/hyprland'
    grep -qF '"$_lib/koompi-appmenu-rebuild"' "$PKG/PKGBUILD" || fail 'the package does not install the rebuild where the hook runs it'
    grep -qF 'src=${KOOMPI_APPMENU_SRC:-/usr/lib/koompi/hyprland/koompi-appmenu-src}' "$PLUGIN/rebuild" || fail 'the rebuild does not read the packaged source by default'
    grep -qF '"$_lib/koompi-appmenu-src/$_f"' "$PKG/PKGBUILD" || fail 'the package installs the source somewhere the rebuild does not read'
}
grep -q '^depends=(hyprland systemd-libs)$' "$PKG/PKGBUILD" || fail 'koompi-appmenu pins hyprland, which would hold back its upgrade'

# ./setup builds it where execs.lua looks first, records it for uninstall, and runs on update
cat > "$tmp/bin/make" <<'EOF'
#!/usr/bin/env bash
[[ "$1" == -C ]] && printf 'stub-plugin\n' > "$2/koompi-appmenu.so"
exit 0
EOF
printf '#!/usr/bin/env bash\nexit 0\n' > "$tmp/bin/g++"
chmod +x "$tmp/bin"/*
PATH="$tmp/bin:$PATH" HOME="$tmp/home" NO_COLOR=1 XDG_STATE_HOME="$tmp/state" XDG_CACHE_HOME="$tmp/cache" \
    bash -c '
        set -uo pipefail
        REPO_ROOT="$1"; readonly REPO_ROOT
        ASSUME_YES=true
        source "$REPO_ROOT/sdata/lib/common.sh"
        source "$REPO_ROOT/sdata/install/setups.sh"
        setup_appmenu_plugin
        echo "manifest=$MANIFEST"
    ' _ "$REPO_ROOT" > "$tmp/setup.log" 2>&1 || fail "setup_appmenu_plugin failed: $(cat "$tmp/setup.log")"
[[ -f "$tmp/home/.local/lib/koompi/hyprland/koompi-appmenu.so" ]] || fail "./setup did not build into ~/.local/lib/koompi/hyprland: $(cat "$tmp/setup.log")"
manifest="$(sed -n 's/^manifest=//p' "$tmp/setup.log")"
grep -qx "$tmp/home/.local/lib/koompi/hyprland/koompi-appmenu.so" "$manifest" 2> /dev/null || fail './setup did not record the plugin for uninstall'
grep -qE '^\s*setup_appmenu_plugin\s*$' <(sed -n '/^run_setups()/,/^}/p' "$REPO_ROOT/sdata/install/setups.sh") || fail 'run_setups does not build the plugin'

execs="$REPO_ROOT/dots/.config/hypr/hyprland/execs.lua"
grep -q 'HOME .. "/.local/lib/koompi/hyprland", "/usr/lib/koompi/hyprland"' "$execs" || fail 'execs.lua does not look in the user lib dir, then /usr/lib'
load_line="$(grep -n 'hl.plugin.load' "$execs" | head -n 1 | cut -d: -f1)"
start_line="$(grep -n 'hl.on("hyprland.start"' "$execs" | head -n 1 | cut -d: -f1)"
if [[ -z $load_line || -z $start_line ]] || (( load_line > start_line )); then
    fail 'execs.lua loads the plugin inside hyprland.start, where a reload unloads it and autostarted apps race it'
fi

(( failed )) && exit 1
echo "ok   appmenu plugin rebuild: builds and notes the Hyprland, never fails, wired to the hook, setup and config"
