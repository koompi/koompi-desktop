#!/usr/bin/env bash
# An update that broke the desktop left a broken desktop: this machine's root is
# ext4, so there is no snapshot, and on the git route the cause is almost always
# in dots/. ./setup update now checks the desktop after its reload, and when
# Hyprland reports a config error or the shell does not answer, it reinstalls
# the files of the last commit that passed, puts config.json back, holds the bad
# commit and says so once. --back does the same by hand.
#
# Driven, not read: real ./setup update runs against a throwaway clone and HOME.
# hyprctl, qs, notify-send, loginctl and pgrep are stubs, the runtime dir is a
# temp dir, and nothing reaches the live session.
# shellcheck disable=SC2016,SC2329  # the stubs expand when they run; cleanup runs from the trap
set -uo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

T="$(mktemp -d)"
cleanup() {
    local pid
    pid="$(cat "$T/qs.pid" 2>/dev/null)"
    [[ -n "$pid" ]] && kill "$pid" 2>/dev/null
    rm -rf "$T"
}
trap cleanup EXIT
mkdir -p "$T/bin" "$T/rt" "$T/tmp" "$T/home"

export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=protocol.file.allow GIT_CONFIG_VALUE_0=always
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

# --- stubs --------------------------------------------------------------------
cat > "$T/bin/hyprctl" <<EOF
#!/bin/bash
printf '%s\n' "\$*" >> "$T/hyprctl.log"
if [[ "\$1" == configerrors ]]; then
    errors=()
    grep -q broken "\$HOME/.config/hypr/hyprland/general.lua" 2>/dev/null && errors+=('"general.lua:1: broken on purpose"')
    grep -q broken "\$HOME/.config/hypr/custom/general.lua" 2>/dev/null && errors+=('"custom/general.lua:1: the user s own"')
    (( \${#errors[@]} )) || errors=('""')
    (IFS=,; printf '[%s]\n' "\${errors[*]}")
fi
exit 0
EOF
# the shell: answers IPC unless its installed shell.qml is broken, and as qs -c koompi stays up under that name
cat > "$T/bin/qs" <<EOF
#!/bin/bash
if [[ "\$1" == -c && "\${3:-}" == ipc ]]; then
    grep -q broken "\$HOME/.config/quickshell/koompi/shell.qml" 2>/dev/null && exit 1
    echo off; exit 0
fi
if [[ "\$*" == "-c koompi" ]]; then echo \$\$ > "$T/qs.pid"; name=qs; exec -a "\$name -c koompi" sleep 120; fi
exit 0
EOF
cat > "$T/bin/pgrep" <<EOF
#!/bin/bash
case "\${!#}" in
    hyprlock) [[ -e "$T/locked" ]]; exit ;;
    qs) pid="\$(cat "$T/qs.pid" 2>/dev/null)"; [[ -n "\$pid" ]] && kill -0 "\$pid" 2>/dev/null && echo "\$pid"; exit 0 ;;
esac
exit 1
EOF
cat > "$T/bin/loginctl" <<EOF
#!/bin/bash
case "\$1" in
    list-sessions) printf '7 %s user seat0 tty1\n' "\$(id -u)" ;;
    show-session) if [[ -e "$T/locked" ]]; then echo yes; else echo no; fi ;;
esac
EOF
printf '#!/bin/bash\nprintf "%%s\\n" "$*" >> "%s/notices"\n' "$T" > "$T/bin/notify-send"
printf '#!/bin/bash\nprintf "%%s\\n" "$*" >> "%s/sudo.log"\nexit 1\n' "$T" > "$T/bin/sudo"
chmod +x "$T"/bin/*
printf 'ID=arch\nNAME="Arch Linux"\nPRETTY_NAME="Arch Linux"\n' > "$T/os-release"

# --- a checkout with an upstream, and a submodule like the shapes one ----------
shapes_path=dots/.config/quickshell/koompi/modules/common/widgets/shapes
git init -q -b main "$T/shapes"
printf '// shapes\n' > "$T/shapes/material-shapes.js"
git -C "$T/shapes" add -A && git -C "$T/shapes" commit -qm shapes

src="$T/src"
git init -q -b main "$src"
mkdir -p "$src/sdata" "$src/dots/.config/hypr/hyprland" "$src/dots/.config/quickshell/koompi" \
    "$src/dots/.local/share/koompi/libexec" "$src/dots/.local/bin"
printf '#!/bin/sh\n' > "$src/dots/.local/bin/koompi-tool"
cp -a "$ROOT/setup" "$src/"
cp -a "$ROOT/sdata/lib" "$ROOT/sdata/install" "$src/sdata/"
# the update engine: its dump is the tree's defaults.json, its merge writes config.json
cat > "$src/dots/.local/share/koompi/libexec/update" <<'EOF'
#!/bin/bash
case "$1" in
    dump-defaults) cat "$2/defaults.json" > "$3" ;;
    apply-defaults-migration) printf '{"merged":%s}\n' "$(cat "$3")" > "$HOME/.config/koompi/config.json" ;;
esac
EOF
chmod +x "$src/dots/.local/share/koompi/libexec/update"
git -C "$src" submodule add -q "$T/shapes" "$shapes_path"

# each commit's general.lua a size of its own, or rsync's size-and-second check could skip it
commit() {   # <general.lua line> <defaults version> <message>
    printf '%s\n%*s\n' "$1" "$2" '' > "$src/dots/.config/hypr/hyprland/general.lua"
    printf '{"v":%s}\n' "$2" > "$src/dots/.config/quickshell/koompi/defaults.json"
    git -C "$src" add -A && git -C "$src" commit -qm "$3"
    git -C "$src" push -q origin main 2>/dev/null
    git -C "$src" rev-parse HEAD
}
git init -q --bare -b main "$T/origin.git"
git -C "$src" remote add origin "$T/origin.git"
printf '// only in A\n' > "$src/dots/.config/quickshell/koompi/Extra.qml"
A="$(commit 'good = "A"' 1 A)"
git -C "$src" push -q -u origin main
git clone -q --recursive "$T/origin.git" "$T/repo"

home="$T/home"
state="$home/.local/state/koompi"
mkdir -p "$home/.config/koompi" "$state"
printf '{"user":"mine"}\n' > "$home/.config/koompi/config.json"
printf '{"v":1}\n' > "$state/config-defaults.json"

# --- one run of ./setup update ------------------------------------------------
session=(HYPRLAND_INSTANCE_SIGNATURE=test)
run_setup() {   # [home] [setup args...]; status in $rc, output in $T/out
    local h="$home"
    [[ "${1:-}" == /* ]] && { h="$1"; shift; }
    env -u XDG_BIN_HOME -u XDG_CACHE_HOME -u XDG_CONFIG_HOME -u XDG_DATA_HOME -u XDG_STATE_HOME \
        -u BACKUP_ROOT -u KOOMPI_SETUP_NO_RELOAD -u KOOMPI_UPDATE_REEXEC -u KOOMPI_UPDATE_PRE_DEFAULTS \
        -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY -u DBUS_SESSION_BUS_ADDRESS \
        HOME="$h" XDG_RUNTIME_DIR="$T/rt" PATH="$T/bin:$PATH" NO_COLOR=1 TMPDIR="$T/tmp" \
        KOOMPI_POSTCHECK_WAIT=1 KOOMPI_OS_RELEASE="$T/os-release" "${session[@]}" \
        "$T/repo/setup" update --no-deps --no-setups --yes "$@" < /dev/null > "$T/out" 2>&1
    rc=$?
}
installed_line() { head -n 1 "$home/.config/hypr/hyprland/general.lua" 2>/dev/null; }
state_of() { cat "$state/$1" 2>/dev/null; }
notices() { if [[ -f "$T/notices" ]]; then wc -l < "$T/notices"; else echo 0; fi; }
worktrees() { git -C "$T/repo" worktree list --porcelain | grep '^worktree '; ls -A "$T/repo/.git/worktrees" 2>/dev/null; }
worktrees_before="$(worktrees)"

# --- 1. a passing update records its commit -------------------------------------
run_setup
(( rc == 0 )) || fail "the first update failed ($rc): $(tail -n 12 "$T/out")"
[[ "$(state_of last-good-commit)" == "$A" ]] || fail "a passing update did not record its commit as the last good one: $(tail -n 12 "$T/out")"

# --- 2. a commit with a Hyprland config error goes back on its own --------------
printf '{"user":"mine","set":"before B"}\n' > "$home/.config/koompi/config.json"
rm "$src/dots/.config/quickshell/koompi/Extra.qml"
B="$(commit 'broken = "B"' 2 B)"
run_setup
(( rc != 0 )) || fail "an update that went back reported success"
grep -q 'Hyprland reports a config error' "$T/out" || fail "the update did not say what failed: $(tail -n 12 "$T/out")"
[[ "$(installed_line)" == 'good = "A"' ]] || fail "the last good commit's files were not put back: $(installed_line)"
[[ -f "$home/.config/quickshell/koompi/Extra.qml" ]] || fail "a file the bad commit deleted did not come back"
[[ -f "$home/${shapes_path#dots/}/material-shapes.js" ]] || fail "going back lost the shapes submodule from the shell tree"
[[ "$(cat "$home/.config/koompi/config.json")" == '{"user":"mine","set":"before B"}' ]] \
    || fail "config.json was not put back: $(cat "$home/.config/koompi/config.json")"
[[ "$(state_of config-defaults.json)" == '{"v":1}' ]] || fail "config-defaults.json was not put back: $(state_of config-defaults.json)"
[[ "$(state_of held-commit)" == "$B" ]] || fail "the bad commit is not held"
[[ "$(state_of last-good-commit)" == "$A" ]] || fail "the last good commit moved to the bad one"
(( $(notices) == 1 )) || fail "going back should show one notice, not $(notices)"
grep -q 'did not start cleanly' "$T/notices" 2>/dev/null || fail "the notice does not say what happened: $(cat "$T/notices" 2>/dev/null)"
[[ "$(worktrees)" == "$worktrees_before" ]] || fail "going back left a worktree behind"

# --- 3. while HEAD is the held commit, nothing is installed from it --------------
run_setup
(( rc == 0 )) || fail "an update on a held commit failed ($rc): $(tail -n 12 "$T/out")"
grep -q "not installing ${B:0:8}" "$T/out" || fail "a held update did not say why it installed nothing: $(tail -n 12 "$T/out")"
[[ "$(installed_line)" == 'good = "A"' ]] || fail "the held commit was installed: $(installed_line)"

# --- 4. the hold lifts when HEAD moves ------------------------------------------
C="$(commit 'good = "C"' 3 C)"
run_setup
(( rc == 0 )) || fail "the update past the held commit failed ($rc): $(tail -n 12 "$T/out")"
[[ -z "$(state_of held-commit)" ]] || fail "the hold did not lift when HEAD moved"
[[ "$(installed_line)" == 'good = "C"' ]] || fail "the next commit was not installed: $(installed_line)"
[[ "$(state_of last-good-commit)" == "$C" && "$(state_of previous-good-commit)" == "$A" ]] \
    || fail "the last good commit is not C with A before it"

# --- 5. a tree with uncommitted changes goes back, but holds nothing -------------
printf 'broken = "dirty"\n' > "$T/repo/dots/.config/hypr/hyprland/general.lua"
run_setup
(( rc != 0 )) || fail "a broken dirty tree reported success"
[[ "$(installed_line)" == 'good = "C"' ]] || fail "a broken dirty tree was not undone: $(installed_line)"
[[ -z "$(state_of held-commit)" ]] || fail "a dirty tree was held"
(( $(notices) == 2 )) || fail "the dirty tree's go-back should add one notice, there are $(notices)"
git -C "$T/repo" checkout -q -- dots/.config/hypr/hyprland/general.lua

# --- 6. no check while locked, nor without a session -----------------------------
commit 'broken = "D"' 4 D > /dev/null
touch "$T/locked"
run_setup
rm -f "$T/locked"
(( rc == 0 )) || fail "a locked update failed ($rc): $(tail -n 12 "$T/out")"
[[ "$(installed_line)" == 'broken = "D"' ]] || fail "a locked update went back: $(installed_line)"
[[ "$(state_of last-good-commit)" == "$C" && -z "$(state_of held-commit)" ]] || fail "a locked update recorded a verdict"

E="$(commit 'broken = "E"' 5 E)"
session=()
run_setup
session=(HYPRLAND_INSTANCE_SIGNATURE=test)
(( rc == 0 )) || fail "an update with no session failed ($rc): $(tail -n 12 "$T/out")"
[[ "$(installed_line)" == 'broken = "E"' ]] || fail "an update with no session went back: $(installed_line)"
[[ "$(state_of last-good-commit)" == "$C" && -z "$(state_of held-commit)" ]] || fail "an update with no session recorded a verdict"
(( $(notices) == 2 )) || fail "a run without a go-back showed a notice"

# --- 7. --back by hand ------------------------------------------------------------
run_setup --back
(( rc == 0 )) || fail "--back failed ($rc): $(tail -n 12 "$T/out")"
[[ "$(installed_line)" == 'good = "C"' ]] || fail "--back did not put back the last good commit: $(installed_line)"
[[ "$(state_of held-commit)" == "$E" ]] || fail "--back did not hold the commit it left"
grep -q 'not undone' "$T/out" || fail "--back did not say packages and sudo steps are not undone"
[[ "$(worktrees)" == "$worktrees_before" ]] || fail "--back left a worktree behind"

# --- 8. an error Hyprland had before the update is not counted against it ---------
mkdir -p "$home/.config/hypr/custom"
printf 'broken = "mine"\n' > "$home/.config/hypr/custom/general.lua"
F="$(commit 'good = "F"' 6 F)"
run_setup
(( rc == 0 )) || fail "a config error of the user's own made a good update go back ($rc): $(tail -n 12 "$T/out")"
[[ "$(installed_line)" == 'good = "F"' && "$(state_of last-good-commit)" == "$F" ]] \
    || fail "a good update next to the user's own config error was not recorded as good"
rm "$home/.config/hypr/custom/general.lua"

# --- 9. a shell that does not answer goes back too ---------------------------------
printf '// broken\n' > "$src/dots/.config/quickshell/koompi/shell.qml"
G="$(commit 'good = "G"' 7 G)"
run_setup
(( rc != 0 )) || fail "an update whose shell does not answer reported success"
grep -q 'the shell did not answer' "$T/out" || fail "the update did not say the shell did not answer: $(tail -n 12 "$T/out")"
[[ ! -e "$home/.config/quickshell/koompi/shell.qml" && "$(installed_line)" == 'good = "F"' ]] \
    || fail "the shell's go-back did not put back the last good commit's files"
[[ "$(state_of held-commit)" == "$G" ]] || fail "the commit whose shell did not answer is not held"

# --- 10. --back with no last good commit refuses ------------------------------------
mkdir -p "$T/fresh"
run_setup "$T/fresh" --back
(( rc != 0 )) || fail "--back with nothing recorded did not refuse"
grep -q 'nothing known to go back to' "$T/out" || fail "--back with nothing recorded did not say why: $(tail -n 12 "$T/out")"
[[ ! -e "$T/fresh/.config/hypr" ]] || fail "--back with nothing recorded installed files anyway"

[[ -e "$T/sudo.log" ]] && fail "a files-only update called sudo: $(cat "$T/sudo.log")"

# --- 11. btrfs: the snapshot is taken before deps and setups ------------------------
body="$(sed -n '/^run_update() {/,/^}/p' "$ROOT/sdata/install/update.sh")"
l_snap="$(grep -n 'snapshot_before_update' <<< "$body" | head -1 | cut -d: -f1)"
l_deps="$(grep -n 'install_deps' <<< "$body" | head -1 | cut -d: -f1)"
l_setups="$(grep -n 'run_setups' <<< "$body" | head -1 | cut -d: -f1)"
if [[ -z "$l_snap" ]] || (( l_snap > l_deps || l_snap > l_setups )); then
    fail "run_update does not take the snapshot before deps and setups"
fi
mkdir -p "$T/snap/dots/.local/bin"
printf '#!/bin/bash\nprintf "%%s\\n" "$*" >> "%s/snap.log"\n[[ ! -e "%s/snap-fails" ]]\n' "$T" "$T" \
    > "$T/snap/dots/.local/bin/koompi-snapshot"
chmod +x "$T/snap/dots/.local/bin/koompi-snapshot"
snap() {   # <deps> <setups> <yes>
    NO_COLOR=1 bash -c '
        REPO_ROOT="$1" DO_DEPS="$2" DO_SETUPS="$3" ASSUME_YES="$4" DRY_RUN=false
        source "$5/sdata/lib/common.sh" && source "$5/sdata/install/update.sh" && source "$5/sdata/install/goback.sh"
        snapshot_before_update' _ "$T/snap" "$1" "$2" "$3" "$ROOT" > /dev/null 2>&1
}
snap true false false || fail "a working snapshot failed the update"
[[ "$(cat "$T/snap.log" 2>/dev/null)" == '--pre-update' ]] || fail "the update did not call koompi-snapshot --pre-update"
rm -f "$T/snap.log"
snap false false false
[[ -e "$T/snap.log" ]] && fail "a files-only update took a root snapshot"
touch "$T/snap-fails"
snap false true false && fail "a failed snapshot did not stop the update without --yes"
snap false true true || fail "a failed snapshot stopped the update under --yes"

(( failed )) || echo "ok   update: a bad commit goes back to the last good one, is held, and says so once; --back does it by hand"
exit "$failed"
