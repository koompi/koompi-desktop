#!/usr/bin/env bash
# Per-app volume in the Sound list: the real CcAppVolumes in a probe shell, a headless KWin on a private bus, and a
# private PipeWire (a null sink, no session manager) whose streams are pw-cat processes linked by hand. It reads back:
#   - nothing plays: no row, and the list takes no room
#   - a stream that is not linked to a device is not listed
#   - a playing stream shows one row, named by its application.name, not its node name
#   - two streams of one app make one row; a second app makes a second row
#   - the slider, and Left and Right, set every stream of its app in PipeWire, and no other app's
#   - the icon mutes every stream of its app
#   - a stopped stream's app leaves, and the list folds to nothing when the last one stops
#   - Settings > Sound and the right panel's Sound list place the same component
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

grep -q 'CcAppVolumes {}' "$SHELL_ROOT/modules/koompi/controlCenter/CcSoundPage.qml" \
    || fail "the right panel's Sound list does not place CcAppVolumes"
grep -q 'CcAppVolumes {}' "$SHELL_ROOT/modules/settings/SoundConfig.qml" \
    || fail "Settings > Sound does not place CcAppVolumes"
grep -rlq 'setAppVolume' "$SHELL_ROOT/modules/settings" "$SHELL_ROOT/modules/koompi/controlCenter/CcSoundPage.qml" \
    && fail "a Sound page sets app volume itself; the one component does"
echo "ok   source: Settings > Sound and the Sound list place the one CcAppVolumes"

for tool in qs kwin_wayland dbus-run-session pipewire pw-cat pw-link pw-dump jq; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, static checks only"; exit 0; }
done

WORK="$(mktemp -d)"
# the PipeWire socket path must stay under 108 bytes
RUN="$(mktemp -d /tmp/av.XXXXXX)"
trap 'rm -rf "$WORK" "$RUN"' EXIT
chmod 700 "$RUN"
mkdir -p "$WORK/shell" "$WORK/home" "$WORK/xdg/config/koompi" "$WORK/xdg/state/quickshell/user" "$WORK/xdg/cache" "$WORK/bin"
echo greeted > "$WORK/xdg/state/quickshell/user/first_run.txt"
printf '{"windows": {"workspaceHelp": false}}\n' > "$WORK/xdg/config/koompi/config.json"
printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/koompi-shelld"
printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/easyeffects"
chmod +x "$WORK/bin"/*
for entry in "$SHELL_ROOT"/*; do
    ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"
done

cat > "$WORK/pipewire.conf" <<'CONF'
context.properties = { core.daemon = true core.name = pipewire-0 support.dbus = false log.level = 2 }
context.spa-libs = { audio.convert.* = audioconvert/libspa-audioconvert support.* = support/libspa-support }
context.modules = [
    { name = libpipewire-module-protocol-native }
    { name = libpipewire-module-metadata }
    { name = libpipewire-module-access }
    { name = libpipewire-module-spa-node-factory }
    { name = libpipewire-module-client-node }
    { name = libpipewire-module-adapter }
    { name = libpipewire-module-link-factory }
]
context.objects = [
    { factory = spa-node-factory args = { factory.name = support.node.driver node.name = probe-driver node.group = pipewire.dummy priority.driver = 20000 } }
    { factory = adapter args = { factory.name = support.null-audio-sink node.name = probe-sink node.description = "Probe speakers"
        media.class = Audio/Sink audio.position = [ FL FR ] object.linger = true
        adapter.auto-port-config = { mode = dsp monitor = false control = false position = preserve } } }
]
CONF

cat > "$WORK/shell/av_probe.qml" <<'QML'
import qs.services
import qs.modules.koompi.controlCenter
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    FloatingWindow {
        implicitWidth: 420
        implicitHeight: 320
        color: "#202020"
        CcAppVolumes {
            id: list
            width: 420
        }
    }

    function appRows() {
        return Array.from(list.children).filter(c => c.objectName === "cc-app-volume");
    }
    function appRow(name) {
        return appRows().find(r => r.name === name && !r.leaving) ?? null;
    }
    function slider(item) {
        if (item.highlightColor !== undefined && typeof item.increase === "function")
            return item;
        for (const child of Array.from(item.children)) {
            const found = slider(child);
            if (found)
                return found;
        }
        return null;
    }

    IpcHandler {
        target: "probe"

        // the rows still on screen, and the room the list takes
        function rows(): string {
            const shown = appRows().filter(r => !r.leaving).map(r => r.name);
            return `${shown.join(",") || "none"} height=${Math.round(list.implicitHeight)} visible=${list.visible}`;
        }
        function streams(name: string): string {
            return `${Audio.appStreams(name).length}`;
        }
        // what a drag does: the slider's value, then its moved() once the value has eased there
        function drag(name: string, level: string): string {
            const bar = slider(appRow(name));
            if (!bar)
                return "no slider";
            bar.value = Number(level);
            return "dragged";
        }
        function release(name: string): string {
            const bar = slider(appRow(name));
            if (!bar)
                return "no slider";
            bar.moved();
            return `moved to ${Math.round(bar.value * 100)}%`;
        }
        // what Left and Right do on the focused row
        function step(name: string, delta: string): string {
            const r = appRow(name);
            if (!r)
                return "no row";
            r.step(Number(delta));
            return "stepped";
        }
        function mute(name: string): string {
            const r = appRow(name);
            if (!r)
                return "no row";
            r.toggleMute();
            return "toggled";
        }
        function shown(name: string): string {
            const r = appRow(name);
            return r ? `${Math.round(r.volume * 100)}% muted=${r.muted}` : "no row";
        }
    }
}
QML

cat > "$WORK/inner.sh" <<'SH'
#!/usr/bin/env bash
set -uo pipefail
pids=()
declare -A player
trap 'kill "${pids[@]}" 2> /dev/null; wait 2> /dev/null' EXIT
pipewire -c "$WORK/pipewire.conf" > "$WORK/pipewire.log" 2>&1 &
pids+=($!)
for _ in $(seq 1 40); do timeout 2 pw-dump > /dev/null 2>&1 && break; sleep 0.25; done

cd "$WORK/shell" || exit 1
qs -p av_probe.qml > "$WORK/qs.log" 2>&1 &
pids+=($!)
for _ in $(seq 1 80); do qs -p av_probe.qml ipc show > /dev/null 2>&1 && break; sleep 0.5; done
sleep 2
call() { qs -p av_probe.qml ipc call probe "$@" 2> /dev/null; }
note() { printf '%s %s\n' "$1" "$2" >> "$WORK/readings"; }
# a stream that plays silence until it is stopped; with no session manager its ports exist only by auto-port-config
play() { # $1 node name, $2 app name
    pw-cat --playback --raw --format s16 --rate 48000 --channels 2 \
        -P "{ node.autoconnect = false node.name = $1 application.name = \"$2\" application.process.binary = probe-player adapter.auto-port-config = { mode = dsp position = preserve } }" \
        - < /dev/zero > "$WORK/$1.log" 2>&1 &
    pids+=($!)
    player[$1]=$!
    for _ in $(seq 1 40); do timeout 2 pw-link -o 2> /dev/null | grep -qx "$1:output_FR" && return 0; sleep 0.25; done
}
link() {
    timeout 2 pw-link "$1:output_FL" probe-sink:playback_FL
    timeout 2 pw-link "$1:output_FR" probe-sink:playback_FR
}
stop() { kill "${player[$1]}" 2> /dev/null; }
# the node's own Props in PipeWire: channel volumes and mute, as PipeWire holds them
props() {
    timeout 2 pw-dump | jq -r --arg n "$1" '.[] | select(.type == "PipeWire:Interface:Node" and .info.props["node.name"] == $n)
        | .info.params.Props[0] | "\([.channelVolumes[] | . * 1000 | round] | map(tostring) | join("/")) mute=\(.mute)"'
}
# up to 4 s for a reading to settle on the one wanted
settle() { local r; for _ in $(seq 1 20); do r="$("$@")"; [[ $r == "$want" ]] && break; sleep 0.2; done; echo "$r"; }

want="none height=0 visible=false"; note empty "$(settle call rows)"
play probe-a1 "Probe Player"
sleep 1.5
note unlinked "$(call rows)"
link probe-a1
want="Probe Player height=54 visible=true"; note one "$(settle call rows)"
play probe-a2 "Probe Player"
link probe-a2
want=2; note two_streams "$(settle call streams "Probe Player")"
note one_app "$(call rows)"
play probe-b "Other App"
link probe-b
want="Probe Player,Other App height=108 visible=true"; note two_apps "$(settle call rows)"

note before_b "$(props probe-b)"
note drag "$(call drag "Probe Player" 0.5)"
sleep 1.5
note slide "$(call release "Probe Player")"
sleep 1
note slid_a1 "$(props probe-a1)"
note slid_a2 "$(props probe-a2)"
note slid_b "$(props probe-b)"
want="50% muted=false"; note slid_row "$(settle call shown "Probe Player")"
note step "$(call step "Probe Player" -0.2)"
want="30% muted=false"; note stepped_row "$(settle call shown "Probe Player")"
note stepped_a1 "$(props probe-a1)"
note stepped_a2 "$(props probe-a2)"
note mute "$(call mute "Probe Player")"
sleep 1
note muted_a1 "$(props probe-a1)"
note muted_a2 "$(props probe-a2)"
note muted_b "$(props probe-b)"
want="30% muted=true"; note muted_row "$(settle call shown "Probe Player")"

stop probe-a1
sleep 1
note one_left "$(call rows) streams=$(call streams "Probe Player")"
stop probe-a2
want="Other App height=54 visible=true"; note app_left "$(settle call rows)"
stop probe-b
want="none height=0 visible=false"; note all_left "$(settle call rows)"
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY -u PIPEWIRE_REMOTE -u PULSE_SERVER \
    WORK="$WORK" QT_QPA_PLATFORM=wayland KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    HOME="$WORK/home" XDG_RUNTIME_DIR="$RUN" PIPEWIRE_RUNTIME_DIR="$RUN" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$WORK/no-system-bus" PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" \
    XDG_CONFIG_HOME="$WORK/xdg/config" XDG_STATE_HOME="$WORK/xdg/state" XDG_CACHE_HOME="$WORK/xdg/cache" \
    timeout 180 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1280 --height 800 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1

reading() { awk -v k="$1" '$1 == k { $1 = ""; sub(/^ /, ""); print }' "$WORK/readings" 2> /dev/null; }
dump() {
    echo "--- readings ---" >&2; cat -- "$WORK/readings" >&2 2> /dev/null
    echo "--- qs.log ---" >&2; grep -vE 'qmlscanner|^\s*$' "$WORK/qs.log" 2> /dev/null | tail -25 >&2
    echo "--- pipewire.log ---" >&2; tail -10 "$WORK/pipewire.log" >&2 2> /dev/null
}
expect() { # $1: reading, $2: wanted, $3: what it proves
    [[ "$(reading "$1")" == "$2" ]] || { dump; fail "$3: got '$(reading "$1")', wanted '$2'"; }
}

[[ -s "$WORK/readings" ]] || { dump; fail "setup: the probe recorded nothing"; }
bad="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log" | grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|is not a type|is not installed|is not defined' | head -5)"
[[ -z "$bad" ]] || { dump; fail "the probe logged errors: $bad"; }

expect empty "none height=0 visible=false" "with nothing playing there is no row and no room"
expect unlinked "none height=0 visible=false" "a stream linked to no device is not listed"
expect one "Probe Player height=54 visible=true" "a playing stream shows one row, named by its application.name"
echo "ok   probe: nothing playing takes no room; an unlinked stream is not listed; a playing one is one row"
expect two_streams "2" "the row holds both streams of its app"
expect one_app "Probe Player height=54 visible=true" "two streams of one app make one row"
expect two_apps "Probe Player,Other App height=108 visible=true" "a second app makes a second row, below the first"
echo "ok   probe: two streams of one app are one row; a second app is a second row"
before_b="$(reading before_b)"
[[ $before_b == */*" mute=false" ]] || { dump; fail "PipeWire has no Props for the other app's stream: '$before_b'"; }
expect drag "dragged" "the slider takes a drag"
expect slide "moved to 50%" "the slider lets go at the dragged value"
slid="$(reading slid_a1)"
[[ $slid != "$before_b" && $slid == */*" mute=false" ]] || { dump; fail "the slider did not reach the first stream in PipeWire: '$slid', before '$before_b'"; }
expect slid_a2 "$slid" "the slider sets the app's second stream to the same volume"
expect slid_b "$before_b" "the slider leaves another app's stream alone"
expect slid_row "50% muted=false" "the row reads back the volume it set"
echo "ok   probe: the slider sets both streams of its app in PipeWire ($slid), and not the other app's ($before_b)"
expect step "stepped" "the row takes a step"
expect stepped_row "30% muted=false" "a step from 50% down by 20 reads 30%"
stepped="$(reading stepped_a1)"
[[ $stepped != "$slid" && $stepped == */*" mute=false" ]] || { dump; fail "a step did not reach the first stream in PipeWire: '$stepped'"; }
expect stepped_a2 "$stepped" "a step sets the app's second stream too"
echo "ok   probe: Left and Right step every stream of the app ($stepped)"
expect mute "toggled" "the icon takes a click"
expect muted_a1 "${stepped% mute=false} mute=true" "the icon mutes the app's first stream"
expect muted_a2 "${stepped% mute=false} mute=true" "the icon mutes the app's second stream"
expect muted_b "$before_b" "the icon leaves another app's stream alone"
expect muted_row "30% muted=true" "the row reads back muted"
echo "ok   probe: the icon mutes every stream of its app and no other"
expect one_left "Probe Player,Other App height=108 visible=true streams=1" "an app with one stream still playing keeps its row"
expect app_left "Other App height=54 visible=true" "an app whose streams stopped leaves"
expect all_left "none height=0 visible=false" "the list folds to nothing when the last app stops"
echo "ok   probe: a stopped app leaves; the list takes no room once nothing plays"
