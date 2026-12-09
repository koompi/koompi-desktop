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

if [[ "${1:-}" == --in-unit ]]; then
    printf 1 > "$2"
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
