#!/usr/bin/env bash
# One way to do each thing (the cut list, cuts 5 to 7): the desktop clock and weather widgets, the widget
# overlay (Super+G) and the dock are gone, with their options, their config keys and their key; the lock screen
# keeps one clock, the time with the date under it, and no option picks another face.
# Static checks first; then the lock's clock in a probe; then the real shell in a nested Hyprland, asked by its
# config for a dock, a desktop clock and desktop weather, and sent the overlay's shortcut: no dock or overlay layer
# comes up, and nothing is drawn on a flat wallpaper below the bar.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
HYPR="$REPO_ROOT/dots/.config/hypr/hyprland"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

for gone in modules/koompi/dock modules/koompi/overlay modules/koompi/background/widgets modules/common/widgets/widgetCanvas \
    modules/settings/interface/DockSection.qml modules/settings/interface/OverlaySection.qml scripts/ai/gemini-categorize-wallpaper.sh; do
    [[ -e "$SHELL_ROOT/$gone" ]] && fail "$gone still exists"
done
hits="$(grep -rnE 'qs\.modules\.koompi\.(dock|overlay|background\.widgets)|widgets\.widgetCanvas|options\??\.dock\??\.enable|background\??\.widgets|options\??\.overlay|options\??\.crosshair|overlayToggle|DockSection|OverlaySection|notesPath' \
    "$SHELL_ROOT" --include='*.qml' --include='*.js' --include='*.sh' --include='qmldir')"
[[ -z "$hits" ]] || fail "something still names the dock, the overlay or the desktop widgets:
$hits"
grep -nE 'overlayToggle|"SUPER \+ G"' "$HYPR"/*.lua && fail "a key is still bound to the widget overlay"
config="$SHELL_ROOT/modules/common/Config.qml"
for key in 'property JsonObject overlay' 'property JsonObject crosshair' 'property JsonObject widgets' 'property bool hoverToReveal' 'widgetsFactor'; do
    grep -q "$key" "$config" && fail "Config.qml still declares $key"
done
grep -q 'property list<string> pinnedApps' "$config" || fail "Config.qml lost dock.pinnedApps, the app pins Search and waffle's taskbar read"
grep -nE 'Loader|clockStyle|Config\.options\.background' "$SHELL_ROOT/modules/koompi/lock/LockClock.qml" \
    && fail "the lock's clock still chooses a face or reads a desktop clock option"
(( failed )) || echo "ok   static: no dock, overlay or desktop widget, no option or key for them, and one lock clock"

for tool in qs kwin_wayland dbus-run-session; do command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed"; exit "$failed"; }; done

WORK="$(mktemp -d)"
RUN=""
trap 'rm -rf "$WORK" ${RUN:+"$RUN"}' EXIT
mkdir -p "$WORK/shell" "$WORK/bin" "$WORK/home" "$WORK/xdg/config/koompi" "$WORK/xdg/state/quickshell/user" "$WORK/xdg/cache" "$WORK/xdg/data" "$WORK/rt"
chmod 700 "$WORK/rt"
for entry in "$SHELL_ROOT"/*; do ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"; done
echo greeted > "$WORK/xdg/state/quickshell/user/first_run.txt"
# what an old config.json still says: the lock face it chose and the widgets it turned on
cat > "$WORK/xdg/config/koompi/config.json" << 'JSON'
{"windows": {"workspaceHelp": false}, "light": {"darkMode": {"automatic": false}, "night": {"automatic": false}},
 "dock": {"enable": true}, "lock": {"showLockedText": true},
 "background": {"widgets": {"clock": {"enable": true, "style": "cookie", "styleLocked": "cookie", "quote": {"enable": true, "text": "a quote"}},
                            "weather": {"enable": true}}}}
JSON
printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/koompi-shelld"
printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/easyeffects"
chmod +x "$WORK/bin/"*

cat > "$WORK/shell/lock_clock_probe.qml" << 'QML'
import Quickshell
import QtQuick
import qs
import qs.services
import qs.modules.common
import qs.modules.koompi.lock

ShellRoot {
    id: probe
    property int ticks: 0

    FloatingWindow {
        visible: true
        implicitWidth: 900
        implicitHeight: 500
        color: "black"
        LockClock { id: clock; colText: "white"; anchors.centerIn: parent }
    }

    function walk(item, out) {
        for (const child of item.children) {
            out.push(child);
            probe.walk(child, out);
        }
        return out;
    }
    function check(label, ok) { console.log((ok ? "PASS " : "FAIL ") + label); }

    Timer {
        interval: 500; running: true; repeat: true
        onTriggered: {
            probe.ticks++;
            if (probe.ticks < 4) return;
            const all = probe.walk(clock, []);
            const shown = all.filter(i => i.visible && typeof i.text === "string");
            const texts = shown.map(i => i.text);
            probe.check(`the time is drawn as one line (${JSON.stringify(texts)})`, texts.includes(DateTime.time));
            probe.check("the date is drawn under it", texts.includes(DateTime.longDate));
            probe.check("nothing picks a face", all.every(i => !String(i).startsWith("QQuickLoader")));
            probe.check("no quote, though the old config asks for one", !texts.includes("a quote"));
            probe.check("it has a size", clock.implicitWidth > 0 && clock.implicitHeight > 0);
            console.log("PROBE DONE");
            Qt.quit();
        }
    }
}
QML
cat > "$WORK/inner.sh" << SH
#!/usr/bin/env bash
cd "$WORK/shell"
unset HYPRLAND_INSTANCE_SIGNATURE
timeout 40 qs -p "$WORK/shell/lock_clock_probe.qml" > "$WORK/qs.log" 2>&1
SH
chmod +x "$WORK/inner.sh"
env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY \
    KOOMPI_SHELLD="$WORK/bin/koompi-shelld" PATH="$WORK/bin:$PATH" QT_QPA_PLATFORM=wayland HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/rt" \
    XDG_DATA_HOME="$WORK/xdg/data" XDG_CONFIG_HOME="$WORK/xdg/config" XDG_STATE_HOME="$WORK/xdg/state" XDG_CACHE_HOME="$WORK/xdg/cache" \
    timeout 90 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1000 --height 600 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1
out="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log")"
grep -E '^ DEBUG qml: (PASS|FAIL)' <<< "$out" | sed 's/^ DEBUG qml: //'
if ! grep -q "PROBE DONE" <<< "$out" || grep -q '^ DEBUG qml: FAIL' <<< "$out"; then
    grep -E "ERROR|TypeError|ReferenceError|is not a type" <<< "$out" | head -20 >&2
    fail "the lock's clock is not one face of time and date, or the probe did not finish"
fi
(( failed )) || echo "ok   the lock's clock: the time, the date under it, one face whatever the old config says"

# the real shell, its whole koompi family, in Hyprland, on a flat wallpaper
for tool in Hyprland hyprctl jq grim magick; do command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, no layer check"; exit "$failed"; }; done
RUN="$(mktemp -d /tmp/hr.XXXXXX)" && chmod 700 "$RUN"
H="$WORK/h"
mkdir -p "$H/home/.config/hypr" "$H/home/.config/koompi" "$H/home/.local/state/quickshell/user" "$H/home/.cache" "$H/bin"
echo greeted > "$H/home/.local/state/quickshell/user/first_run.txt"
magick -size 1280x800 xc:'#4a6070' "$H/wall.png"
jq --arg wall "$H/wall.png" '.background.wallpaperPath = $wall | .island.tab = false' "$WORK/xdg/config/koompi/config.json" > "$H/home/.config/koompi/config.json"
cat > "$H/home/.config/hypr/hyprland.lua" << 'LUA'
hl.monitor({ output = "", mode = "1280x800", position = "auto", scale = 1 })
hl.config({ misc = { disable_watchdog_warning = true }, ecosystem = { no_update_news = true, no_donation_nag = true } })
LUA
cp "$WORK/bin/koompi-shelld" "$WORK/bin/easyeffects" "$H/bin/"
REAL_PIDOF="$(command -v pidof)"
printf '#!/usr/bin/env bash\nfor name in "$@"; do case $name in kded6|mako|dunst|swaync) exit 1 ;; esac; done\nexec %q "$@"\n' "$REAL_PIDOF" > "$H/bin/pidof"
chmod +x "$H/bin/pidof"
cat > "$H/inner.sh" << 'SH'
#!/usr/bin/env bash
set -uo pipefail
source "$REPO_ROOT/tests/nested-hyprland.sh"
nested_hyprland_start "$HOME/.config/hypr/hyprland.lua" "$H/hyprland.log" || exit 1
qs -p "$SHELL_ROOT" > "$H/qs.log" 2>&1 & qs_pid=$!
for _ in $(seq 1 100); do qs -p "$SHELL_ROOT" ipc show > /dev/null 2>&1 && break; sleep 0.5; done
sleep 6
for _ in $(seq 1 10); do hyprctl -j layers | jq -r '[.. | .namespace? // empty] | join(" ")'; sleep 0.1; done > "$H/layers"
grim "$H/desktop.png"
hyprctl dispatch 'hl.dsp.global("quickshell:overlayToggle")' > /dev/null 2>&1
sleep 1
for _ in $(seq 1 10); do hyprctl -j layers | jq -r '[.. | .namespace? // empty] | join(" ")'; sleep 0.1; done >> "$H/layers"
kill "$qs_pid"; wait "$qs_pid" 2> /dev/null
nested_hyprland_stop "$hypr_pid" "$HYPRLAND_INSTANCE_SIGNATURE"
echo DONE >> "$H/out"
SH
chmod +x "$H/inner.sh"
env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY H="$H" REPO_ROOT="$REPO_ROOT" SHELL_ROOT="$SHELL_ROOT" \
    HOME="$H/home" XDG_RUNTIME_DIR="$RUN" XDG_CONFIG_HOME="$H/home/.config" XDG_STATE_HOME="$H/home/.local/state" XDG_CACHE_HOME="$H/home/.cache" \
    XDG_DATA_HOME="$H/home/.local/share" PATH="$H/bin:$PATH" KOOMPI_SHELLD="$H/bin/koompi-shelld" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$RUN/no-system-bus" \
    QT_QPA_PLATFORM=wayland KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    timeout 240 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1480 --height 1000 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$H/inner.sh" > "$H/kwin.log" 2>&1
grep -qx DONE "$H/out" 2> /dev/null || { tail -20 "$H/kwin.log" >&2; tail -20 "$H/qs.log" >&2; fail "the real shell's run did not finish"; exit 1; }
samples="$(grep -c . "$H/layers")"
grep -q 'quickshell:background' "$H/layers" || fail "the real shell's layers were not read ($samples samples, no background layer)"
dock="$(grep -c 'quickshell:dock' "$H/layers")"
overlay="$(grep -c 'quickshell:overlay' "$H/layers")"
(( dock == 0 )) || fail "a dock layer came up in $dock of $samples samples, though the dock is gone"
(( overlay == 0 )) || fail "the overlay's shortcut put up an overlay layer in $overlay of $samples samples"
# below the bar the screen is the flat wallpaper and nothing else: no clock, no weather
colours="$(magick "$H/desktop.png" -crop 1280x640+0+120 +repage -unique-colors -format '%w' info: 2> /dev/null)"
echo "INFO the real shell: $samples layer samples, dock in $dock, overlay in $overlay; $colours colour(s) on the desktop below the bar"
[[ "$colours" == 1 ]] || fail "something is drawn on the desktop below the bar ($colours colours on a flat wallpaper): a desktop clock or weather widget"
errors="$(sed 's/\x1b\[[0-9;]*m//g' "$H/qs.log" | grep -E 'TypeError|ReferenceError|is not a type|is not installed')"
[[ -z "$errors" ]] || { printf '%s\n' "$errors" | head -20 >&2; fail "the real shell logged errors"; }
(( failed )) || echo "ok   the real shell: no dock or overlay layer, the overlay's shortcut does nothing, and nothing on the desktop but the wallpaper"
exit "$failed"
