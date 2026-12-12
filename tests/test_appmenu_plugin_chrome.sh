#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 KOOMPI
# SPDX-License-Identifier: GPL-3.0-only
#
# End to end with Google Chrome, which exports its menus on Wayland only when the compositor
# offers org_kde_kwin_appmenu_manager. In a nested Hyprland that loads the plugin as execs.lua
# does, with a stand-in registrar on the private bus and Chrome with no network:
#   Chrome starts                          -> RegisterSurfaceMenu(chrome's pid, its name, /com/canonical/menu/N)
#   that object answers GetLayout           -> the registrar's GetMenus lists it, the menu has items
#   hyprctl reload, then a window closes    -> Chrome and Hyprland both still running, the other window told
# Skips when google-chrome-stable is not installed.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

for tool in google-chrome-stable Hyprland hyprctl kwin_wayland dbus-run-session busctl jq python3 make g++ pkg-config unshare; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, Chrome end to end not run"; exit 0; }
done
pkg-config --exists hyprland libsystemd wayland-scanner || { echo "skip: no Hyprland, libsystemd or wayland-scanner development files"; exit 0; }
python3 -c 'from gi.repository import Gio' 2> /dev/null || { echo "skip: python gi not installed, no stand-in registrar"; exit 0; }
unshare --user --map-current-user --net true 2> /dev/null || { echo "skip: no unprivileged user and network namespaces, Chrome would reach the network"; exit 0; }

WORK="$(mktemp -d)"
RUN=""
trap 'rm -rf "$WORK" ${RUN:+"$RUN"}' EXIT
HOME_DIR="$WORK/home"
LIB="$HOME_DIR/.local/lib/koompi/hyprland"
mkdir -p "$HOME_DIR/.config/hypr" "$HOME_DIR/.local/state" "$HOME_DIR/.local/share" "$HOME_DIR/.cache"
ln -s "$REPO_ROOT/dots/.config/hypr/hyprland" "$HOME_DIR/.config/hypr/hyprland"

KOOMPI_APPMENU_SRC="$REPO_ROOT/plugins/koompi-appmenu" KOOMPI_APPMENU_DIR="$LIB" \
    "$REPO_ROOT/plugins/koompi-appmenu/rebuild" > "$WORK/build.log" 2>&1
[[ -f $LIB/koompi-appmenu.so ]] || { cat "$WORK/build.log" >&2; fail "the plugin did not build"; exit 1; }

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
ulimit -c 0
REG="$WORK/registrar.log"
note() { printf '%s\t%s\n' "$1" "$2" >> "$WORK/readings"; }
told() { grep "^RegisterSurfaceMenu $1 " "$REG" 2> /dev/null | tail -n 1 | cut -d' ' -f3-; }
chrome() {
    unshare --user --map-current-user --net google-chrome-stable --ozone-platform=wayland --user-data-dir="$WORK/profile" \
        --no-first-run --no-default-browser-check --password-store=basic --disable-sync --disable-gpu "$@" about:blank \
        >> "$WORK/chrome.log" 2>&1 &
}
windows() { hyprctl clients -j 2> /dev/null | jq -r --argjson p "$1" '[.[] | select(.pid == $p)] | length'; }

if ! nested_hyprland_start "$HOME/.config/hypr/hyprland.lua" "$WORK/hyprland.log"; then note monitor missing; exit 0; fi
note monitor ready

python3 "$REPO_ROOT/tests/appmenu_registrar_mock.py" > "$REG" 2> "$WORK/registrar.err" &
for _ in $(seq 1 50); do grep -q '^owned' "$REG" 2> /dev/null && break; sleep 0.1; done

chrome
pid=$!
for _ in $(seq 1 300); do [[ -n $(told "$pid") ]] && break; sleep 0.1; done
first=$(told "$pid")
note registered "${first:-none}"
if [[ -n $first ]]; then
    read -r service path <<< "$first"
    busctl --user call com.canonical.AppMenu.Registrar /com/canonical/AppMenu/Registrar com.canonical.AppMenu.Registrar GetMenus > "$WORK/getmenus.txt" 2>&1
    busctl --user --json=short call "$service" "$path" com.canonical.dbusmenu GetLayout iias 0 1 0 > "$WORK/layout.json" 2>&1
    note labels "$(jq -r '[.. | objects | select(has("label")) | .label.data] | join(",")' "$WORK/layout.json" 2> /dev/null)"
fi

hyprctl reload > /dev/null 2>&1
sleep 2
hyprctl plugin list 2> /dev/null | grep -q koompi-appmenu && note reload-loaded pass || note reload-loaded fail

chrome --new-window
for _ in $(seq 1 200); do (( $(windows "$pid") >= 2 )) && break; sleep 0.1; done
second=""
for _ in $(seq 1 100); do second=$(told "$pid"); [[ $second != "$first" ]] && break; sleep 0.1; done
note second-window "$(windows "$pid") windows, told ${second:-none}"
newest=$(hyprctl clients -j | jq -r --argjson p "$pid" '[.[] | select(.pid == $p)] | min_by(.focusHistoryID) | .address')
hyprctl dispatch "hl.dsp.window.close({ window = \"address:$newest\" })" > /dev/null 2>&1
sleep 3
kill -0 "$pid" 2> /dev/null && note chrome-alive pass || note chrome-alive fail
kill -0 "$hypr_pid" 2> /dev/null && hyprctl monitors -j > /dev/null 2>&1 && note hyprland-alive pass || note hyprland-alive fail
note after-close "$(windows "$pid") windows, told $(told "$pid")"

kill "$pid" 2> /dev/null
for _ in $(seq 1 50); do kill -0 "$pid" 2> /dev/null || break; sleep 0.1; done
cp "$REG" "$WORK/registrar.final" 2> /dev/null
hyprctl dispatch 'hl.dsp.exit()' > /dev/null 2>&1
for _ in $(seq 1 100); do kill -0 "$hypr_pid" 2> /dev/null || break; sleep 0.1; done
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
evidence="${APPMENU_EVIDENCE:-}"
[[ -n $evidence ]] && mkdir -p "$evidence" && cp "$WORK"/readings "$WORK"/registrar.final "$WORK"/getmenus.txt "$WORK"/layout.json "$evidence"/ 2> /dev/null
dump() {
    echo "--- readings ---" >&2; cat "$WORK/readings" >&2 2> /dev/null
    echo "--- registrar ---" >&2; cat "$WORK/registrar.final" "$WORK/registrar.err" >&2 2> /dev/null
    echo "--- chrome ---" >&2; grep -v '^\s*$' "$WORK/chrome.log" 2> /dev/null | tail -n 15 >&2
}

[[ "$(reading monitor)" == ready ]] || { dump; fail "setup: the nested Hyprland never got an output from KWin"; exit 1; }
registered="$(reading registered)"
[[ $registered == *" /com/canonical/menu/"* ]] || { dump; fail "Chrome's menu never reached the registrar (got: $registered)"; exit 1; }
echo "ok   Chrome registered its menu: $registered"
path="${registered##* }"
grep -q "$path" "$WORK/getmenus.txt" || fail "GetMenus does not list $path: $(cat "$WORK/getmenus.txt")"
labels="$(reading labels)"
[[ -n $labels ]] || fail "Chrome's $path has no menu items: $(head -c 300 "$WORK/layout.json")"
echo "ok   Chrome's menu answers: $labels"
[[ "$(reading reload-loaded)" == pass ]] || fail "the plugin did not survive hyprctl reload"
echo "note: second window: $(reading second-window); after closing it: $(reading after-close)"
[[ "$(reading chrome-alive)" == pass ]] || fail "Chrome died when a window closed after the reload"
[[ "$(reading hyprland-alive)" == pass ]] || fail "Hyprland died when a Chrome window closed after the reload"

(( failed )) && { dump; exit 1; }
echo "ok   appmenu plugin with Chrome: menu registered and served, reload and a window close survived"
