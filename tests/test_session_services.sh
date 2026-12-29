#!/usr/bin/env bash
# What belongs to a compositor ends with it and starts anew with the next one (koompi-session, end_services): after a
# crash, after a crash while locked, and at a second login into the same user manager (lingering, or within ten seconds
# of the logout). Before that screen sharing offered nothing, and the idle lock was gone unless hypridle happened to
# outlast the gap. A service that ignores SIGTERM holds the next compositor up for ten seconds, not for its own ninety.
#
# The user manager is one for all logins of a person: a second login beside a living one leaves its services alone. And a
# user manager that hangs doesn't keep the compositor from starting.
#
# Against a user manager of the test's own, as in test_shell_unit.sh: its own runtime dir, dots' hyprland-session.target
# and crash watch, and two stand-ins. idle.service has hypridle's unit and gives up when its compositor is gone,
# portal.service has the portal's and stays. The compositor is a script that does what execs.lua does.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SESSION="$REPO_ROOT/dots/.local/bin/koompi-session"
UNITS="$REPO_ROOT/dots/.config/systemd/user"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

live_rt="${KOOMPI_TEST_LIVE_RUNTIME_DIR:-${XDG_RUNTIME_DIR:-}}"
manager=/usr/lib/systemd/systemd
for tool in systemd-run systemctl setsid setpriv "$manager"; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not here"; exit 0; }
done
[[ -n $live_rt && -S $live_rt/systemd/private ]] || { echo "skip: no user manager to hold a test manager"; exit 0; }

# under /tmp: the manager's sockets must fit sun_path's 108 bytes
T="$(mktemp -d /tmp/ss.XXXXXX)" || exit 1
root=""
cleanup() {
    [[ -n $root && -e /sys/fs/cgroup$root/cgroup.kill ]] && echo 1 > "/sys/fs/cgroup$root/cgroup.kill"
    wait 2> /dev/null
    [[ -n "${KEEP:-}" ]] && return
    chmod -R u+rwX "$T" 2> /dev/null
    rm -rf "$T"
}
trap cleanup EXIT
mkdir -p "$T/rt" "$T/units/graphical-session.target.wants" "$T/bin" "$T/nested" "$T/home" "$T/state"
chmod 700 "$T/rt"
for unit in session.slice app.slice {basic,paths,sockets,timers,shutdown,graphical-session,graphical-session-pre}.target; do
    cp "/usr/lib/systemd/user/$unit" "$T/units/" || exit 1
done
cp "$UNITS/hyprland-session.target" "$T/units/"
sed "s|^ExecStart=.*|ExecStart=$(command -v sleep) 300|" "$UNITS/koompi-crash-watch.service" > "$T/units/koompi-crash-watch.service"
printf '[Service]\nType=oneshot\nExecStart=%s\n' "$(command -v false)" > "$T/units/broken.service"
printf '[Unit]\nDescription=session services test\n' > "$T/units/koompi-test.target"
service() { # name, more lines for [Service]
    printf '[Unit]\nPartOf=graphical-session.target\nAfter=graphical-session.target\nConditionEnvironment=WAYLAND_DISPLAY\n[Service]\nExecStart=%s/bin/%s\n%s\n' \
        "$T" "$1" "${2:-}" > "$T/units/$1.service"
    ln -s "../$1.service" "$T/units/graphical-session.target.wants/"
}
service idle Restart=on-failure
service portal
service stubborn
# a name as the login items have it, and not wanted until its turn
rm "$T/units/graphical-session.target.wants/stubborn.service"
stubborn='stub\x2dborn'
mv "$T/units/stubborn.service" "$T/units/$stubborn.service"
ln -s ../koompi-crash-watch.service "$T/units/graphical-session.target.wants/"
printf '#!/usr/bin/env bash\nwhile kill -0 "$HYPRLAND_INSTANCE_SIGNATURE"; do sleep 0.1; done\nexit 1\n' > "$T/bin/idle"
printf '#!/usr/bin/env bash\nexec sleep 300\n' > "$T/bin/portal"
printf '#!/usr/bin/env bash\ntrap "" TERM\nwhile :; do sleep 1; done\n' > "$T/bin/stubborn"
# "crash", "crash-locked" or "clean" is the next line of the plan; it goes on when the test has looked
cat > "$T/bin/Hyprland" <<'STUB'
#!/usr/bin/env bash
args=$*
while (($#)); do [[ $1 == --watchdog-fd ]] && fd=$2; shift; done
sleep 1.6 # about what a real one takes: hypridle's five tries are over by then
echo vax >&"$fd"
PATH=${PATH/"$T/hangs:"/}
mkdir -p "$XDG_RUNTIME_DIR/hypr/$$"
printf '%s\nwayland-1\n' "$$" > "$XDG_RUNTIME_DIR/hypr/$$/hyprland.lock"
systemctl --user set-environment WAYLAND_DISPLAY=wayland-1 "HYPRLAND_INSTANCE_SIGNATURE=$$"
systemctl --user start hyprland-session.target
echo "$$ $args" >> "$T/started"
n=$(wc -l < "$T/started")
until [[ -e $T/go-$n ]]; do sleep 0.1; done
case $(sed -n "${n}p" "$T/plan") in
    crash) kill -KILL $$ ;;
    crash-locked) echo lock >&"$fd"; kill -KILL $$ ;;
esac
echo end >&"$fd"
STUB
printf '#!/bin/sh\nexit 1\n' > "$T/nested/Hyprland"
mkdir "$T/hangs" "$T/knows-no-units"
printf '#!/bin/sh\nexec sleep 60\n' > "$T/hangs/systemctl"
printf '#!/bin/sh\ncase "$*" in *ConsistsOf*) exit 0 ;; esac\nexec %s "$@"\n' "$(command -v systemctl)" > "$T/knows-no-units/systemctl"
chmod +x "$T/bin/"* "$T/nested/Hyprland" "$T/hangs/systemctl" "$T/knows-no-units/systemctl"

XDG_RUNTIME_DIR="$live_rt" systemd-run --user --scope --quiet --collect -p Delegate=yes -p RuntimeMaxSec=300 \
    --unit="koompi-test-session-services-$$.scope" -- env -i PATH="$PATH" HOME="$T/home" XDG_RUNTIME_DIR="$T/rt" \
    SYSTEMD_UNIT_PATH="$T/units" "$manager" --user --unit=koompi-test.target > "$T/manager.log" 2>&1 &
mpid=$!
for _ in $(seq 1 100); do [[ -S $T/rt/systemd/private ]] && break; sleep 0.1; done
cg="$(cut -d: -f3 "/proc/$mpid/cgroup" 2> /dev/null)"
root="${cg%/init.scope}"
[[ -S $T/rt/systemd/private && $cg == */init.scope ]] \
    || { cat "$T/manager.log" >&2; echo "FAIL: the test's user manager did not start" >&2; exit 1; }

# everything below talks to the test's manager only: its runtime dir, and no session bus to fall back on
um() { env -i T="$T" PATH="$T/bin:$PATH" HOME="$T/home" XDG_STATE_HOME="$T/state" XDG_RUNTIME_DIR="$T/rt" "$@"; }
login() { um "$@" timeout 60 bash "$SESSION" < /dev/null > /dev/null 2>&1 & session=$!; }
await_start() {
    for _ in $(seq 1 200); do [[ $(wc -l < "$T/started") -ge $1 ]] && break; sleep 0.1; done
    sleep 1.5
    now=$(sed -n "$1s/ .*//p" "$T/started")
    [[ -n $now ]] || fail "compositor $1 did not start: $(cat "$T/state/koompi/sessions/"*.log 2> /dev/null | tail -3)"
}
pid_of() { um systemctl --user show -p MainPID --value "$1.service"; }
belongs_to() {
    local pid
    pid=$(pid_of "$1")
    ((pid)) || { echo "none, it $(um systemctl --user show -p Result --value "$1.service")"; return; }
    tr '\0' '\n' < "/proc/$pid/environ" | sed -n 's/^HYPRLAND_INSTANCE_SIGNATURE=//p'
}
check() { # $1 when, then more services than the two
    local unit got
    for unit in idle portal "${@:2}"; do
        got=$(belongs_to "$unit")
        [[ $got == "$now" ]] || fail "$1: $unit belongs to ${got:-no compositor}, not to the one that runs, $now"
    done
}

printf '%s\n' crash crash-locked clean crash clean clean clean > "$T/plan"
: > "$T/started"
login
await_start 1
check "the first login"
watch=$(pid_of koompi-crash-watch)
: > "$T/go-1"
await_start 2
check "after a crash"
((watch)) && [[ $(pid_of koompi-crash-watch) == "$watch" ]] || fail "the crash watch did not live through the crash that it has to announce"
((failed)) || echo "ok   after a crash the idle lock and the portal belong to the compositor that runs, and the crash is still announced"

idle=$(pid_of idle)
um PATH="$T/nested:$PATH" WAYLAND_DISPLAY=wayland-1 timeout 20 bash "$SESSION" < /dev/null > /dev/null 2>&1
[[ $(pid_of idle) == "$idle" ]] || fail "a session inside another desktop ended that desktop's idle lock"
((failed)) || echo "ok   a session inside another desktop leaves its services alone"

um PATH="$T/nested:$PATH" timeout 20 bash "$SESSION" < /dev/null > /dev/null 2>&1
[[ $(pid_of idle) == "$idle" ]] || fail "a second login ended the idle lock of the one that runs"
um systemctl --user show-environment | grep -q "^WAYLAND_DISPLAY=" || fail "a second login took the display from the user manager"
((failed)) || echo "ok   a second login beside it, too"

: > "$T/go-2"
await_start 3
[[ $(sed -n 3p "$T/started") == *--locked* ]] || fail "after a crash while locked the next one is not locked"
check "after a crash while locked"
((failed)) || echo "ok   after a crash while locked, too, and the next one starts locked"

: > "$T/go-3"
wait "$session"
ln -s "../$stubborn.service" "$T/units/graphical-session.target.wants/"
um systemctl --user daemon-reload
login
await_start 4
check "at a second login" "$stubborn"
((failed)) || echo "ok   at a second login into the same user manager, too"

: > "$T/go-4"
SECONDS=0
await_start 5
((SECONDS >= 10 && SECONDS <= 16)) || fail "with a service that ignores SIGTERM the next one took $SECONDS s"
check "after a crash with a service that ignores SIGTERM" "$stubborn"
: > "$T/go-5"
wait "$session"
((failed)) || echo "ok   after a crash with a service that ignores SIGTERM, too, and the next one waits ten seconds for it"

um systemctl --user start broken 2> /dev/null
login PATH="$T/knows-no-units:$T/bin:$PATH"
await_start 6
[[ $(um systemctl --user is-failed broken) == failed ]] || fail "a login without services to end reset every failed unit"
: > "$T/go-6"
wait "$session"
SECONDS=0
login PATH="$T/hangs:$T/bin:$PATH"
await_start 7
((SECONDS <= 8)) || fail "with a user manager that hangs the compositor came after $SECONDS s"
: > "$T/go-7"
wait "$session"
((failed)) || echo "ok   a user manager that hangs or knows no units: the compositor starts, and nobody else's failed unit is reset"
exit "$failed"
