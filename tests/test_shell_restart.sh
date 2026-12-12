#!/usr/bin/env bash
# The shell comes back after a crash (self-healing H1). start_shell.sh stays in the shell's unit,
# koompi-shell-<n>.scope, as its supervisor:
#   1. a crash (139) once: one new shell, in the same scope, and no alert;
#   2. a crash every time: five restarts, one alert, then nothing more;
#   3. SIGTERM, as every reload sends, to a restarted shell: no restart, no alert, the supervisor exits 143;
#   4. a second start during the 1 s back-off, and a second start while a restarted shell runs: one shell after;
#   5. Hyprland gone (hyprctl fails): no restart, no alert;
#   6. past the limit while lock-state.json names this Hyprland instance: it keeps trying, on a shortened interval;
#   7. an OOM kill (137) is restarted too.
# Quickshell's own crash handler is off in the unit: it relaunches a crash in place, unseen by the supervisor.
# Runs against a user manager of the test's own, as test_shell_unit.sh does. qs, hyprctl and logger are stubs.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
START="$REPO_ROOT/dots/.config/hypr/hyprland/scripts/start_shell.sh"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

live_rt="${KOOMPI_TEST_LIVE_RUNTIME_DIR:-${XDG_RUNTIME_DIR:-}}"
manager=/usr/lib/systemd/systemd
for tool in systemd-run systemctl "$manager"; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not here"; exit 0; }
done
[[ -n $live_rt && -S $live_rt/systemd/private ]] || { echo "skip: no user manager to hold a test manager"; exit 0; }

# under /tmp: the manager's sockets must fit sun_path's 108 bytes
T="$(mktemp -d /tmp/sr.XXXXXX)" || exit 1
root=""
direct=""
cleanup() {
    [[ -n $direct ]] && kill -TERM "$direct" 2> /dev/null
    [[ -n $root && -e /sys/fs/cgroup$root/cgroup.kill ]] && echo 1 > "/sys/fs/cgroup$root/cgroup.kill"
    wait 2> /dev/null
    chmod -R u+rwX "$T" 2> /dev/null
    rm -rf "$T"
}
trap cleanup EXIT
mkdir -p "$T/rt" "$T/units" "$T/bin" "$T/probe"
chmod 700 "$T/rt"
for unit in session.slice app.slice background.slice; do
    [[ -f /usr/lib/systemd/user/$unit ]] && cp "/usr/lib/systemd/user/$unit" "$T/units/"
done
printf '[Unit]\nDescription=shell restart test\n' > "$T/units/koompi-test.target"

# a stand-in qs -c koompi: start n takes line n of $PROBE_DIR/plan, an exit status or "stay" (the default), and
# says where it ran. bash straight from the shebang and no subshells, so each start is one process named qs.
printf '#!%s\n' "$(command -v bash)" > "$T/bin/qs"
cat >> "$T/bin/qs" <<'STUB'
[[ "${1:-}" == -c ]] || exit 0
n=$(($(cat "$PROBE_DIR/count" 2> /dev/null || echo 0) + 1))
printf '%s\n' "$n" > "$PROBE_DIR/count"
plan="$(sed -n "${n}p" "$PROBE_DIR/plan" 2> /dev/null)"
read -r cg < /proc/self/cgroup
printf 'n=%s\ncgroup=%s\nhandler=%s\nready\n' "$n" "${cg#0::}" "${QS_DISABLE_CRASH_HANDLER:-on}" > "$PROBE_DIR/qs-$$"
[[ $plan =~ ^[0-9]+$ ]] && exit "$plan"
sleep 120 &
s=$!
trap 'kill "$s" 2> /dev/null; trap - TERM; kill -TERM $$' TERM
wait "$s"
STUB
# hyprctl answers until $T/hypr-gone exists, as a compositor that has exited would not
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> "%s/hyprctl.log"\n[[ -e "%s/hypr-gone" ]] && exit 4\nexit 0\n' "$T" "$T" > "$T/bin/hyprctl"
printf '#!/usr/bin/env bash\n[[ $1 == -t ]] && shift 2\n[[ $1 == -- ]] && shift\nprintf "%%s\\n" "$*" >> "%s/logger.log"\n' "$T" > "$T/bin/logger"
chmod +x "$T/bin/"*

XDG_RUNTIME_DIR="$live_rt" systemd-run --user --scope --quiet --collect -p Delegate=yes -p RuntimeMaxSec=300 \
    --unit="koompi-test-shell-restart-$$.scope" -- env -i PATH="$PATH" HOME="$T" XDG_RUNTIME_DIR="$T/rt" \
    SYSTEMD_UNIT_PATH="$T/units:$REPO_ROOT/dots/.config/systemd/user" \
    "$manager" --user --unit=koompi-test.target > "$T/manager.log" 2>&1 &
mpid=$!
for _ in $(seq 1 100); do [[ -S $T/rt/systemd/private ]] && break; sleep 0.1; done
cg="$(cut -d: -f3 "/proc/$mpid/cgroup" 2> /dev/null)"
root="${cg%/init.scope}"
[[ -S $T/rt/systemd/private && $cg == */init.scope ]] \
    || { cat "$T/manager.log" >&2; echo "FAIL: the test's user manager did not start" >&2; exit 1; }

um() { env -u DBUS_SESSION_BUS_ADDRESS XDG_RUNTIME_DIR="$T/rt" "$@"; }
probe_env=(PATH="$T/bin:$PATH" HOME="$T" XDG_RUNTIME_DIR="$T/rt" HYPRLAND_INSTANCE_SIGNATURE=koompi-test
    PROBE_DIR="$T/probe" KOOMPI_SHELL_LOCKED_RETRY=2 NO_COLOR=1)

# $@ the plan, one status or "stay" per start
fresh() {
    um systemctl --user stop 'koompi-shell-*.scope' 2> /dev/null
    for _ in $(seq 1 50); do [[ -z "$(live_shells)" ]] && break; sleep 0.1; done
    rm -f "$T"/probe/qs-* "$T/probe/count" "$T/hypr-gone" "$T/rt/koompi/lock-state.json"
    : > "$T/hyprctl.log"
    : > "$T/logger.log"
    printf '%s\n' "$@" > "$T/probe/plan"
}
start() { um env "${probe_env[@]}" "$START" > "$T/start.out" 2>&1 || fail "$1: start_shell.sh failed: $(cat "$T/start.out")"; }
starts() { cat "$T/probe/count" 2> /dev/null || echo 0; }
live_shells() {
    local f
    for f in "$T"/probe/qs-*; do [[ -e $f ]] && kill -0 "${f##*-}" 2> /dev/null && echo "${f##*-}"; done
}
# $1 how many starts, $2 seconds to wait for them
await_starts() {
    for _ in $(seq 1 $(($2 * 10))); do (( $(starts) >= $1 )) && return 0; sleep 0.1; done
    return 1
}
# the qs of start $1
shell_of() { grep -lx "n=$1" "$T"/probe/qs-* 2> /dev/null | head -1; }
supervisor() { local t; read -r t < "$T/rt/koompi/shell-supervisor" 2> /dev/null && echo "${t##* }"; }
alerts() { grep -c '^notify' "$T/hyprctl.log"; }

# 1. one crash: one new shell, in the same scope, no alert
fresh 139 stay
start crash-once
if await_starts 2 5; then
    sleep 0.3
    a="$(sed -n 's/^cgroup=//p' "$(shell_of 1)")"
    b="$(sed -n 's/^cgroup=//p' "$(shell_of 2)")"
    [[ $a == "$b" && ${a#"$root"} =~ ^/session\.slice/koompi-shell-[0-9]+\.scope$ ]] \
        || fail "crash-once: the new shell runs in ${b#"$root"}, not the first one's ${a#"$root"}"
    [[ "$(live_shells | wc -l)" -eq 1 ]] || fail "crash-once: $(live_shells | wc -l) shells run after one crash"
    grep -qx 'handler=1' "$(shell_of 2)" \
        || fail "crash-once: quickshell's own crash handler is on in the unit, so it relaunches in place and the supervisor never sees the crash"
    grep -q 'status 139; restart 1 of 5' "$T/logger.log" || fail "crash-once: the restart was not logged: $(cat "$T/logger.log")"
else
    fail "crash-once: no new shell after a crash ($(starts) starts)"
fi
(( $(alerts) == 0 )) || fail "crash-once: one crash raised an alert: $(grep '^notify' "$T/hyprctl.log")"

# 2. a crash every time: five restarts, one alert, then nothing more
fresh 139 139 139 139 139 139 139 139 139
start crash-loop
await_starts 6 12 || fail "crash-loop: $(starts) starts, want the first and five restarts"
sleep 3
(( $(starts) == 6 )) || fail "crash-loop: $(starts) starts, want 6: the limit did not hold"
(( $(alerts) == 1 )) || fail "crash-loop: $(alerts) alerts, want 1"
grep -q '^notify 3 .*keeps crashing (status 139)\. Ctrl+Super+R tries again\. See: qs log -c koompi' "$T/hyprctl.log" \
    || fail "crash-loop: the alert does not say it keeps crashing: $(grep '^notify' "$T/hyprctl.log")"
[[ -n "$(supervisor)" ]] && kill -0 "$(supervisor)" 2> /dev/null && fail "crash-loop: the supervisor still runs past the limit"

# 3. SIGTERM to a restarted shell, as stop_processes sends it: no restart, no alert
fresh 139 stay stay
start sigterm
if await_starts 2 5 && sleep 0.3 && pid="$(basename "$(shell_of 2)")" && pid="${pid#qs-}" && [[ -n $pid ]]; then
    sup="$(supervisor)"
    kill -TERM "$pid"
    sleep 2.5
    (( $(starts) == 2 )) || fail "sigterm: a SIGTERM was restarted ($(starts) starts)"
    kill -0 "$sup" 2> /dev/null && fail "sigterm: the supervisor outlived a SIGTERM to its shell"
else
    fail "sigterm: the first crash was not restarted, so there was no restarted shell to stop"
fi
(( $(alerts) == 0 )) || fail "sigterm: an alert: $(grep '^notify' "$T/hyprctl.log")"
# the supervisor's own status, run where the test can wait on it
fresh stay
env -u DBUS_SESSION_BUS_ADDRESS "${probe_env[@]}" "$START" --in-unit "$T/marker" > /dev/null 2>&1 &
direct=$!
if await_starts 1 5; then
    sleep 0.3
    pid="$(live_shells | head -1)"
    kill -TERM "$pid"
    wait "$direct"
    rc=$?
    (( rc == 143 )) || fail "sigterm: the supervisor exited $rc after its shell's SIGTERM, want 143"
else
    fail "sigterm: the supervisor started no shell"
fi
direct=""

# 4. a second start while the first supervisor waits out its 1 s: one shell, the second start's
fresh 139 stay stay
start race-backoff
await_starts 1 5
sleep 0.2
start race-backoff
sleep 2.5
[[ "$(live_shells | wc -l)" -eq 1 ]] || fail "race-backoff: $(live_shells | wc -l) shells after a start during the back-off"
(( $(starts) == 2 )) || fail "race-backoff: $(starts) starts, want 2: the first supervisor restarted after it lost the shell"
# and while the first supervisor's restarted shell runs: it stops, with its shell
fresh 139 stay stay
start race-takeover
await_starts 2 5 || fail "race-takeover: the first crash was not restarted"
sleep 0.3
first="$(supervisor)"
start race-takeover
sleep 1.5
[[ "$(live_shells | wc -l)" -eq 1 ]] || fail "race-takeover: $(live_shells | wc -l) shells after a second start"
[[ -n $first ]] && kill -0 "$first" 2> /dev/null && fail "race-takeover: the first supervisor still runs"

# 5. Hyprland gone: no restart, no alert
fresh 139 stay
: > "$T/hypr-gone"
start hypr-gone
sleep 2.5
(( $(starts) == 1 )) || fail "hypr-gone: $(starts) starts with no Hyprland to draw on"
(( $(alerts) == 0 )) || fail "hypr-gone: an alert for a compositor that is gone: $(grep '^notify' "$T/hyprctl.log")"
grep -q 'Hyprland is gone' "$T/logger.log" || fail "hypr-gone: it did not say why it stopped: $(cat "$T/logger.log")"

# 6. past the limit under this instance's lock: no alert, and it tries again after the interval
fresh 139 139 139 139 139 139 139 139 stay
mkdir -p "$T/rt/koompi"
printf '{"instance":"koompi-test","workspaces":{}}' > "$T/rt/koompi/lock-state.json"
start locked
await_starts 6 12 || fail "locked: $(starts) starts before the limit"
await_starts 7 6 || fail "locked: no retry past the limit under the lock ($(starts) starts)"
(( $(alerts) == 0 )) || fail "locked: an alert under the lock: $(grep '^notify' "$T/hyprctl.log")"
grep -q 'under the lock' "$T/logger.log" || fail "locked: the retry was not logged: $(cat "$T/logger.log")"

# 7. an OOM kill of the shell is restarted
fresh 137 stay
start oom
await_starts 2 5 || fail "oom: an OOM kill (137) was not restarted"
(( $(alerts) == 0 )) || fail "oom: an alert: $(grep '^notify' "$T/hyprctl.log")"

(( failed == 0 )) || exit 1
echo "ok: the shell comes back after a crash, stops at five restarts in 120 s unless locked, and never on a SIGTERM, a lost Hyprland or a newer start"
