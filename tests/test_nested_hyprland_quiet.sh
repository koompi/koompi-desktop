#!/usr/bin/env bash
# update news off in nested configs: a retried start runs hyprland-update-screen, which segfaults and toasts the live seat.
# And the shipped config keeps Hyprland's own windows off the desktop: no donation window (it still came
# monthly until 2026-12-08, only the tests had it off) and no release notes after an update.
set -uo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
self="$(basename -- "${BASH_SOURCE[0]}")"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

offenders=""
for f in "$ROOT"/tests/*.sh; do
    [[ "$(basename -- "$f")" == "$self" ]] && continue
    grep -qE '(^|[^-[:alnum:]_/])Hyprland[[:space:]]+(-c|--config)[[:space:]]' "$f" || continue
    grep -q 'no_update_news = true' "$f" || offenders+="${f#"$ROOT"/}"$'\n'
done
[[ -z "$offenders" ]] || fail "a nested Hyprland that can open update news (set ecosystem.no_update_news in its config):
$offenders"
echo "ok   static: every nested Hyprland in tests/ has update news off"

shipped="$ROOT/dots/.config/hypr/hyprland/general.lua"
block="$(sed -n '/^[[:space:]]*ecosystem[[:space:]]*=[[:space:]]*{/,/}/p' "$shipped")"
for key in no_update_news no_donation_nag; do
    grep -qE "^[[:space:]]*$key[[:space:]]*=[[:space:]]*true" <<< "$block" \
        || fail "the shipped config does not set ecosystem.$key = true in ${shipped#"$ROOT"/}: Hyprland's own window reaches every KOOMPI user"
done
echo "ok   static: the shipped config has Hyprland's donation window and update news off"
