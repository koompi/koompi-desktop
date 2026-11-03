#!/usr/bin/env bash
# control.sh running|start|stop - the EasyEffects this session runs, and only that one.
#
# Native EasyEffects listens on $XDG_RUNTIME_DIR/EasyEffectsServer, and
# `easyeffects --quit` asks that instance to quit. A shell in a nested test session has
# its own XDG_RUNTIME_DIR, so it neither sees nor stops the desktop's instance; the old
# `pidof easyeffects` and `pkill easyeffects` reached every one the user ran.
# Flatpak's instances are per user, not per runtime dir, so they are only touched from
# the login session's own runtime dir.
#
# start needs this session's PipeWire: without it EasyEffects aborts, and in a nested
# test session each abort's crash report toasted the desktop.
set -uo pipefail

app=com.github.wwmm.easyeffects
uid="$UID"
runtime="${XDG_RUNTIME_DIR:-/run/user/$uid}"
socket="$runtime/EasyEffectsServer"

# a socket left by a crashed instance has no process behind it
native_running() { [[ -S "$socket" ]] && pidof easyeffects > /dev/null 2>&1; }
login_session() { [[ "$runtime" == "/run/user/$uid" ]]; }
flatpak_running() {
    login_session && command -v flatpak > /dev/null 2>&1 \
        && flatpak ps --columns=application 2> /dev/null | grep -qx "$app"
}

case "${1:-}" in
    running)
        native_running || flatpak_running
        ;;
    start)
        pw="${PIPEWIRE_REMOTE:-pipewire-0}"
        [[ "$pw" == /* ]] || pw="${PIPEWIRE_RUNTIME_DIR:-$runtime}/$pw"
        if [[ ! -S "$pw" ]]; then
            echo "control.sh: no PipeWire at $pw; not starting EasyEffects" >&2
            exit 1
        fi
        command -v easyeffects > /dev/null 2>&1 && exec easyeffects --hide-window --service-mode
        exec flatpak run "$app" --hide-window --service-mode
        ;;
    stop)
        if native_running; then
            timeout 10 easyeffects --quit > /dev/null 2>&1
        elif flatpak_running; then
            flatpak kill "$app"
        fi
        ;;
    *)
        echo "usage: control.sh running|start|stop" >&2
        exit 2
        ;;
esac
