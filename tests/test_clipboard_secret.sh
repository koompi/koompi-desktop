#!/usr/bin/env bash
# A copy a password manager marks as secret never reaches clipboard history (the December wave, D3). KeePassXC,
# Bitwarden and 1Password offer x-kde-passwordManagerHint with their copies; wl-copy --sensitive offers it the same way.
# execs.lua's own watches run in a nested Hyprland (tests/with-nested-hyprland.sh: a headless KWin on a private bus, a
# HOME and runtime dir of its own); an ordinary copy is stored and the secret, offered between two ordinary ones, is not.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
EXECS="$REPO_ROOT/dots/.config/hypr/hyprland/execs.lua"

for tool in Hyprland hyprctl kwin_wayland dbus-run-session wl-copy wl-paste cliphist; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, nested Hyprland not run"; exit 0; }
done

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }
grep -qE 'hl\.exec_cmd\("wl-paste [^"]*--watch' "$EXECS" || fail "execs.lua starts no wl-paste watch"

OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT
cat > "$OUT/session.sh" << 'SH'
#!/usr/bin/env bash
set -uo pipefail
mapfile -t watches < <(grep -oE 'hl\.exec_cmd\("wl-paste [^"]+"\)' "$EXECS" | sed -E 's/^hl\.exec_cmd\("(.*)"\)$/\1/')
for watch in "${watches[@]}"; do
    bash -c "$watch" >> "$OUT/watch.log" 2>&1 &
done
trap 'jobs -p | xargs -r kill 2> /dev/null' EXIT
sleep 1
printf 'ordinary-before' | wl-copy
sleep 0.8
printf 'hunter2-secret' | wl-copy --sensitive
sleep 0.8
printf 'types %s\n' "$(wl-paste --list-types | tr '\n' ' ')" >> "$OUT/readings"
printf 'ordinary-after' | wl-copy
sleep 0.8
printf 'history %s\n' "$(cliphist list | cut -f2 | tr '\n' '|')" >> "$OUT/readings"
SH

OUT="$OUT" EXECS="$EXECS" bash "$REPO_ROOT/tests/with-nested-hyprland.sh" bash "$OUT/session.sh"
rc=$?
(( rc == 77 )) && { echo "skip: Hyprland or KWin missing"; exit 0; }
(( rc == 0 )) || fail "the nested session ended with $rc"

types="$(sed -n 's/^types //p' "$OUT/readings")"
history="$(sed -n 's/^history //p' "$OUT/readings")"
[[ $types == *x-kde-passwordManagerHint* ]] || fail "setup: wl-copy --sensitive did not offer x-kde-passwordManagerHint (offered: $types)"
[[ $history == *ordinary-before* && $history == *ordinary-after* ]] || fail "an ordinary copy was not stored: history '$history'"
[[ $history == *hunter2-secret* ]] && fail "a copy marked x-kde-passwordManagerHint was stored: history '$history'"
echo "ok   a copy offered with x-kde-passwordManagerHint ($types) is not stored; the ordinary copies around it are: $history"
