#!/usr/bin/env bash
# shellcheck disable=SC2015 # pass only prints, so "&& pass || fail" reads as if-then-else here
# Files, KOOMPI's fork of Lunar, is the desktop's file manager: the app step installs it unless told no, folders and
# "Show in folder" open it from then on, a machine that has it is kept at the pinned commit by an update too, and a
# failed build never stops the run. Lunar's author has not licensed it, so nothing here may publish a build of it.
# Installed, it is what Super+E and an empty dock pick, and its glass window gets the blur every other window is
# denied. pacman, makepkg and xdg-mime are shadowed; nothing is downloaded or built.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }
pass() { printf '  ok %s\n' "$1"; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# the block as shipped, from its first line to the end of the recipe
sed -n '/dist-arch\/lunar.sh"$/,$p' "$REPO_ROOT/sdata/dist-arch/install-apps.sh" > "$tmp/block.sh"
[[ -s "$tmp/block.sh" ]] || { fail "install-apps.sh has no Files step"; exit 1; }
BUS="$tmp/data/dbus-1/services/org.freedesktop.FileManager1.service"

# step <assume_yes> <answer> <installed> <build rc>: what the step did, one word a line in $tmp/calls
step() {
    : > "$tmp/calls"
    rm -rf "$tmp/data"
    [[ -z "${BUS_BEFORE:-}" ]] || { mkdir -p "${BUS%/*}"; echo "$BUS_BEFORE" > "$BUS"; }
    rm -rf "$tmp/config"
    XDG_CONFIG_HOME="$tmp/config" XDG_DATA_HOME="$tmp/data" ASSUME="$1" INSTALLED="$3" BUILD="$4" CALLS="$tmp/calls" BLOCK="$tmp/block.sh" REPO_ROOT="$REPO_ROOT" NO_COLOR=1 \
        bash -c '
            source "$REPO_ROOT/sdata/lib/common.sh"
            ASSUME_YES=$ASSUME DRY_RUN=false
            pacman() { [[ $INSTALLED == yes ]]; }
            arch_install_pkgbuild() { echo "build $1" >> "$CALLS"; return "$BUILD"; }
            xdg-mime() { [[ -d "$XDG_CONFIG_HOME" ]] && echo "default $*" >> "$CALLS"; } # a new machine has no ~/.config
            source "$BLOCK"
            echo "went on" >> "$CALLS"' <<< "$2" > "$tmp/log" 2>&1
    paste -sd, "$tmp/calls"
}
same() { [[ "$1" == "$2" ]] && pass "$3" || { cat "$tmp/log"; fail "$3: got '$1', wanted '$2'"; }; }
same "$(step false n   no  0)" 'went on' 'no at the prompt does not install it'
[[ ! -e "$BUS" ]] && pass "and leaves the bus alone" || fail "no at the prompt still wrote $BUS"
same "$(step false ''  no  0)" 'build koompi-lunar,default default lunar.desktop inode/directory,went on' 'Enter at the prompt builds it and folders open in it'
same "$(step true  ''  no  1)" 'build koompi-lunar,went on' 'a failed build changes no default and the run goes on'
[[ ! -e "$BUS" ]] && pass "and leaves the bus alone" || fail "a failed build still wrote $BUS"
same "$(step true  ''  yes 0)" 'build koompi-lunar,went on' 'a machine that has it is kept at the pin, its folder default untouched'
[[ ! -e "$BUS" ]] && pass "and its bus" || fail "an update wrote $BUS"
BUS_BEFORE=mine; same "$(step true '' no 0)" 'build koompi-lunar,default default lunar.desktop inode/directory,went on' '--yes installs it'
grep -qx mine "$BUS" && pass "a bus file the user already has stays" || fail "the user's own bus file was overwritten"
BUS_BEFORE=; step true '' no 0 > /dev/null

# the bus file's command, split as the bus splits it: "Show in folder" starts Files, and Dolphin once Files is removed
mkdir -p "$tmp/usr/bin"
for name in lunar dolphin; do
    printf '#!/bin/sh\necho "%s $*"\n' "$name" > "$tmp/usr/bin/$name"
    chmod +x "$tmp/usr/bin/$name"
done
show() {
    python3 -I -c 'import shlex, subprocess, sys; subprocess.run(shlex.split(sys.argv[1]))' \
        "$(sed -n "s|^Exec=||; s|/usr/bin/|$tmp/usr/bin/|gp" "$BUS")"
}
grep -qx 'Name=org.freedesktop.FileManager1' "$BUS" && pass "the bus name browsers ask for" || fail "$BUS names something else"
same "$(show)" 'lunar --service' '"Show in folder" starts Files'
rm "$tmp/usr/bin/lunar"
same "$(show)" 'dolphin --daemon' 'and Dolphin once the package is gone'
grep -q 'if \$DO_APPS && pacman -Qq koompi-lunar' "$REPO_ROOT/sdata/install/update.sh" &&
    grep -q 'install_lunar || err' "$REPO_ROOT/sdata/install/update.sh" &&
    pass "an update brings an installed Files to the pin" || fail "update.sh does not keep Files current"

PKG="$REPO_ROOT/sdata/dist-arch/koompi-lunar/PKGBUILD"
grep -qE "^_commit='[0-9a-f]{40}'$" "$PKG" && pass "the source is pinned to one commit" || fail "the source is not pinned to a commit"
commit="$(sed -n "s/^_commit='\(.*\)'$/\1/p" "$PKG")"
grep -qE "^pkgver=.*\.g${commit:0:7}$" "$PKG" && pass "pkgver names that commit" || fail "pkgver and _commit disagree"
bash -c 'source "$1"; [[ " ${depends[*]} " != *" koompi-lunar "* ]]' _ "$REPO_ROOT/sdata/dist-arch/koompi-apps/PKGBUILD" &&
    pass "koompi-apps does not pull it in" || fail "koompi-apps depends on koompi-lunar"
for f in sdata/dist-arch/repo/build-repo.sh .github/workflows/build-packages.yml; do
    grep -q 'koompi-lunar.*continue' "$REPO_ROOT/$f" && pass "$f skips it" || fail "$f would publish a build of an unlicensed program"
done

grep -qx 'StartupWMClass=org.koompi.Files' "$REPO_ROOT/sdata/dist-arch/koompi-lunar/lunar.desktop" &&
    pass "the launcher entry knows its window" || fail "lunar.desktop does not name the window's class"
grep -qx 'Name\[km\]=ឯកសារ' "$REPO_ROOT/sdata/dist-arch/koompi-lunar/lunar.desktop" &&
    pass "and has its Khmer name" || fail "lunar.desktop has no Khmer name"
HYPR="$REPO_ROOT/dots/.config/hypr/hyprland"
grep -q "^fileManager = .*launch_first_available.sh 'lunar' 'dolphin'" "$HYPR/variables.lua" &&
    pass "Super+E tries Lunar, then Dolphin" || fail "variables.lua does not put lunar ahead of dolphin"
grep -q '\[\["lunar", "org.kde.dolphin"' "$REPO_ROOT/dots/.config/quickshell/koompi/modules/koompi/dock/DockApps.qml" &&
    pass "the dock's defaults use the same order" || fail "the dock's defaults do not match Super+E"
off="$(grep -nF 'class = ".*" }, no_blur = true' "$HYPR/rules.lua" | cut -d: -f1)"
on="$(grep -nF 'class = "^(lunar|org\\.koompi\\.Files)$" }, no_blur = false' "$HYPR/rules.lua" | cut -d: -f1)"
[[ -n "$off" && -n "$on" ]] && (( on > off )) &&
    pass "its blur rule comes after the one that turns blur off" || fail "Lunar's window has no blur (off at line '${off}', on at '${on}')"

(( failed == 0 )) || exit 1
printf 'lunar app test passed\n'
