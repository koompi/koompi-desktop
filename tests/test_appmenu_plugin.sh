#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 KOOMPI
# SPDX-License-Identifier: GPL-3.0-only
#
# The appmenu plugin in a nested Hyprland, loaded by the shipped execs.lua from a build in the
# user's lib dir, with a stand-in registrar on the private bus and a client that speaks the
# protocol as Chrome does:
#   the global is offered                     -> a client sees org_kde_kwin_appmenu_manager
#   a menu set before any registrar is up     -> told to the registrar when it takes the name
#   set_address                               -> RegisterSurfaceMenu(pid, service, path)
#   a window of the process takes focus       -> that window's menu again
#   hyprctl reload                            -> still loaded, still answering
#   the told window goes, another remains     -> the other window's menu
#   the process's last menu goes              -> UnregisterWindow(pid)
#   unload, then requests on old objects      -> nothing sent, the compositor lives
#   load again                                -> a new client is served
#   exit with a client still holding a menu   -> a clean exit
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

for tool in Hyprland hyprctl kwin_wayland dbus-run-session jq pgrep python3 make g++ pkg-config; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, nested Hyprland not run"; exit 0; }
done
pkg-config --exists hyprland libsystemd wayland-scanner || { echo "skip: no Hyprland, libsystemd or wayland-scanner development files"; exit 0; }
python3 -c 'from gi.repository import Gio' 2> /dev/null || { echo "skip: python gi not installed, no stand-in registrar"; exit 0; }

WORK="$(mktemp -d)"
RUN=""
trap 'rm -rf "$WORK" ${RUN:+"$RUN"}' EXIT
HOME_DIR="$WORK/home"
LIB="$HOME_DIR/.local/lib/koompi/hyprland"
mkdir -p "$HOME_DIR/.config/hypr" "$HOME_DIR/.local/state" "$HOME_DIR/.local/share" "$HOME_DIR/.cache"
ln -s "$REPO_ROOT/dots/.config/hypr/hyprland" "$HOME_DIR/.config/hypr/hyprland"

KOOMPI_APPMENU_SRC="$REPO_ROOT/plugins/koompi-appmenu" KOOMPI_APPMENU_DIR="$LIB" \
    "$REPO_ROOT/plugins/koompi-appmenu/rebuild" > "$WORK/build.log" 2>&1
[[ -f $LIB/koompi-appmenu.so ]] || { cat "$WORK/build.log" >&2; fail "the plugin did not build into the user's lib dir"; exit 1; }
[[ "$(cat "$LIB/koompi-appmenu.hyprland")" == "$(pkg-config --modversion hyprland)" ]] \
    || fail "the build did not note the Hyprland it was made for"

# the shipped execs.lua decides what loads; its hyprland.start handler would start the real session, so it is left out
cat > "$HOME_DIR/.config/hypr/hyprland.lua" <<'LUA'
require("hyprland.lib")
local on = hl.on
hl.on = function() end
require("hyprland.execs")
hl.on = on
hl.monitor({ output = "", mode = "1280x800", position = "auto", scale = 1 })
hl.config({ misc = { disable_watchdog_warning = true }, ecosystem = { no_update_news = true, no_donation_nag = true } })
LUA

cat > "$WORK/inner.sh" <<'SH'
#!/usr/bin/env bash
set -uo pipefail
source "$REPO_ROOT/tests/nested-hyprland.sh"
SO="$HOME/.local/lib/koompi/hyprland/koompi-appmenu.so"
REG="$WORK/registrar.log"
SVC=org.koompi.AppmenuTest
note() { printf '%s\t%s\n' "$1" "$2" >> "$WORK/readings"; }
await() { local _; for _ in $(seq 1 "${3:-100}"); do grep -qE -- "$2" "$1" 2> /dev/null && return 0; sleep 0.1; done; return 1; }
expect() { if await "$2" "$3" "${4:-100}"; then note "$1" pass; else note "$1" fail; fi; }
told() { grep "^RegisterSurfaceMenu $1 " "$REG" 2> /dev/null | tail -n 1 | cut -d' ' -f4; }
expect_told() { local _; for _ in $(seq 1 100); do [[ $(told "$2") == "$3" ]] && { note "$1" pass; return; }; sleep 0.1; done; note "$1" "fail (last told: $(told "$2"))"; }
listed() { hyprctl plugin list 2> /dev/null | grep -q koompi-appmenu; }
client() {
    mkfifo "$WORK/$1.in"
    python3 "$REPO_ROOT/tests/appmenu_client.py" < "$WORK/$1.in" > "$WORK/$1.out" 2> "$WORK/$1.err" &
    eval "exec {fd_$1}> \"\$WORK/$1.in\""
    await "$WORK/$1.out" '^global ' || return 1
    grep -q '^global yes' "$WORK/$1.out" || return 1
    pid_of[$1]=$(sed -n 's/^pid //p' "$WORK/$1.out")
}
say() { local name=$1 fd; shift; fd="fd_$name"; printf '%s\n' "$*" >&"${!fd}"; }
declare -A pid_of

if ! nested_hyprland_start "$HOME/.config/hypr/hyprland.lua" "$WORK/hyprland.log"; then note monitor missing; exit 0; fi
note monitor ready
if listed; then note loaded pass; else note loaded fail; fi

client a || { note global fail; hyprctl dispatch 'hl.dsp.exit()' > /dev/null 2>&1; exit 0; }
note global pass
say a window appmenu-a $SVC /menu/a
await "$WORK/a.out" '^mapped appmenu-a'

python3 "$REPO_ROOT/tests/appmenu_registrar_mock.py" > "$REG" 2> "$WORK/registrar.err" &
await "$REG" '^owned'
expect_told late-registrar "${pid_of[a]}" /menu/a

client b
say b window appmenu-b1 $SVC /menu/b1
expect_told set-address "${pid_of[b]}" /menu/b1
say b window appmenu-b2 $SVC /menu/b2
expect_told newest-wins "${pid_of[b]}" /menu/b2
hyprctl dispatch 'hl.dsp.focus({ window = "class:appmenu-b1" })' > /dev/null 2>&1
expect_told focus "${pid_of[b]}" /menu/b1

hyprctl reload > /dev/null 2>&1
sleep 2
if listed; then note reload-loaded pass; else note reload-loaded fail; fi
say b address appmenu-b2 $SVC /menu/b2-reloaded
expect_told reload-answers "${pid_of[b]}" /menu/b2-reloaded

say b close appmenu-b2
expect_told handoff "${pid_of[b]}" /menu/b1
say b release appmenu-b1
expect last-menu-gone "$REG" "^UnregisterWindow ${pid_of[b]}\$"

hyprctl plugin unload "$SO" > "$WORK/unload.out" 2>&1
sleep 1
if listed; then note unloaded "fail ($(cat "$WORK/unload.out"))"; else note unloaded pass; fi
say a address appmenu-a $SVC /menu/a-after-unload
say a release appmenu-a
say a close appmenu-a
for _ in $(seq 1 50); do (( $(grep -c '^done' "$WORK/a.out") >= 3 )) && break; sleep 0.1; done
if kill -0 "$hypr_pid" 2> /dev/null && hyprctl monitors -j > /dev/null 2>&1; then note survives-unload pass; else note survives-unload fail; fi
if grep -q 'a-after-unload' "$REG"; then note inert-after-unload fail; else note inert-after-unload pass; fi

hyprctl plugin load "$SO" > "$WORK/load.out" 2>&1
sleep 1
if listed; then note reloaded pass; else note reloaded "fail ($(cat "$WORK/load.out"))"; fi
if client c; then
    say c window appmenu-c $SVC /menu/c
    expect_told load-again "${pid_of[c]}" /menu/c
else
    note load-again "fail (no global after loading again)"
fi

hyprctl dispatch 'hl.dsp.exit()' > /dev/null 2>&1
for _ in $(seq 1 100); do kill -0 "$hypr_pid" 2> /dev/null || break; sleep 0.1; done
if kill -0 "$hypr_pid" 2> /dev/null; then
    kill "$hypr_pid" 2> /dev/null
    note clean-exit "fail (still running)"
else
    wait "$hypr_pid"
    status=$?
    if [[ $status == 0 ]]; then note clean-exit pass; else note clean-exit "fail (exit status $status)"; fi
fi
for child in $(jobs -p); do kill "$child" 2> /dev/null; done
SH
chmod +x "$WORK/inner.sh"

RUN="$(mktemp -d /tmp/hr.XXXXXX)"
chmod 700 "$RUN"
env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY -u QT_QPA_PLATFORM WORK="$WORK" REPO_ROOT="$REPO_ROOT" \
    HOME="$HOME_DIR" XDG_RUNTIME_DIR="$RUN" XDG_CONFIG_HOME="$HOME_DIR/.config" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$RUN/no-system-bus" \
    XDG_STATE_HOME="$HOME_DIR/.local/state" XDG_CACHE_HOME="$HOME_DIR/.cache" XDG_DATA_HOME="$HOME_DIR/.local/share" \
    timeout 240 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1480 --height 1000 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1

reading() { awk -F'\t' -v k="$1" '$1 == k { print $2 }' "$WORK/readings" 2> /dev/null; }
dump() {
    echo "--- readings ---" >&2; cat "$WORK/readings" >&2 2> /dev/null
    echo "--- registrar ---" >&2; cat "$WORK/registrar.log" "$WORK/registrar.err" >&2 2> /dev/null
    echo "--- clients ---" >&2; tail -n 5 "$WORK"/*.err >&2 2> /dev/null
    echo "--- hyprland.log ---" >&2; grep -iE 'plugin|appmenu|error|crash' "$WORK/hyprland.log" 2> /dev/null | tail -n 20 >&2
}

grep '^nested Hyprland:' "$WORK/kwin.log" | sed 's/^/note: /'
[[ "$(reading monitor)" == ready ]] || { dump; fail "setup: the nested Hyprland never got an output from KWin"; exit 1; }
[[ "$(reading loaded)" == pass ]] || fail "execs.lua did not load the plugin built for this Hyprland"
[[ "$(reading global)" == pass ]] || { dump; fail "the compositor offers no org_kde_kwin_appmenu_manager, so Chrome and Electron export no menu"; exit 1; }

while IFS=$'\t' read -r name result; do
    case $name in monitor | loaded | global) continue ;; esac
    if [[ $result == pass ]]; then echo "ok   $name"; else fail "$name: $result"; fi
done < "$WORK/readings"
for name in late-registrar set-address newest-wins focus reload-loaded reload-answers handoff last-menu-gone \
    unloaded survives-unload inert-after-unload reloaded load-again clean-exit; do
    [[ -n "$(reading "$name")" ]] || fail "$name: never reached"
done

(( failed )) && { dump; exit 1; }
echo "ok   appmenu plugin: menus reach the registrar, follow focus, survive reload and unload"
