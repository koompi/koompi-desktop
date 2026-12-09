#!/usr/bin/env bash
# The shell gets a unit of its own, koompi-shell-<n>.scope in the user manager's session.slice, whoever starts
# it: the login (start_shell.sh), koompi-reload, ./setup update's and koompi update's restarts, and the restart
# bind. Restarted from a terminal it used to stay in that terminal's unit in app.slice (on 2026-12-09 the live
# shell sat in herdr's hc-hold-*.service), so an OOM kill of the terminal took the desktop with it.
#
# Every path runs against a user manager of the test's own: systemd --user in a delegated scope, with its own
# runtime dir and only the stock slices and dots/.config/systemd/user on its unit path. Each restart runs inside
# a stand-in terminal, a service in that manager's app.slice, which is then stopped: the shell must outlive it.
# Checked as well: the shell keeps its caller's environment and stdout and its child daemon on a pipe, a restart
# raises no alert, systemd applies the session.slice drop-in, a failed systemd-run still starts the shell, and
# the migration that brings the drop-in to packaged homes. qs, hyprctl and loginctl are stubs.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
DROPIN="$REPO_ROOT/dots/.config/systemd/user/session.slice.d/10-koompi.conf"
MIGRATION="$REPO_ROOT/sdata/migrations/1796833269-session-slice-dropin.sh"
KEYBINDS="$REPO_ROOT/dots/.config/hypr/hyprland/keybinds.lua"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

# --- the migration: no user manager needed --------------------------------
mhome="$(mktemp -d)"
trap 'rm -rf "$mhome"' EXIT
migrate() { HOME="$mhome" XDG_CONFIG_HOME="$mhome/.config" bash -euo pipefail "$MIGRATION" > /dev/null; }
mdrop="$mhome/.config/systemd/user/session.slice.d/10-koompi.conf"
migrate || fail "the migration failed in a home with no KOOMPI config"
[[ -e "$mdrop" ]] && fail "the migration wrote the drop-in into a home that is not a KOOMPI desktop"
mkdir -p "$mhome/.config/hypr/hyprland" && : > "$mhome/.config/hypr/hyprland/execs.lua"
migrate || fail "the migration failed"
cmp -s "$mdrop" "$DROPIN" || fail "the migration's drop-in is not dots' session.slice.d/10-koompi.conf byte for byte"
printf '[Slice]\nCPUWeight=150\n' > "$mdrop"
migrate || fail "a second run of the migration failed"
grep -qx 'CPUWeight=150' "$mdrop" || fail "the migration overwrote a drop-in the user already had"

# --- a user manager of the test's own -------------------------------------
live_rt="${KOOMPI_TEST_LIVE_RUNTIME_DIR:-${XDG_RUNTIME_DIR:-}}"
manager=/usr/lib/systemd/systemd
for tool in systemd-run systemctl "$manager"; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not here; the units were not checked"; exit "$failed"; }
done
[[ -n $live_rt && -S $live_rt/systemd/private ]] \
    || { echo "skip: no user manager to hold a test manager; the units were not checked"; exit "$failed"; }

# under /tmp: the manager's sockets must fit sun_path's 108 bytes
T="$(mktemp -d /tmp/su.XXXXXX)" || exit 1
root=""
cleanup() {
    [[ -n $root && -e /sys/fs/cgroup$root/cgroup.kill ]] && echo 1 > "/sys/fs/cgroup$root/cgroup.kill"
    wait 2> /dev/null
    chmod -R u+rwX "$T" 2> /dev/null
    rm -rf "$T" "$mhome"
}
trap cleanup EXIT
mkdir -p "$T/rt" "$T/units" "$T/bin" "$T/probe" "$T/home/.config/hypr/hyprland/scripts" "$T/data"
chmod 700 "$T/rt"
for unit in session.slice app.slice background.slice; do
    [[ -f /usr/lib/systemd/user/$unit ]] && cp "/usr/lib/systemd/user/$unit" "$T/units/"
done
printf '[Unit]\nDescription=shell unit test\n' > "$T/units/koompi-test.target"
ln -s "$REPO_ROOT/dots/.config/hypr/hyprland/scripts/start_shell.sh" "$T/home/.config/hypr/hyprland/scripts/start_shell.sh"
ln -s "$REPO_ROOT/dots/.local/share/koompi" "$T/data/koompi"

# a stand-in qs -c koompi: says where it runs and what it was handed, talks to a child daemon over a pipe, and
# dies of SIGTERM like the real one. bash straight from the shebang, so the process is named qs, and no
# subshells once started, or pgrep -x qs would count them as shells.
printf '#!%s\n' "$(command -v bash)" > "$T/bin/qs"
cat >> "$T/bin/qs" <<'STUB'
[[ "${1:-}" == -c ]] || exit 0
[[ -z "${STUB_EXIT:-}" ]] || exit "$STUB_EXIT"
out="$PROBE_DIR/qs-$$"
read -r cg < /proc/self/cgroup
printf 'cgroup=%s\nqpa=%s\nprobe=%s\n' "${cg#0::}" "${QT_QPA_PLATFORM:-}" "${SHELL_UNIT_PROBE:-}" > "$out"
coproc DAEMON { exec "$PROBE_BIN/shelld-probe"; }
printf 'ping\n' >&"${DAEMON[1]}"
read -r reply <&"${DAEMON[0]}"
read -r dcg < "/proc/$DAEMON_PID/cgroup"
printf 'daemon=%s|%s\nready\n' "$reply" "${dcg#0::}" >> "$out"
echo "qs-stdout $$"
sleep 120 &
s=$!
trap 'kill "$DAEMON_PID" "$s" 2> /dev/null; trap - TERM; kill -TERM $$' TERM
wait "$s"
STUB
printf '#!/usr/bin/env bash\nwhile IFS= read -r line; do printf "pong %%s\\n" "$line"; done\n' > "$T/bin/shelld-probe"
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> "%s/hyprctl.log"\n' "$T" > "$T/bin/hyprctl"
printf '#!/usr/bin/env bash\nexit 0\n' > "$T/bin/loginctl"
# the bind's text is run below: a killall in it must not reach the live shell
for guard in killall pkill; do
    printf '#!/usr/bin/env bash\nprintf "%%s\\n" "%s $*" >> "%s/guards.log"\n' "$guard" "$T" > "$T/bin/$guard"
done
chmod +x "$T/bin/"*
: > "$T/hyprctl.log"

XDG_RUNTIME_DIR="$live_rt" systemd-run --user --scope --quiet --collect -p Delegate=yes -p RuntimeMaxSec=300 \
    --unit="koompi-test-shell-unit-$$.scope" -- env -i PATH="$PATH" HOME="$T/home" XDG_RUNTIME_DIR="$T/rt" \
    SYSTEMD_UNIT_PATH="$T/units:$REPO_ROOT/dots/.config/systemd/user" KOOMPI_RUNSH_RUN="${KOOMPI_RUNSH_RUN:-}" \
    "$manager" --user --unit=koompi-test.target > "$T/manager.log" 2>&1 &
mpid=$!
for _ in $(seq 1 100); do [[ -S $T/rt/systemd/private ]] && break; sleep 0.1; done
cg="$(cut -d: -f3 "/proc/$mpid/cgroup" 2> /dev/null)"
root="${cg%/init.scope}"
[[ -S $T/rt/systemd/private && $cg == */init.scope ]] \
    || { cat "$T/manager.log" >&2; echo "FAIL: the test's user manager did not start" >&2; exit 1; }

# everything below talks to the test's manager only: its runtime dir, and no session bus to fall back on
um() { env -u DBUS_SESSION_BUS_ADDRESS XDG_RUNTIME_DIR="$T/rt" "$@"; }
probe_env=(PATH="$T/bin:$REPO_ROOT/dots/.local/bin:$PATH" HOME="$T/home" XDG_CONFIG_HOME="$T/home/.config"
    XDG_DATA_HOME="$T/data" XDG_RUNTIME_DIR="$T/rt" HYPRLAND_INSTANCE_SIGNATURE=koompi-test NO_COLOR=1
    SHELL_UNIT_PROBE=carried PROBE_DIR="$T/probe" PROBE_BIN="$T/bin" KOOMPI_RUNSH_RUN="${KOOMPI_RUNSH_RUN:-}")

shell_pid=""
# the newest stand-in shell that has finished reporting, other than $1
await_shell() {
    local f pid
    for _ in $(seq 1 150); do
        for f in "$T"/probe/qs-*; do
            pid="${f##*-}"
            [[ $pid != "$1" ]] && grep -qx ready "$f" 2> /dev/null && kill -0 "$pid" 2> /dev/null && { shell_pid=$pid; return 0; }
        done
        sleep 0.1
    done
    return 1
}
# $1 the path's name: the shell runs, in session.slice/koompi-shell-<n>.scope, with its caller's environment
check_shell() {
    local f="$T/probe/qs-$shell_pid" cg unit props
    cg="$(sed -n 's/^cgroup=//p' "$f")"
    unit="${cg##*/}"
    [[ $cg == "$root"/* && ${cg#"$root"} =~ ^/session\.slice/koompi-shell-[0-9]+\.scope$ ]] \
        || { fail "$1: the shell runs in ${cg#"$root"}, not session.slice/koompi-shell-<n>.scope"; return 1; }
    grep -qx 'qpa=wayland' "$f" || fail "$1: the shell was not pinned to wayland: $(grep '^qpa=' "$f")"
    grep -qx 'probe=carried' "$f" || fail "$1: the shell lost its caller's environment"
    grep -qxF "daemon=pong ping|$cg" "$f" || fail "$1: the child daemon did not answer on its pipe from the shell's unit: $(grep '^daemon=' "$f")"
    props="$(um systemctl --user show -p Slice -p OOMPolicy -p ManagedOOMPreference "$unit")"
    for kv in Slice=session.slice OOMPolicy=continue ManagedOOMPreference=avoid; do
        grep -qx "$kv" <<< "$props" || fail "$1: $unit does not have $kv: $(tr '\n' ' ' <<< "$props")"
    done
}
# $1 name, $2 command: run it in a stand-in terminal, stop the terminal, and the shell it started outlives it
restart_from_terminal() {
    local before=$shell_pid envs=() kv
    for kv in "${probe_env[@]}"; do envs+=(-E "$kv"); done
    um systemd-run --user --quiet --collect --unit="$1.service" --slice=app.slice -p DefaultDependencies=no "${envs[@]}" -- \
        bash -c "$2 > '$T/$1.out' 2>&1; : > '$T/$1.done'; exec sleep 120" || { fail "$1: the stand-in terminal did not start"; return; }
    for _ in $(seq 1 200); do [[ -e $T/$1.done ]] && break; sleep 0.1; done
    [[ -e $T/$1.done ]] || { fail "$1: did not finish: $(cat "$T/$1.out")"; return; }
    await_shell "$before" || { fail "$1: no shell came back: $(cat "$T/$1.out")"; return; }
    kill -0 "$before" 2> /dev/null && fail "$1: the shell it replaced is still running"
    check_shell "$1"
    um systemctl --user stop "$1.service"
    sleep 0.5
    kill -0 "$shell_pid" 2> /dev/null || fail "$1: stopping the terminal's unit stopped the shell it had started"
}

# 1. login: Hyprland runs start_shell.sh in its session scope; a scope of the test's manager stands in for it
um env "${probe_env[@]}" systemd-run --user --scope --quiet --collect --unit=login-stand-in.scope -- \
    "$T/home/.config/hypr/hyprland/scripts/start_shell.sh" > "$T/login.out" 2>&1 &
login=$!
if await_shell ""; then
    check_shell login
    for _ in $(seq 1 50); do kill -0 "$login" 2> /dev/null || break; sleep 0.1; done
    kill -0 "$login" 2> /dev/null && fail "login: start_shell.sh still waits in its caller's cgroup"
    grep -qx "qs-stdout $shell_pid" "$T/login.out" || fail "login: the shell's stdout did not reach its caller's: $(cat "$T/login.out")"
else
    fail "login: start_shell.sh started no shell: $(cat "$T/login.out")"
fi

# 2. the restarts, each from a terminal; the bind runs as Hyprland would, through sh -c
restart_from_terminal reload koompi-reload
restart_from_terminal setup "source '$REPO_ROOT/sdata/lib/common.sh'; reload_session"
grep -q 'shell restarted' "$T/setup.out" 2> /dev/null || fail "setup: reload_session did not say the shell came back: $(cat "$T/setup.out")"
restart_from_terminal update "KOOMPI_UPDATE_LIBRARY=1 source '$REPO_ROOT/dots/.local/share/koompi/libexec/update'; reload_session"
grep -q 'shell restarted' "$T/update.out" 2> /dev/null || fail "update: reload_session did not say the shell came back: $(cat "$T/update.out")"
bind="$(sed -n 's/^hl\.bind("CTRL + SUPER + R", hl\.dsp\.exec_cmd("\(.*\)"), {.*/\1/p' "$KEYBINDS")"
[[ -n $bind ]] || fail "keybinds.lua has no CTRL + SUPER + R bind this test can read"
[[ -z $bind ]] || restart_from_terminal bind "sh -c '$bind'"
started=("$T"/probe/qs-*)
[[ ${#started[@]} -eq 5 ]] || fail "five starts made ${#started[@]} shells"
grep -q '^notify' "$T/hyprctl.log" && fail "a restart raised the compositor's alert: $(grep '^notify' "$T/hyprctl.log")"

# 3. the shell's own crash restarts (the lock's deferred restart, Search's Reload) go through koompi-reload
grep -q 'exec koompi-reload' "$REPO_ROOT/dots/.config/quickshell/koompi/modules/koompi/lock/Lock.qml" \
    || fail "the lock's deferred restart no longer runs koompi-reload"
grep -q 'execDetached(\["koompi-reload"\])' "$REPO_ROOT/dots/.config/quickshell/koompi/services/commandTree/Entries.qml" \
    || fail "Search's Reload no longer runs koompi-reload"

# 4. session.slice as systemd applies the drop-in
sl="/sys/fs/cgroup$root/session.slice"
[[ "$(cat "$sl/cpu.weight" 2> /dev/null)" == 200 ]] || fail "session.slice has cpu.weight $(cat "$sl/cpu.weight" 2> /dev/null), want 200"
[[ "$(cat "$sl/memory.low" 2> /dev/null)" == $((768 << 20)) ]] || fail "session.slice has memory.low $(cat "$sl/memory.low" 2> /dev/null), want 768M"
[[ "$(cat "$sl/memory.swap.max" 2> /dev/null)" == max ]] || fail "session.slice has a swap limit: $(cat "$sl/memory.swap.max" 2> /dev/null)"
um systemd-analyze --user verify session.slice > "$T/verify.out" 2>&1
grep -Eiq 'unknown|ignoring' "$T/verify.out" && fail "the drop-in has a line systemd ignores: $(cat "$T/verify.out")"

# 5. a systemd-run that makes no unit still leaves a shell, started where it was asked for
printf '#!/usr/bin/env bash\nexit 1\n' > "$T/bin/systemd-run"
chmod +x "$T/bin/systemd-run"
out="$(env "${probe_env[@]}" STUB_EXIT=7 "$T/home/.config/hypr/hyprland/scripts/start_shell.sh" 2>&1)"
rc=$?
[[ $rc -eq 7 ]] || fail "with systemd-run failing, start_shell.sh did not run the shell itself (exit $rc): $out"
grep -q 'got no unit of its own' <<< "$out" || fail "with systemd-run failing, start_shell.sh did not say so: $out"

(( failed == 0 )) || exit 1
echo "ok: the shell runs in its own unit under session.slice from every start path, and outlives the terminal that started it"
