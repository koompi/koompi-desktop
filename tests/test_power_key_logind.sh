#!/usr/bin/env bash
# logind powers the machine off on a tap of the power key unless told otherwise, so the desktop's bind (the session
# menu, tests/test_power_key.sh) needs logind to ignore the key. koompi-sysdefaults ships that as a vendor drop-in,
# and ./setup installs the same file under /usr/local/lib and reloads logind so it applies without a logout. Checked:
# the drop-in says HandlePowerKey=ignore and leaves the long press at logind's default; the built package carries it;
# setup_low_ram_defaults, driven with sudo sandboxed into a fake root, installs it and then reloads logind; logind's
# own search path (systemd-analyze cat-config) resolves the key from both; and the desktop still binds the key.
#
# Touches nothing on the machine: makepkg builds into a temp dir and every sudo call is recorded, not run.
set -uo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
PKG_DIR="$ROOT/sdata/dist-arch/koompi-sysdefaults"
REL=systemd/logind.conf.d/10-koompi-power-key.conf
SRC="$PKG_DIR/files/usr/lib/$REL"
KEYBINDS="$ROOT/dots/.config/hypr/hyprland/keybinds.lua"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# 1. the drop-in: whole lines, as logind ignores a key with a typo and an option outside its section
[[ -f "$SRC" ]] || fail "koompi-sysdefaults has no usr/lib/$REL"
[[ "$(grep -Ev '^[[:space:]]*(#|$)' "$SRC")" == $'[Login]\nHandlePowerKey=ignore' ]] \
    || fail "$REL sets more or less than [Login] HandlePowerKey=ignore: $(grep -Ev '^[[:space:]]*(#|$)' "$SRC" | tr '\n' ' ')"
echo "ok   the drop-in sets HandlePowerKey=ignore under [Login] and nothing else, so the long press stays logind's default"

# 2. the desktop is what the key is left to; a key bound to nothing would just be dead
bind="$(grep -E '^hl\.bind\("XF86PowerOff", hl\.dsp\.global\("quickshell:sessionToggle"\)' "$KEYBINDS")"
[[ -n $bind ]] || fail "keybinds.lua does not bind XF86PowerOff to the session menu, so the key would do nothing at all"
grep -q 'locked = true' <<< "$bind" && fail "the power key is bound on the lock screen too, so the menu would open over the lock"
echo "ok   keybinds.lua binds the power key to the session menu, not on the lock screen"

# 3. the package route: the built package ships it at the vendor path
analyze_pkg="$tmp/pkgroot"
if command -v makepkg > /dev/null 2>&1; then
    if ! (cd "$PKG_DIR" && BUILDDIR="$tmp/build" PKGDEST="$tmp/pkgs" SRCDEST="$tmp/src" \
            makepkg --force --cleanbuild --nodeps > "$tmp/makepkg.log" 2>&1); then
        cat "$tmp/makepkg.log" >&2
        fail "makepkg could not build koompi-sysdefaults"
    fi
    pkg="$(find "$tmp/pkgs" -name 'koompi-sysdefaults-*.pkg.tar.*' ! -name '*-debug-*' | head -n 1)"
    [[ -n "$pkg" ]] || fail "makepkg produced no koompi-sysdefaults package"
    bsdtar -tf "$pkg" | grep -Fxq "usr/lib/$REL" || fail "the built package does not ship usr/lib/$REL"
    mkdir -p "$analyze_pkg"
    bsdtar -xf "$pkg" -C "$analyze_pkg" --exclude '.PKGINFO' --exclude '.MTREE' --exclude '.BUILDINFO'
    cmp -s "$SRC" "$analyze_pkg/usr/lib/$REL" || fail "the packaged drop-in differs from the source"
    echo "ok   the built $(basename -- "$pkg") ships /usr/lib/$REL"
else
    echo "skip: makepkg not here; the package route is checked on the source tree"
    install -Dm644 "$SRC" "$analyze_pkg/usr/lib/$REL"
fi

# 4. the git route: setup_low_ram_defaults with sudo sandboxed, install(1) redirected under a fake root, the rest recorded
fake_root="$tmp/fakeroot"
mkdir -p "$fake_root" "$tmp/bin" "$tmp/home"
cat > "$tmp/bin/sudo" << 'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$SUDO_LOG"
if [[ "$1" == install ]]; then
    exec "${@:1:$#-1}" "$FAKE_ROOT${!#}"
fi
exit 0
EOF
chmod +x "$tmp/bin/sudo"
touch "$tmp/sudo.log"
# shellcheck disable=SC2016  # the bash -c body expands in the child
env -u XDG_BIN_HOME -u XDG_CACHE_HOME -u XDG_CONFIG_HOME -u XDG_DATA_HOME -u XDG_STATE_HOME -u BACKUP_ROOT NO_COLOR=1 \
    HOME="$tmp/home" PATH="$tmp/bin:$PATH" SUDO_LOG="$tmp/sudo.log" FAKE_ROOT="$fake_root" \
    bash -c '
        set -uo pipefail
        REPO_ROOT="$1"; readonly REPO_ROOT
        DRY_RUN=false
        ASSUME_YES=true
        OS_GROUP_ID=arch
        source "$REPO_ROOT/sdata/lib/common.sh" || exit 1
        source "$REPO_ROOT/sdata/install/setups.sh" || exit 1
        systemd_running() { return 0; }
        systemd_user_running() { return 1; }
        setup_low_ram_defaults
    ' _ "$ROOT" > "$tmp/setup.log" 2>&1 \
    || { cat "$tmp/setup.log" >&2; fail "setup_low_ram_defaults failed"; }
landed="$fake_root/usr/local/lib/$REL"
[[ -f "$landed" ]] || { cat "$tmp/setup.log" >&2; fail "setup did not install /usr/local/lib/$REL"; }
cmp -s "$SRC" "$landed" || fail "/usr/local/lib/$REL differs from the package's copy, so the two routes have drifted"
installed_at="$(grep -nF "/usr/local/lib/$REL" "$tmp/sudo.log" | head -n 1 | cut -d: -f1)"
reloaded_at="$(grep -nFx 'systemctl reload systemd-logind.service' "$tmp/sudo.log" | head -n 1 | cut -d: -f1)"
[[ -n $reloaded_at ]] || fail "setup installs the drop-in but never reloads logind, so a tap powers off until the next boot"
(( installed_at < reloaded_at )) || fail "setup reloads logind before the drop-in is in place"
echo "ok   setup installs /usr/local/lib/$REL, identical to the package's, then reloads logind"

# 5. what logind makes of each route: cat-config walks the search path logind reads
if ! command -v systemd-analyze > /dev/null 2>&1; then
    echo "skip: systemd-analyze not here; logind's search path not walked"
    exit 0
fi
resolves() { # root, route
    local out
    out="$(systemd-analyze --root="$1" cat-config systemd/logind.conf 2>&1)" \
        || fail "systemd-analyze cat-config systemd/logind.conf failed for the $2: $out"
    grep -Fxq 'HandlePowerKey=ignore' <<< "$out" || fail "logind's search path does not reach the drop-in from the $2: $out"
    grep -q '^HandlePowerKeyLongPress=' <<< "$out" && fail "the $2 sets HandlePowerKeyLongPress"
    echo "ok   logind's search path resolves HandlePowerKey=ignore from the $2"
}
resolves "$analyze_pkg" "package (/usr/lib)"
resolves "$fake_root" "git route (/usr/local/lib)"
