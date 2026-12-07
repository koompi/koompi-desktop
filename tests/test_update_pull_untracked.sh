#!/usr/bin/env bash
# update_pull refused on any `git status --porcelain` line, untracked files included,
# and makepkg leaves its downloads untracked in the checkout: every machine that built
# ttf-koompi-space-grotesk stopped pulling. Pins: an untracked file does not stop the
# pull, an edited tracked file still does, and an untracked file in the way of what
# upstream adds fails the update out loud instead of being overwritten or skipped.
set -uo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }
command -v git >/dev/null || { echo "git not installed; skipping" >&2; exit 0; }

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

export HOME="$T/home"
export NO_COLOR=1
# Consumed by the sourced common.sh / update.sh, not by this file directly.
# shellcheck disable=SC2034
DRY_RUN=false
# shellcheck disable=SC2034
ASSUME_YES=true
# shellcheck source=../sdata/lib/common.sh
source "$ROOT/sdata/lib/common.sh"

git() { command git -c user.email=test@koompi -c user.name=test -c init.defaultBranch=main "$@"; }
export -f git

remote="$T/remote.git"
seed="$T/seed"
work="$T/work"
git init -q --bare "$remote"
git clone -q "$remote" "$seed" 2>/dev/null
echo v1 > "$seed/file"
git -C "$seed" add . && git -C "$seed" commit -qm v1
git -C "$seed" push -q origin HEAD 2>/dev/null
git clone -q "$remote" "$work"
v1="$(git -C "$work" rev-parse HEAD)"
# upstream moves on and adds a file
echo v2 > "$seed/file"
echo upstream > "$seed/added"
git -C "$seed" add . && git -C "$seed" commit -qm v2
git -C "$seed" push -q origin HEAD 2>/dev/null
v2="$(git -C "$seed" rev-parse HEAD)"

# Consumed by the sourced update.sh, not by this file directly.
# shellcheck disable=SC2034
REPO_ROOT="$work"
# shellcheck source=../sdata/install/update.sh
source "$ROOT/sdata/install/update.sh"

# 1. A stray download, as makepkg leaves one, does not stop the pull.
echo font > "$work/SpaceGrotesk.ttf"
out="$(update_pull < /dev/null 2>&1)" || fail "update_pull failed with only an untracked file: $out"
[[ "$(git -C "$work" rev-parse HEAD)" == "$v2" ]] || fail "an untracked file stopped the pull: $out"
[[ "$(cat "$work/SpaceGrotesk.ttf")" == font ]] || fail "the pull touched the untracked file"
echo "ok   an untracked file does not stop the pull"

# 2. An edited tracked file still stops it, and stays as the person left it.
git -C "$work" reset -q --hard "$v1"
echo mine > "$work/file"
out="$(update_pull < /dev/null 2>&1)" || fail "update_pull failed on a dirty tree: $out"
grep -q 'uncommitted changes' <<< "$out" || fail "an edited tracked file did not stop the pull: $out"
[[ "$(git -C "$work" rev-parse HEAD)" == "$v1" ]] || fail "the checkout moved under an edited tracked file"
[[ "$(cat "$work/file")" == mine ]] || fail "the edit was lost"
echo "ok   an edited tracked file still stops the pull"

# 3. An untracked file where upstream adds one: git refuses, and the update says so.
git -C "$work" checkout -q -- file
echo mine > "$work/added"
out="$(update_pull < /dev/null 2>&1)"
rc=$?
(( rc != 0 )) || fail "an untracked file in upstream's way ended in a quiet success: $out"
grep -q 'command failed: git pull' <<< "$out" || fail "the failed pull was not reported: $out"
grep -q 'added' <<< "$out" || fail "the report does not name the file in the way: $out"
[[ "$(git -C "$work" rev-parse HEAD)" == "$v1" ]] || fail "the checkout moved"
[[ "$(cat "$work/added")" == mine ]] || fail "the untracked file was overwritten"
echo "ok   an untracked file in upstream's way fails the update out loud and is kept"

echo "update pull untracked test passed"
