#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 KOOMPI
# SPDX-License-Identifier: GPL-3.0-only
#
# Chrome's and Electron's menus from a compositor that offers KDE's appmenu protocol by itself, with no plugin: the cases of
# test_appmenu_plugin.sh less those of a plugin that comes and goes. Nested, with a stand-in registrar on the private bus
# and a client that speaks the protocol as Chrome does:
#   the global is offered                     -> a client sees org_kde_kwin_appmenu_manager, and no plugin is loaded
#   a menu set before any registrar is up     -> told to the registrar when it takes the name
#   set_address                               -> RegisterSurfaceMenu(pid, service, path)
#   a second window of the process            -> its menu is the one told
#   a window of the process takes focus       -> that window's menu again
#   a window in the background changes its    -> the focused window's menu stays the one told
#   hyprctl reload                            -> still answering
#   the registrar goes and another one comes  -> every menu again, the focused window's last
#   the told window goes, another remains     -> the other window's menu
#   the process's last menu goes              -> UnregisterWindow(pid)
#   a client dies with its menus              -> UnregisterWindow(pid)
#   exit with a client still holding a menu   -> a clean exit
# A compositor without the protocol is skipped; KOOMPI_TEST_NATIVE=1 makes that a failure.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cases=(late-registrar set-address newest-wins focus background reload-answers next-registrar handoff last-menu-gone client-dies clean-exit)

if [[ -n ${INNER:-} ]]; then
    source "$REPO_ROOT/tests/nested-hyprland.sh"
    REG="$WORK/registrar.log"
    SVC=org.koompi.AppmenuTest
    declare -A pid_of
    note() { printf '%s\t%s\n' "$1" "$2" >> "$WORK/readings"; }
    await() { local _; for _ in $(seq 1 100); do grep -qE -- "$2" "$1" 2> /dev/null && return 0; sleep 0.1; done; return 1; }
    expect() { if await "$REG" "$2"; then note "$1" pass; else note "$1" "the registrar never heard $2"; fi; }
    told() { grep "^RegisterSurfaceMenu $1 " "$REG" 2> /dev/null | tail -n 1 | cut -d' ' -f4; }
    expect_told() { # case, client, path
        local _
        for _ in $(seq 1 100); do [[ $(told "${pid_of[$2]}") == "$3" ]] && { note "$1" pass; return; }; sleep 0.1; done
        note "$1" "last told: $(told "${pid_of[$2]}"), not $3"
    }
    registrar() {
        : > "$REG"
        python3 "$REPO_ROOT/tests/appmenu_registrar_mock.py" >> "$REG" 2>> "$WORK/registrar.err" &
        registrar_pid=$!
        await "$REG" '^owned'
    }
    client() {
        mkfifo "$WORK/$1.in"
        python3 "$REPO_ROOT/tests/appmenu_client.py" < "$WORK/$1.in" > "$WORK/$1.out" 2> "$WORK/$1.err" &
        eval "exec {fd_$1}> \"\$WORK/$1.in\""
        await "$WORK/$1.out" '^global ' || return 1
        pid_of[$1]=$(sed -n 's/^pid //p' "$WORK/$1.out")
        grep -q '^global yes' "$WORK/$1.out"
    }
    say() { local name=$1 fd; shift; fd="fd_$name"; printf '%s\n' "$*" >&"${!fd}"; }

    nested_hyprland_start "$HOME/.config/hypr/hyprland.lua" "$WORK/hyprland.log" || exit 0
    note monitor ready
    if client a; then note global yes; else note global no; hyprctl dispatch 'hl.dsp.exit()' > /dev/null 2>&1; exit 0; fi
    note plugins "$(hyprctl plugin list | paste -sd" ")"
    say a window appmenu-a $SVC /menu/a
    await "$WORK/a.out" '^mapped appmenu-a'
    registrar
    expect_told late-registrar a /menu/a

    client b
    say b window appmenu-b1 $SVC /menu/b1
    expect_told set-address b /menu/b1
    say b window appmenu-b2 $SVC /menu/b2
    expect_told newest-wins b /menu/b2
    hyprctl dispatch 'hl.dsp.focus({ window = "class:appmenu-b1" })' > /dev/null 2>&1
    expect_told focus b /menu/b1

    # by the time that the registrar hears of the second, it would have heard of the first
    say b address appmenu-b2 $SVC /menu/b2_behind
    say b address appmenu-b1 $SVC /menu/b1_ahead
    expect_told background b /menu/b1_ahead
    grep -q '/menu/b2_behind$' "$REG" && note background "told: /menu/b2_behind, over the focused window"

    hyprctl reload > /dev/null 2>&1
    sleep 1
    say b address appmenu-b1 $SVC /menu/b1_reloaded
    expect_told reload-answers b /menu/b1_reloaded

    kill "$registrar_pid"
    wait "$registrar_pid" 2> /dev/null
    registrar
    await "$REG" "/menu/b1_reloaded$"
    sleep 0.5
    all=$(sed -n 's/^RegisterSurfaceMenu [0-9]* [^ ]* //p' "$REG" | paste -sd' ')
    if [[ $all == "/menu/a /menu/b1_reloaded /menu/b2_behind /menu/b1_reloaded" ]]; then note next-registrar pass; else note next-registrar "told: $all"; fi

    say b address appmenu-b1 $SVC /menu/b1
    expect_told next-registrar b /menu/b1
    say b close appmenu-b1
    expect_told handoff b /menu/b2_behind
    say b release appmenu-b2
    expect last-menu-gone "^UnregisterWindow ${pid_of[b]}\$"

    client c
    say c window appmenu-c $SVC /menu/c
    await "$REG" /menu/c
    kill -KILL "${pid_of[c]}"
    expect client-dies "^UnregisterWindow ${pid_of[c]}\$"

    hyprctl dispatch 'hl.dsp.exit()' > /dev/null 2>&1
    for _ in $(seq 1 100); do kill -0 "$hypr_pid" 2> /dev/null || break; sleep 0.1; done
    if kill "$hypr_pid" 2> /dev/null; then
        note clean-exit "still running"
    else
        wait "$hypr_pid"
        status=$?
        if [[ $status == 0 ]]; then note clean-exit pass; else note clean-exit "exit status $status"; fi
    fi
    for child in $(jobs -p); do kill "$child" 2> /dev/null; done
    exit 0
fi

for tool in Hyprland hyprctl kwin_wayland dbus-run-session jq pgrep python3; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, nested compositor not run"; exit 0; }
done
python3 -c 'from gi.repository import Gio' 2> /dev/null || { echo "skip: python gi not installed, no stand-in registrar"; exit 0; }

WORK="$(mktemp -d)"
RUN="$(mktemp -d /tmp/hr.XXXXXX)"
trap 'rm -rf "$WORK" "$RUN"' EXIT
chmod 700 "$RUN"
home="$WORK/home"
mkdir -p "$home/.config/hypr" "$home/.local/state" "$home/.local/share" "$home/.cache"
cat > "$home/.config/hypr/hyprland.lua" << 'LUA'
hl.monitor({ output = "", mode = "1280x800", position = "auto", scale = 1 })
hl.config({ misc = { disable_watchdog_warning = true }, ecosystem = { no_update_news = true, no_donation_nag = true } })
LUA

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY -u QT_QPA_PLATFORM INNER=1 WORK="$WORK" REPO_ROOT="$REPO_ROOT" \
    HOME="$home" XDG_RUNTIME_DIR="$RUN" XDG_CONFIG_HOME="$home/.config" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$RUN/no-system-bus" \
    XDG_STATE_HOME="$home/.local/state" XDG_CACHE_HOME="$home/.cache" XDG_DATA_HOME="$home/.local/share" \
    timeout 240 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1480 --height 1000 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$REPO_ROOT/tests/test_appmenu_native.sh" > "$WORK/kwin.log" 2>&1

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }
reading() { awk -F'\t' -v k="$1" '$1 == k { print $2 }' "$WORK/readings" 2> /dev/null; }
grep '^nested Hyprland:' "$WORK/kwin.log" | sed 's/^/note: /'
[[ "$(reading monitor)" == ready ]] || { tail -20 "$WORK/kwin.log" "$WORK/hyprland.log" >&2; fail "setup: the nested compositor never got an output from KWin"; exit 1; }
if [[ "$(reading global)" != yes ]]; then
    [[ -n ${KOOMPI_TEST_NATIVE:-} ]] && { fail "the compositor offers no org_kde_kwin_appmenu_manager, so Chrome and Electron export no menu"; exit 1; }
    echo "skip: this compositor has no app menus of its own; test_appmenu_plugin.sh has the plugin's"
    exit 0
fi
[[ "$(reading plugins)" == "no plugins loaded" ]] || fail "a plugin is loaded: $(reading plugins)"
for name in "${cases[@]}"; do
    results=$(reading "$name")
    [[ -n $results ]] || results="never reached"
    if [[ $(sort -u <<< "$results") == pass ]]; then echo "ok   $name"; else fail "$name: $(grep -vx pass <<< "$results")"; fi
done

if ((failed)); then
    echo "--- registrar ---" >&2; cat "$WORK/registrar.log" "$WORK/registrar.err" >&2 2> /dev/null
    echo "--- clients ---" >&2; tail -n 5 "$WORK"/*.err >&2 2> /dev/null
    echo "--- compositor ---" >&2; grep -iE 'appmenu|error|crash|rust' "$WORK/hyprland.log" 2> /dev/null | tail -n 20 >&2
    exit 1
fi
echo "ok   native app menus: they reach the registrar, follow focus, survive a reload and a new registrar"
