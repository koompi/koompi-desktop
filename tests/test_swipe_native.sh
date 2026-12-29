#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 KOOMPI
# SPDX-License-Identifier: GPL-3.0-only
#
# A swipe between desks, as the shell hears of it: the wallpaper follows the fingers by these lines on the event socket.
# The real gesture runs in a nested compositor with KOOMPI's own settings, moved by hl.dsp.workspace.swipe_sim, so no
# touchpad is needed. Desks 1 and 2 have a window.
#   begin                              -> koompiswipebegin with the screen
#   the fingers move                   -> koompiswipe with the desk that arrives and how far this one has slid
#   they move by less than a pixel     -> nothing
#   they go back and let go            -> koompiswipeend, still on the same desk
#   they let go far enough             -> the desk changes, then koompiswipeend
#   to the left                        -> the desk on the left, and the way is positive
#   past the last desk                 -> the new desk that the swipe will make, not the first one
#   on over a third desk               -> an end and a begin where the second one is reached
#   a key changes the desk meanwhile   -> koompiswipeend, once
#   a listener that doesn't read       -> it misses steps, but not the end and nothing of what comes after
#   words it doesn't know              -> an error, and the compositor lives
# A compositor without these events is skipped; KOOMPI_TEST_NATIVE=1 makes that a failure.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ ${1:-} != --inner ]]; then
    for tool in Hyprland hyprctl kwin_wayland dbus-run-session jq python3 kitty; do
        command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, nested compositor not run"; exit 0; }
    done
    exec "$REPO_ROOT/tests/with-nested-hyprland.sh" env KOOMPI_TEST_NATIVE="${KOOMPI_TEST_NATIVE:-}" bash "$REPO_ROOT/tests/test_swipe_native.sh" --inner
fi

failed=0
fail() { printf 'FAIL: %s\n' "$1"; failed=1; }
wait_for() { local _; for _ in $(seq 1 100); do "$@" && return 0; sleep 0.1; done; return 1; }

if [[ $(hyprctl eval 'assert(hl.dsp.workspace.swipe_sim)' 2>&1) != ok ]]; then
    [[ -n ${KOOMPI_TEST_NATIVE:-} ]] && { fail "the compositor doesn't say how far a swipe has come"; exit 1; }
    echo "skip: this compositor doesn't say how far a swipe has come, so the wallpaper changes when it is over"
    exit 0
fi

events=$HOME/events
python3 -u - > "$events" <<'PY' &
import os, socket
s = socket.socket(socket.AF_UNIX)
s.connect(f"{os.environ['XDG_RUNTIME_DIR']}/hypr/{os.environ['HYPRLAND_INSTANCE_SIGNATURE']}/.socket2.sock")
print("connected")
for line in s.makefile(errors="replace"):
    print(line, end="")
PY
reader=$!
trap 'kill "$reader" 2> /dev/null' EXIT
wait_for grep -q '^connected$' "$events" || { fail "setup: the event socket didn't open"; exit 1; }

marks=0
mark() { # after it, every line of what came before is in the file
    marks=$((marks + 1))
    hyprctl dispatch "hl.dsp.event('mark-$marks')" > /dev/null
    wait_for grep -qx "custom>>mark-$marks" "$events" || fail "setup: mark $marks never came"
}
since() { sed -n "/^custom>>mark-$1\$/,\$p" "$events" | sed -nE 's/^(workspacev2>>[0-9]+),.*/\1/p; /^koompiswipe/p' | paste -sd' '; }
heard() { # name, the lines about swipes and desks since the last mark
    local got
    mark
    got=$(since $((marks - 1)))
    if [[ $got == "$2" ]]; then echo "ok   $1"; else fail "$1: heard '$got', not '$2'"; fi
}
swipe() {
    local step answer
    for step; do
        if [[ $step == begin || $step == end ]]; then step="step = '$step'"; else step="delta = $step"; fi
        answer=$(hyprctl dispatch "hl.dsp.workspace.swipe_sim({ $step })" 2>&1)
        [[ $answer == ok ]] || fail "swipe_sim({ $step }) answered: $answer"
    done
}
desk() { hyprctl dispatch "hl.dsp.focus({ workspace = '$1' })" > /dev/null; }
windows() { [[ $(hyprctl clients -j | jq "[.[] | select(.workspace.id == $1)] | length") == 1 ]]; }

for n in 1 2; do
    desk "$n"
    hyprctl dispatch 'hl.dsp.exec_cmd("kitty --config NONE")' > /dev/null
    wait_for windows "$n" || { fail "setup: no window on desk $n"; exit 1; }
done
desk 1
read -r screen width < <(hyprctl monitors -j | jq -r '.[0] | "\(.name) \(.width / .scale)"')
# 450 px of finger are a whole desk with the 50 px gap: general.lua
moved() { awk -v finger="$2" -v desk="$((width + 50))" -v at="koompiswipe>>$screen,$1" 'BEGIN { printf "%s,%.1f", at, -finger * desk / 450 }'; }
end='koompiswipeend>>'
mark

swipe begin
heard begin "koompiswipebegin>>$screen"
swipe 45 90
heard "the fingers move" "$(moved 2 45) $(moved 2 90)"
swipe 90.2
heard "less than a pixel" ""
swipe 1 end
heard "back and let go" "$(moved 2 1) $end"
swipe begin 225 end
heard "let go far enough" "koompiswipebegin>>$screen $(moved 2 225) workspacev2>>2 $end"
swipe begin -45 -1 end
heard "to the left" "koompiswipebegin>>$screen $(moved 1 -45) $(moved 1 -1) $end"
swipe begin 225 end
heard "past the last desk" "koompiswipebegin>>$screen $(moved 3 225) workspacev2>>3 $end"

desk 1
mark
swipe begin 460
heard "on over a third desk, first half" "koompiswipebegin>>$screen workspacev2>>2 $end koompiswipebegin>>$screen"
swipe 45 1 end
heard "on over a third desk, second half" "$(moved 3 45) $(moved 3 1) $end"

desk 1
mark
swipe begin 45
desk 2
swipe end
heard "a key changes the desk" "koompiswipebegin>>$screen $(moved 2 45) $end workspacev2>>2"

# What the kernel keeps for a listener is some 280 lines, and the compositor keeps 64 more before it gives the listener up.
slow=$HOME/slow
python3 -u - > "$slow" <<'PY' &
import os, signal, socket
signal.pthread_sigmask(signal.SIG_BLOCK, [signal.SIGUSR1])
s = socket.socket(socket.AF_UNIX)
s.connect(f"{os.environ['XDG_RUNTIME_DIR']}/hypr/{os.environ['HYPRLAND_INSTANCE_SIGNATURE']}/.socket2.sock")
print("connected")
signal.sigwait([signal.SIGUSR1])
for line in s.makefile(errors="replace"):
    print(line, end="")
print("cut off")
PY
busy=$!
wait_for grep -q '^connected$' "$slow" || fail "setup: the second event socket didn't open"
desk 1
mark
swipe begin
for _ in 1 2 3 4 5 6; do
    said=$(hyprctl eval 'for i = 1, 100 do hl.dispatch(hl.dsp.workspace.swipe_sim({ delta = 10 + 20 * (i % 2) })) end')
    [[ $said == ok ]] || fail "setup: a hundred steps: $said"
done
swipe 1 end
mark
kill -USR1 "$busy"
wait_for grep -qxE "custom>>mark-$marks|cut off" "$slow"
got=$(grep -c '^koompiswipe>>' "$slow") all=$(since $((marks - 1)) | grep -o 'koompiswipe>>' | wc -l)
if grep -qx "$end" "$slow" && grep -qx "custom>>mark-$marks" "$slow"; then
    echo "ok   a listener that doesn't read: $got of $all steps, the end, and what came after"
else
    fail "a listener that doesn't read lost its socket after $got of $all steps"
fi
kill "$busy" 2> /dev/null

mark
for words in '' '{}' '{ step = "sideways" }' '{ step = "begin", delta = 4 }' '{ delta = 0/0 }' '{ delta = 1/0 }'; do
    [[ $(hyprctl dispatch "hl.dsp.workspace.swipe_sim($words)" 2>&1) != ok ]] || fail "swipe_sim($words) was taken"
done
heard "words it doesn't know" ""
hyprctl version > /dev/null || fail "the compositor is gone"
exit $failed
