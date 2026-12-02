#!/usr/bin/env bash
# The installed shell tree kept build output the repo no longer ships: the files
# step's rsync --delete excludes zig-out/, .zig-cache/ and __pycache__/, so
# scripts/global-menu (with a tests/__pycache__) and scripts/searchd stayed. The
# migration removes a directory only when every file in it is that output.
set -uo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

shopt -s nullglob
found=("$ROOT"/sdata/migrations/*-remove-stale-shell-build-dirs.sh)
[[ ${#found[@]} -eq 1 ]] || fail "expected one remove-stale-shell-build-dirs migration, found ${#found[@]}"
MIG="${found[0]}"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

run() { # home -> migration output; fails the test on a non-zero exit
    HOME="$1" XDG_CONFIG_HOME="$1/.config" bash -euo pipefail "$MIG" 2>&1 \
        || fail "the migration exited non-zero for $1"
}

# A home as this machine had it: only build output under both directories.
home="$tmp/home"
s="$home/.config/quickshell/koompi/scripts"
mkdir -p "$s/global-menu/zig-out/bin" "$s/global-menu/.zig-cache/o" "$s/global-menu/tests/__pycache__" \
    "$s/searchd/zig-out/bin" "$s/searchd/.zig-cache/z" "$s/colors"
echo bin > "$s/global-menu/zig-out/bin/global-menu-daemon"
echo obj > "$s/global-menu/.zig-cache/o/a.o"
echo pyc > "$s/global-menu/tests/__pycache__/test_daemon.cpython-314.pyc"
echo bin > "$s/searchd/zig-out/bin/koompi-searchd"
echo obj > "$s/searchd/.zig-cache/z/b"
echo wall > "$s/colors/switchwall.sh"

# The files step still excludes exactly what leaves these behind.
grep -q -- "--exclude='zig-out' --exclude='.zig-cache' --exclude='__pycache__'" "$ROOT/sdata/install/files.sh" \
    || fail "the files step's excludes changed; re-check what an update leaves behind"

out="$(run "$home")"
[[ ! -e "$s/global-menu" ]] || fail "global-menu, build output only, is still there: $out"
[[ ! -e "$s/searchd" ]] || fail "searchd, build output only, is still there: $out"
[[ -f "$s/colors/switchwall.sh" ]] || fail "the migration touched the rest of the shell tree"
grep -q 'removed the stale build output in .*global-menu' <<< "$out" || fail "it did not say what it removed: $out"

out="$(run "$home")"
[[ -z "$out" ]] || fail "a second run did something: $out"

# A file the user put there is not build output, so the directory stays.
mine="$tmp/mine"
mkdir -p "$mine/.config/quickshell/koompi/scripts/searchd/zig-out"
echo note > "$mine/.config/quickshell/koompi/scripts/searchd/notes.txt"
out="$(run "$mine")"
[[ -f "$mine/.config/quickshell/koompi/scripts/searchd/notes.txt" ]] || fail "a user's file beside the build output was deleted"
grep -q 'left .*searchd in place' <<< "$out" || fail "it did not say why it left the directory: $out"

mkdir -p "$tmp/fresh"
out="$(run "$tmp/fresh")"
[[ -z "$out" ]] || fail "a home without the old builds got output: $out"

echo "ok: build output the repo no longer ships leaves the installed shell tree, once"
