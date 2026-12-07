#!/usr/bin/env bash
# The kdeconnectd D-Bus override left the repo, but the files step never deletes
# from ~/.local/share, so existing homes kept a copy that shadows kdeconnect's own
# service file. The migration removes KOOMPI's copy, and only that copy.
set -uo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

shopt -s nullglob
found=("$ROOT"/sdata/migrations/*-remove-kdeconnect-wayland-override.sh)
[[ ${#found[@]} -eq 1 ]] || fail "expected one remove-kdeconnect-wayland-override migration, found ${#found[@]}"
MIG="${found[0]}"

[[ ! -e "$ROOT/dots/.local/share/dbus-1/services/org.kde.kdeconnect.service" ]] \
    || fail "dots/ ships the override again, so the migration would remove what setup puts back"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

run() {
    HOME="$1" XDG_DATA_HOME="$1/.local/share" bash -euo pipefail "$MIG" 2>&1 \
        || fail "the migration exited non-zero for $1"
}

shipped() {
    cat <<'EOF'
[D-BUS Service]
# Overrides /usr/share/dbus-1/services/org.kde.kdeconnect.service.
#
# env.lua sets QT_QPA_PLATFORM=wayland session wide so Qt apps export their menubar
# over D-Bus for the global menu. kdeconnectd inherits it from the systemd user
# environment, and mousepadplugin.cpp picks its input backend from
# QGuiApplication::platformName(): on xcb it takes X11RemoteInput, whose XTest
# events reach only the Xwayland pointer and never Hyprland's, so Remote Input
# from the phone moves nothing. On wayland it takes WaylandRemoteInput, which
# drives the RemoteDesktop portal that koompi-remotedesktop-portal serves.
# The daemon has no menubar, so it loses nothing by leaving xcb.
Name=org.kde.kdeconnect
Exec=/usr/bin/env QT_QPA_PLATFORM=wayland /usr/bin/kdeconnectd
EOF
}

# A home as setup left it, with a neighbour that is not ours to touch.
home="$tmp/home"
dir="$home/.local/share/dbus-1/services"
mkdir -p "$dir"
shipped > "$dir/org.kde.kdeconnect.service"
echo keep > "$dir/org.freedesktop.impl.portal.desktop.koompi.service"
out="$(run "$home")"
[[ ! -e "$dir/org.kde.kdeconnect.service" ]] || fail "KOOMPI's override is still there: $out"
[[ -f "$dir/org.freedesktop.impl.portal.desktop.koompi.service" ]] || fail "the migration removed another service file"
grep -q 'removed' <<< "$out" || fail "the migration did not say what it removed: $out"

out="$(run "$home")"
[[ -z "$out" ]] || fail "a second run did something: $out"

# An override the user changed is theirs.
mine="$tmp/mine"
mkdir -p "$mine/.local/share/dbus-1/services"
{ shipped; echo '# mine'; } > "$mine/.local/share/dbus-1/services/org.kde.kdeconnect.service"
out="$(run "$mine")"
[[ -f "$mine/.local/share/dbus-1/services/org.kde.kdeconnect.service" ]] || fail "removed an override the user had edited"

printf 'kdeconnect override migration test passed\n'
