#!/usr/bin/env bash
# Start the shell, at login and at every restart, and say so on screen when it
# cannot start. Without the shell there is no bar, notification daemon or polkit
# agent, so a missing or broken quickshell otherwise reads as a desktop that
# silently died. hyprctl notify is drawn by the compositor itself and needs none of them.
#
# The shell runs in a unit of its own, koompi-shell-<n>.scope in the user
# manager's session.slice, whoever starts it. Restarted from a terminal it used
# to stay in that terminal's unit in app.slice, so an OOM kill of the terminal
# took the desktop with it. This copy waits only until the copy in the unit is
# running, so the caller's cgroup keeps nothing. With no user manager, or when
# the unit cannot be made, the shell starts here as it always did.
#
# In the unit this script stays as the shell's supervisor and starts it again
# after a crash. Not a service: a service would lose the caller's environment
# and stdout, and a nested test shell under the same user must stay separate.
set -uo pipefail

config="${qsConfig:-koompi}"
alert() { hyprctl notify 3 600000 "rgb(ff5555)" "KOOMPI shell: $1" >/dev/null; }

if ! command -v qs >/dev/null 2>&1; then
    alert "quickshell is not installed. Install it: sudo pacman -S quickshell"
    exit 1
fi

# env undoes the SIGINT and SIGQUIT a background job starts ignored; the shell and every app it opens would inherit them
start_in_unit() {
    local runtime="${XDG_RUNTIME_DIR:-/run/user/$UID}" self marker pid status
    command -v systemd-run >/dev/null 2>&1 && [[ -S "$runtime/systemd/private" ]] || return 1
    self="$(readlink -f -- "${BASH_SOURCE[0]}")" && marker="$(mktemp "$runtime/koompi-shell.XXXXXX")" || return 1
    env --default-signal=INT,QUIT systemd-run --user --scope --quiet --collect --slice=session.slice \
        --unit="koompi-shell-${SRANDOM:-$RANDOM$RANDOM}.scope" --description="KOOMPI shell" \
        -p OOMPolicy=continue -p ManagedOOMPreference=avoid -- "$self" --in-unit "$marker" &
    pid=$!
    while [[ ! -s "$marker" ]] && kill -0 "$pid" 2>/dev/null; do sleep 0.05; done
    if [[ -s "$marker" ]]; then
        rm -f "$marker"
        return 0
    fi
    rm -f "$marker"
    wait "$pid"
    status=$?
    echo "start_shell.sh: the shell got no unit of its own (systemd-run exited $status); starting it here" >&2
    logger -t koompi-shell -- "no unit of its own (systemd-run exited $status); started in the caller's cgroup" 2>/dev/null
    return 1
}

runtime_koompi="${XDG_RUNTIME_DIR:-/run/user/$UID}/koompi"
owner_file="$runtime_koompi/shell-supervisor"
token="${HYPRLAND_INSTANCE_SIGNATURE:-} $$"
restart_window=120
restart_limit=5
locked_retry="${KOOMPI_SHELL_LOCKED_RETRY:-30}"

say() { logger -t koompi-shell -- "$1" 2>/dev/null; }
owns_shell() { [[ "$(cat "$owner_file" 2>/dev/null)" == "$token" ]]; }
# the shell's lock (modules/koompi/lock/Lock.qml) keeps this file, tagged with its Hyprland instance, while locked
locked_here() {
    [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] \
        && grep -qF "\"instance\":\"$HYPRLAND_INSTANCE_SIGNATURE\"" "$runtime_koompi/lock-state.json" 2>/dev/null
}
# the TERM trap: stops whatever runs in the background, the shell or a nap, and leaves with it
# shellcheck disable=SC2329
on_term() {
    local pids
    pids="$(jobs -p)"
    # shellcheck disable=SC2086 # one pid per word
    [[ -n "$pids" ]] && kill -TERM $pids 2>/dev/null
    wait
    exit 143
}
nap() { sleep "$1" & wait "$!"; }

# The newest start owns the shell. A token, not flock: a held lock is inherited by every app the shell opens.
# A supervisor from an earlier start that is still running stops with its shell before this one starts its own.
take_over() {
    local old pid
    old="$(cat "$owner_file" 2>/dev/null)"
    mkdir -p "$runtime_koompi" && printf '%s\n' "$token" > "$owner_file.$$" && mv -f "$owner_file.$$" "$owner_file" || return 1
    pid="${old##* }"
    [[ "$pid" =~ ^[0-9]+$ && "$pid" != "$$" ]] || return 0
    tr '\0' '\n' < "/proc/$pid/cmdline" 2>/dev/null | grep -qx -- --in-unit || return 0
    kill -TERM "$pid" 2>/dev/null || return 0
    for _ in $(seq 100); do kill -0 "$pid" 2>/dev/null || return 0; sleep 0.1; done
    return 0
}

# quickshell's own handler would relaunch a crash in place, unseen here, and open a crash window of its own
run_shell() {
    QT_QPA_PLATFORM=wayland QS_DISABLE_CRASH_HANDLER=1 env --default-signal=INT,QUIT qs -c "$config" &
    wait "$!"
}

# 0 is a clean exit, 143 SIGTERM (every reload and update stops it so), 129 and 130 a hangup or Ctrl+C
supervise() {
    local status now t recent=() kept=()
    trap on_term TERM
    while owns_shell; do
        run_shell
        status=$?
        case "$status" in 0 | 129 | 130 | 143) exit "$status" ;; esac
        now=$SECONDS
        for t in "${recent[@]}"; do (( now - t < restart_window )) && kept+=("$t"); done
        recent=("${kept[@]}") && kept=()
        if (( ${#recent[@]} < restart_limit )); then
            nap 1
        elif locked_here; then
            say "quickshell exited with status $status under the lock, past $restart_limit restarts; trying again in ${locked_retry}s"
            nap "$locked_retry"
        else
            say "quickshell exited with status $status; $restart_limit restarts in ${restart_window}s, not restarting"
            alert "keeps crashing (status $status). Ctrl+Super+R tries again. See: qs log -c $config"
            exit "$status"
        fi
        # logout exits the compositor first, and the next login starts the shell itself
        timeout 2 hyprctl version >/dev/null 2>&1 || { say "quickshell exited with status $status; Hyprland is gone, not restarting"; exit "$status"; }
        owns_shell || exit 0
        recent+=("$SECONDS")
        say "quickshell exited with status $status; restart ${#recent[@]} of $restart_limit in ${restart_window}s"
    done
    exit 0
}

if [[ "${1:-}" == --in-unit ]]; then
    printf 1 > "$2"
    take_over && supervise
    say "could not write $owner_file; the shell runs once, unsupervised"
elif start_in_unit; then
    exit 0
fi

# The shell draws through layer-shell, which XWayland has no notion of, so it
# opts out of the session-wide xcb default that the global menu needs.
started=$SECONDS
QT_QPA_PLATFORM=wayland qs -c "$config"
status=$?
# 143 is SIGTERM, how every restart stops it
if (( status != 0 && status != 143 && SECONDS - started < 15 )); then
    alert "quickshell exited with status $status right after starting. See: qs log -c $config"
fi
exit "$status"
