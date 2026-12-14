#!/usr/bin/env bash
# Kiri's dictation in the island's peek (docs/design/bar-surfaces-2026-12.md 6.1): `kiri voice` says hello on the
# shell's dictation socket and the shell answers whether it draws the session.
# Static: Dictation.qml listens on $XDG_RUNTIME_DIR/koompi-dictation.sock and polls nothing; the bar's Kiri light reads
# it and no longer runs a process or a timer; the row has no plate and no accent.
# Runtime: the real Island as the koompi config in a headless KWin, on a private bus and runtime dir, under a stand-in
# bar registered in BarSurface with the bar's lights in it, and stand-in Kiri sessions (tests/kiri-standin.py):
#   the answer is draws:true; the peek is held from the hello, past the display's clock, says Starting, then Listening
#     with a mic glyph in the bar's recording-light colour and a level fed at 20 Hz, then the words so far on one line,
#     the newest kept in view at the peek's widest, never narrowing; Transcribing; the text typed beside a check, gone
#     after its moment even while Kiri lingers; "Didn't hear anything" held its moment after Kiri hangs up; an error in
#     plain words with its fix, Khmer saying there is no Khmer model; a cancel takes it down at once, and a Kiri killed
#     mid-session within 2 s; the bar's dictation light is out whenever the island shows the session
#   an open island is not covered: the light shows the session until it closes, then the peek takes it; a volume peek
#     has its moment in front and dictation comes back; a notice waits behind dictation and shows after it
#   locked, the answer is draws:false, no peek ever shows that session, and the light does
#   the peek comes out on the island's one shape: part way with motion, tab or face only with Reduce Motion
#   it shows with the bar at the bottom, vertical or absent, as the other peeks do
#   contrast: dark and light, glass and solid, over a calm, a busy and a split wallpaper, attached and on the bar's
#     tint floor: fg and subtext 4.5:1 and the recording-light glyph 3:1 on the wallpaper's worst under the peek
#   after Quickshell.reload the new shell answers on the same socket
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
ISLAND="$SHELL_ROOT/modules/koompi/island"
DICTATION="$SHELL_ROOT/services/Dictation.qml"
ROW="$ISLAND/peek/DictationRow.qml"
MODES="$SHELL_ROOT/modules/koompi/bar/ModeIndicators.qml"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

grep -qF 'koompi-dictation.sock' "$DICTATION" || fail "Dictation.qml does not name koompi-dictation.sock"
grep -q 'SocketServer' "$DICTATION" || fail "Dictation.qml has no SocketServer"
grep -nE '^\s*(Process|Timer)\s*\{' "$DICTATION" && fail "Dictation.qml runs a process or a timer: the session is pushed, never polled"
grep -nE 'Process|kiri-voice\.pid|Timer|Quickshell\.Io' "$MODES" && fail "the bar's lights still look for Kiri themselves"
grep -q 'Dictation\.running' "$MODES" || fail "the bar's Kiri light does not read Dictation"
grep -q '!Dictation.shown' "$MODES" || fail "the bar's Kiri light does not stand down while the island shows the session"
grep -nE 'accent|Rectangle' "$ROW" && fail "the dictation row has an accent or a plate"
(( failed )) || echo "ok   static: the shell listens on koompi-dictation.sock and polls nothing, the bar's light reads it, the row has no plate"

for tool in qs kwin_wayland dbus-run-session magick jq notify-send python3; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, the dictation peek not run"; exit "$failed"; }
done
[[ -f "$SHELL_ROOT/modules/common/widgets/shapes/material-shapes.js" ]] || { echo "skip: the shapes submodule is not checked out, the shell cannot load"; exit "$failed"; }

WORK="$(mktemp -d)"
trap '(( failed )) && echo "kept $WORK" >&2 || rm -rf "$WORK"' EXIT
SHELL_DIR="$WORK/config/quickshell/koompi"
mkdir -p "$SHELL_DIR" "$WORK/bin" "$WORK/home" "$WORK/config/koompi" "$WORK/state/quickshell/user" "$WORK/cache" "$WORK/data" "$WORK/rt" && chmod 700 "$WORK/rt"
# the probe is this config's shell.qml, so `qs -c koompi` reaches it
for entry in "$SHELL_ROOT"/*; do [[ "$(basename -- "$entry")" == shell.qml ]] || ln -s "$entry" "$SHELL_DIR/$(basename -- "$entry")"; done
echo greeted > "$WORK/state/quickshell/user/first_run.txt"
# the tab is off by default; the peek's growth out of it is checked, so it is on
echo '{"windows": {"workspaceHelp": false}, "light": {"night": {"automatic": false}}, "island": {"tab": true}}' > "$WORK/config/koompi/config.json"
printf '#!/usr/bin/env bash\nexec cat > /dev/null\n' > "$WORK/bin/koompi-shelld"
printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/hyprsunset"
printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/easyeffects"
chmod +x "$WORK/bin/"*
magick -size 640x400 xc:'#6a7080' "$WORK/calm.png"
# R1's: busy all over, 15 px squares near black and near white; split, the strip under the bar one tone, the band under
# it the other
magick -size 640x400 tile:pattern:checkerboard +level-colors '#20242c,#d8dce4' "$WORK/busy.png"
magick -size 640x400 xc:'#e8e8e8' -fill '#585858' -draw 'rectangle 0,0 639,59' "$WORK/split.png"

cat > "$SHELL_DIR/shell.qml" << 'QML'
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.koompi.bar
import qs.modules.koompi.island

ShellRoot {
    id: probe
    readonly property string work: Quickshell.env("PROBE_WORK")
    property string wall: probe.work + "/calm.png"
    property bool smart: true
    property var levels: []
    property var samples: []
    property real t0: 0
    property real until: 0

    Island {
        id: island
    }
    BarScheme {
        id: ownTone
    }
    BarScheme {
        id: otherTone
        flipped: true
    }

    // stands in for Bar.qml's window: a strip along the top with its zone, choosing its glass as BarContent does, and
    // the bar's lights in it
    PanelWindow {
        id: host
        WlrLayershell.namespace: "quickshell:bar"
        anchors {
            left: true
            right: true
            top: true
        }
        exclusiveZone: 40
        implicitHeight: 40
        color: "transparent"
        readonly property var barGlass: {
            const columns = BarTone.tones[probe.wall];
            if (!columns || !probe.smart)
                return null;
            const own = ownTone.tintOver(columns, 0.3), other = otherTone.tintOver(columns, 0.3);
            const flip = other + 0.2 <= own;
            const tint = flip ? other : own;
            return tint < Appearance.colors.colBarBackground.a ? { "flipped": flip, "tint": tint } : null;
        }
        readonly property BarScheme barScheme: BarScheme {
            animated: true
            flipped: host.barGlass?.flipped ?? false
            surfaceTarget: host.barSurfaceTarget
        }
        readonly property BarFloor barFloor: BarFloor {
            scheme: host.barScheme
            wallpaper: probe.wall
            screenHeight: host.screen?.height ?? 0
            own: host.barGlass?.tint ?? 0
        }
        readonly property color barSurface: host.barScheme.surface
        readonly property color barSurfaceTarget: host.barGlass ? ColorUtils.applyAlpha(host.barScheme.glass, host.barFloor.tint) : Appearance.colors.colBarBackground
        readonly property string barWallpaper: probe.wall

        ModeIndicators {
            id: modes
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    function walk(item, out) {
        if (!item)
            return out;
        out.push(item);
        for (const child of item.children ?? [])
            probe.walk(child, out);
        return out;
    }
    function named(root, name) {
        return probe.walk(root, []).find(i => i.objectName === name) ?? null;
    }
    function part(name) {
        return probe.named(island.window?.contentItem ?? null, name);
    }
    function shape() {
        return probe.walk(island.window?.contentItem ?? null, []).find(i => String(i).startsWith("BarDropShape_QMLTYPE")) ?? null;
    }
    function same(a, b) {
        return Math.abs(a.r - b.r) < 2e-3 && Math.abs(a.g - b.g) < 2e-3 && Math.abs(a.b - b.b) < 2e-3 && Math.abs(a.a - b.a) < 2e-3;
    }
    // palette.json's set for a mode, onto the theme as MaterialThemeLoader puts colors.json there
    function palette(mode) {
        const set = JSON.parse(Quickshell.env("PROBE_PALETTE"))[mode];
        const m = Appearance.m3colors;
        m.darkmode = mode === "dark";
        for (const key in set) {
            const name = "m3" + key.replace(/_([a-z])/g, (_, ch) => ch.toUpperCase());
            if (m[name] !== undefined)
                m[name] = set[key];
        }
    }

    Connections {
        target: Dictation
        function onLevelChanged() {
            probe.levels.push([Date.now(), Dictation.level]);
        }
    }

    FrameAnimation {
        running: probe.until > 0
        onTriggered: {
            const w = island.window;
            if (w)
                probe.samples.push(w.drawnHeight);
            if (Date.now() > probe.until)
                probe.until = 0;
        }
    }

    IpcHandler {
        target: "probe"

        function ready(): bool {
            return Config.ready && ["calm", "busy", "split"].every(n => BarTone.tones[`${probe.work}/${n}.png`] !== undefined) && host.screen !== null;
        }
        function begin(): void {
            BarSurface.register(host.screen.name, host);
        }
        // island state|peek|session state|live|drawing|shown|the bar's light|glyph|line|detail
        function snap(): string {
            const showing = island.peekSpec?.id === "dictation";
            const g = probe.part("dictationGlyph"), l = probe.part("dictationLine"), d = probe.part("dictationDetail");
            const lit = probe.named(modes, "modeDictation");
            return [island.state, island.peekSpec?.id ?? "-", Dictation.state || "-", Dictation.live, Dictation.drawing, Dictation.shown,
                lit ? lit.reveal : "-", showing ? g?.text : "-", showing ? l?.text : "-", showing && d?.visible ? d.text : "-"].join("|");
        }
        function row(): string {
            const w = island.window, s = w.scheme, g = probe.part("dictationGlyph"), lv = probe.part("dictationLevel"), l = probe.part("dictationLine");
            const d = probe.part("dictationDetail"), row = probe.part("dictationRow");
            const tone = probe.same(g.color, s.fg) ? "fg" : probe.same(g.color, row.live) ? "live" : "other";
            return `glyph=${g.text} tone=${tone} level=${lv.visible} elide=${l.elide === Text.ElideLeft ? "left" : "right"} truncated=${l.truncated}`
                + ` detailCut=${d.visible && d.truncated} width=${Math.round(w.bodyWidth)} max=${IslandMetrics.peekMaxWidth} height=${Math.round(w.bodyHeight)}`;
        }
        function resetLevels(): void {
            probe.levels = [];
        }
        // how many level changes since the reset, at what rate, how many different values, and the drawn level's value
        function levelRate(): string {
            const l = probe.levels, n = l.length;
            const hz = n > 1 ? (n - 1) * 1000 / (l[n - 1][0] - l[0][0]) : 0;
            const bar = probe.part("dictationLevel");
            return `n=${n} hz=${hz.toFixed(1)} distinct=${new Set(l.map(x => x[1])).size} drawn=${bar ? bar.value.toFixed(2) : "-"}`;
        }
        function look(mode: string, glass: bool, wall: string): void {
            probe.palette(mode);
            probe.smart = glass;
            probe.wall = `${probe.work}/${wall}.png`;
        }
        // the peek's text and glyph against its fill over the wallpaper's worst under it (R1's measure)
        function contrast(): string {
            const w = island.window, s = w.scheme, h = w.screen.height, sh = probe.shape(), k = host.barScheme;
            if (!sh)
                return "no shape";
            const c = sh.drawn, g = probe.part("dictationGlyph"), row = probe.part("dictationRow");
            const tiles = BarTone.under(probe.wall, island.edge / h, (island.edge + w.bodyHeight) / h);
            const wall = k.lightText ? Math.max(...tiles.map(t => Math.min(1, t.mean + t.sd))) : Math.min(...tiles.map(t => Math.max(0, t.mean - t.sd)));
            const under = Qt.rgba(c.a * c.r + (1 - c.a) * wall, c.a * c.g + (1 - c.a) * wall, c.a * c.b + (1 - c.a) * wall, 1);
            return `fg=${k.contrast(s.fg, under).toFixed(2)} subtext=${k.contrast(s.subtext, under).toFixed(2)} glyph=${k.contrast(g.color, under).toFixed(2)}`
                + ` alpha=${c.a.toFixed(2)} glass=${host.barGlass !== null} flipped=${k.flipped} wall=${wall.toFixed(2)} attached=${w.attached}`
                + ` own=${(host.barGlass?.tint ?? 0).toFixed(2)} floor=${host.barFloor.floor.toFixed(2)} hangers=${host.barFloor.hangers.length}`
                + ` same=${probe.same(c, host.barSurface)} peek=${island.peekSpec?.id ?? "-"} glyphIsLive=${probe.same(g.color, row.live)}`
                + ` moved=${!probe.same(row.live, s.error)}`;
        }
        function reduce(on: bool): void {
            Config.options.appearance.reduceMotion = on;
        }
        function lock(on: bool): void {
            GlobalStates.screenLocked = on;
        }
        // top, bottom, vertical or none
        function bar(where: string): void {
            Config.options.bar.bottom = where === "bottom";
            Config.options.bar.vertical = where === "vertical";
            if (where === "none")
                BarSurface.unregister(host.screen.name, host);
            else
                BarSurface.register(host.screen.name, host);
        }
        function place(): string {
            const w = island.window;
            return `${island.state} ${island.peekSpec?.id ?? "-"} bottomBar=${w?.bottomBar} attached=${w?.attached} visible=${w?.visible}`;
        }
        function clearNotices(): void {
            Notifications.discardAllNotifications();
        }
        function record(ms: int): void {
            probe.samples = [];
            probe.t0 = Date.now();
            probe.until = probe.t0 + ms;
        }
        // the shape's height on every frame: its ends and how many frames were part way between them
        function frames(): string {
            const hs = probe.samples;
            if (hs.length === 0)
                return "none";
            const lo = Math.min(...hs), hi = Math.max(...hs);
            return `n=${hs.length} from=${Math.round(lo)} to=${Math.round(hi)} between=${hs.filter(x => x > lo + 0.5 && x < hi - 0.5).length}`;
        }
        function reload(): void {
            Quickshell.reload(false);
        }
    }

    Timer {
        interval: 500
        running: true
        onTriggered: ["calm", "busy", "split"].forEach(n => BarTone.measure(`${probe.work}/${n}.png`))
    }
}
QML

cat > "$WORK/inner.sh" << 'SH'
#!/usr/bin/env bash
unset HYPRLAND_INSTANCE_SIGNATURE
cd "$WORK/config/quickshell/koompi" || exit 1
qs -c koompi >> "$WORK/qs.log" 2>&1 & QS=$!
declare -A FD PID
cleanup() {
    for name in "${!PID[@]}"; do kill "${PID[$name]}" 2> /dev/null; done
    kill $QS 2> /dev/null
    wait $QS 2> /dev/null
}
trap cleanup EXIT
# -- before the target: after it qs takes the function name show for its own `ipc show`
call() { qs -c koompi ipc call -- "$@" 2> /dev/null < /dev/null; }
prop() { qs -c koompi ipc prop get island "$1" 2> /dev/null < /dev/null; }
check() { if [[ "$2" == "$3" ]]; then echo "PASS $1"; else echo "FAIL $1: got '$2', wanted '$3'"; fi; }
like() { if [[ "$2" =~ $3 ]]; then echo "PASS $1 ($2)"; else echo "FAIL $1: got '$2', wanted /$3/"; fi; }
field() { sed -n "s/.*\b$2=\([^ ]*\).*/\1/p" <<< "$1"; }
snap() { call probe snap | cut -d'|' -f"$1"; }
now() { date +%s%3N; }
# session NAME ARGS...: a stand-in Kiri saying hello, its answer in $WORK/NAME.out; say NAME LINE... sends lines;
# hangup NAME closes its input, and it hangs up as a Kiri that quits
session() {
    local name=$1 fd
    shift
    mkfifo "$WORK/$name.in"
    python3 -I "$REPO_ROOT/tests/kiri-standin.py" --no-pidfile "$@" < "$WORK/$name.in" > "$WORK/$name.out" 2>&1 &
    PID[$name]=$!
    exec {fd}> "$WORK/$name.in"
    FD[$name]=$fd
    for _ in $(seq 1 60); do [[ -s "$WORK/$name.out" ]] && break; sleep 0.05; done
    sleep 0.2
}
say() {
    local name=$1
    shift
    printf '%s\n' "$@" >&"${FD[$name]}"
}
hangup() {
    local fd=${FD[$1]}
    exec {fd}>&-
    wait "${PID[$1]}" 2> /dev/null
    unset "PID[$1]"
}
# waits up to $2 ms for the island's state to be $1; prints the ms it took, or "never"
until_state() {
    local t0
    t0=$(now)
    while (( $(now) - t0 <= $2 )); do
        [[ "$(prop state)" == "$1" ]] && { echo $(( $(now) - t0 )); return 0; }
        sleep 0.05
    done
    echo never
    return 1
}

for _ in $(seq 1 80); do [[ "$(call probe ready)" == true ]] && break; sleep 0.5; done
call probe begin
sleep 1.5
check "a bar: the island rests as its tab" "$(prop state)" rest

# ---- a session from the hello to the text typed
session a --state starting
check "the shell answers Kiri's hello: it draws the session" "$(cat "$WORK/a.out")" '{"koompi":1,"draws":true}'
check "starting: the island peeks the session, the bar's light stays out" "$(snap 1,2,3,4,5,6,7,9)" "peek|dictation|starting|true|true|true|false|Starting"
say a '{"state":"listening"}'
sleep 0.4
check "listening: a mic and Listening" "$(snap 2,3,7,8,9)" "dictation|listening|false|mic|Listening"
like "  the mic in the bar's recording-light colour, and a level" "$(call probe row)" '^glyph=mic tone=live level=true '
call probe resetLevels
say a "levels 2"
sleep 2.3
rate="$(call probe levelRate)"
like "  the level: Kiri's 20 Hz reaches the peek at 15 Hz or more, moving" "$rate" '^n=(3[0-9]|4[0-9]) hz=(1[5-9]|2[0-9])\.[0-9] distinct=([1-9][0-9]) drawn=0\.[0-9]+$'
say a '{"partial":"meet me at the station"}'
sleep 0.8
check "  the words so far on the line" "$(snap 9)" "meet me at the station"
like "  at the peek's widest from the first word, the newest kept in view" "$(call probe row)" 'elide=left truncated=false detailCut=false width=360 max=360 '
say a '{"partial":"meet me at the station at five and bring the long blue umbrella from the hall cupboard please"}'
sleep 0.8
like "  a line longer than the peek elides at its start" "$(call probe row)" 'elide=left truncated=true detailCut=false width=360 '
say a '{"partial":"meet"}'
sleep 0.5
like "  and the peek never narrows in a session" "$(call probe row)" 'width=360 '
sleep 2.5
check "held past the display's clock (osd.timeout 1000 ms)" "$(snap 1,2,3)" "peek|dictation|listening"
say a '{"state":"transcribing"}'
sleep 0.3
check "transcribing: Transcribing, the light still out" "$(snap 2,3,7,9)" "dictation|transcribing|false|Transcribing"
like "  no level, the mic in the text colour" "$(call probe row)" '^glyph=mic tone=fg level=false '
say a '{"state":"typing"}'
sleep 0.2
check "typing: still Transcribing" "$(snap 3,9)" "typing|Transcribing"
say a '{"state":"done","text":"Meet me at the station at five."}'
t0=$(now)
sleep 0.3
check "done: a check and the text typed, the light out" "$(snap 1,2,3,7,8,9)" "peek|dictation|done|false|check|Meet me at the station at five."
took="$(until_state rest 3000)"
like "  gone after its moment (1200 ms) while Kiri is still connected" "$(( $(now) - t0 )) $(snap 4)" '^1[2-9][0-9][0-9] true$'
check "  and the light stays out while Kiri lingers" "$(snap 7)" false
hangup a
sleep 0.3
check "Kiri gone: rest, no session" "$(snap 1,4,7)" "rest|false|false"

# ---- nothing heard: its moment outlives the connection
session b --state listening
say b '{"state":"no_speech"}'
sleep 0.2
hangup b
check "nothing heard: Didn't hear anything, held after Kiri hangs up" "$(snap 1,2,3,4,8,9)" "peek|dictation|no_speech|false|mic_off|Didn't hear anything"
took="$(until_state rest 2500)"
like "  then gone (1600 ms)" "$took" '^[0-9]+$'

# ---- errors in plain words, with the fix
session c --state starting
say c '{"state":"error","reason":"no_model","lang":"en","fix":"kiri model download parakeet","message":"Speech model not installed","hint":"Run: kiri model download parakeet"}'
sleep 0.4
check "no English model: what is wrong and the command that fixes it" "$(snap 2,3,8,9,10)" "dictation|error|error|No English speech model|In a terminal, run kiri model download parakeet"
like "  the glyph in the recording-light colour, the fix whole on the lines under it" "$(call probe row)" '^glyph=error tone=live level=false .* detailCut=false .* height=(4[4-9]|[5-7][0-9])$'
hangup c
sleep 3
check "  still there 3 s on, Kiri gone" "$(snap 1,2,3)" "peek|dictation|error"
took="$(until_state rest 4000)"
like "  gone at its 6 s" "$took" '^[0-9]+$'
session d --lang km --state starting
say d '{"state":"error","reason":"no_model","lang":"km","fix":"","message":"No Khmer model loaded","hint":""}'
sleep 0.4
check "Khmer: it says Khmer is not there, plainly" "$(snap 2,3,9,10)" "dictation|error|Khmer dictation isn't available yet|There's no Khmer speech model on this computer"
say d '{"state":"cancelled"}'
sleep 0.3
check "  a cancel takes the error down at once" "$(prop state)" rest
hangup d
session m --state starting
say m '{"state":"error","reason":"paste_failed","lang":"en","fix":"","message":"Paste failed","hint":"Text is in clipboard - press Ctrl+V"}'
sleep 0.4
check "paste failed: where the text is" "$(snap 8,9,10)" "content_paste|Couldn't type the text|It's on the clipboard: press Ctrl+V"
# every other reason Kiri sends, and one it may send later, which the peek says in Kiri's own words
# shellcheck disable=SC2088 # the peek shows the tilde, it is not a path here
log='~/.local/share/kiri/voice.log'
for want in "model_failed|error|The speech model didn't load|Details are in $log" \
    "mic|mic_off|Can't open the microphone|Another app may be using it" \
    "mic_busy|mic_off|Microphone busy, trying again|-" \
    "crashed|error|Dictation stopped|Details are in $log" \
    "later|error|Kiri's own words|Kiri's own hint"; do
    say m "{\"state\":\"error\",\"reason\":\"${want%%|*}\",\"lang\":\"en\",\"fix\":\"\",\"message\":\"Kiri's own words\",\"hint\":\"Kiri's own hint\"}"
    sleep 0.3
    check "  ${want%%|*}: what is wrong, and where to look" "${want%%|*}|$(snap 8,9,10)" "$want"
done
say m '{"state":"cancelled"}'
hangup m

# ---- cancelled, and a Kiri killed mid-session
session e --state listening
sleep 0.3
say e '{"state":"cancelled"}'
took="$(until_state rest 1000)"
like "kiri cancel: the peek goes at once" "$took" '^[0-9]{1,3}$'
hangup e
session f --state listening
say f '{"partial":"half a sentence"}'
sleep 0.4
kill -9 "${PID[f]}"
took="$(until_state rest 2000)"
like "a Kiri killed mid-session: the peek goes within 2 s" "$took" '^[0-9]+$'
check "  and the light is out" "$(snap 4,7)" "false|false"
unset "PID[f]"

# ---- the island open, a volume peek, a notice
call island open
sleep 0.5
session g --state listening
check "the island open is not covered: it stays open and the bar's light shows the session" "$(snap 1,6,7)" "open|false|true"
call island close
sleep 1
check "  closed, the peek takes the session and the light goes out" "$(snap 1,2,6,7)" "peek|dictation|true|false"
call osdVolume trigger
sleep 0.2
check "a volume peek has its moment in front" "$(snap 2)" volume
sleep 1.5
check "  then the dictation comes back" "$(snap 1,2,3)" "peek|dictation|listening"
notify-send -a Mail "Session paused" "Your answer is needed"
sleep 0.6
check "a notice waits behind the dictation" "$(snap 2)" dictation
say g '{"state":"cancelled"}'
sleep 0.5
check "  and shows after it" "$(snap 2)" notice
hangup g
call probe clearNotices
sleep 0.5

# ---- locked: the shell declines, and Kiri's own pill shows the session
call probe lock true
sleep 0.3
session h --state listening
check "locked: the answer is draws:false" "$(cat "$WORK/h.out")" '{"koompi":1,"draws":false}'
call probe lock false
sleep 0.8
check "  unlocked, no peek of that session (Kiri's pill has it) and the bar's light shows it" "$(snap 1,4,5,7)" "rest|true|false|true"
hangup h
sleep 0.3
check "  Kiri gone, the light goes out" "$(snap 7)" false

# ---- the bar at the bottom, vertical, absent
for where in bottom vertical none top; do
    call probe bar "$where"
    sleep 1
    session "p$where" --state listening
    sleep 0.6
    got="$(call probe place)"
    like "the bar $where: the dictation peek shows as the other peeks do" "$got" '^peek dictation '
    say "p$where" '{"state":"cancelled"}'
    hangup "p$where"
    call osdVolume trigger
    sleep 0.3
    volume="$(call probe place)"
    check "  in the window and place a volume peek takes" "${got#peek dictation }" "${volume#peek volume }"
    call osd hide > /dev/null
    sleep 0.5
done

# ---- motion: the peek grows out of the tab; with Reduce Motion it is the tab or the peek, never between
call probe record 900
session r1 --state listening
sleep 1.1
like "with motion the peek grows out of the tab, part way on some frames" "$(call probe frames)" 'between=[1-9]'
say r1 '{"state":"cancelled"}'
hangup r1
sleep 1
call probe reduce true
sleep 0.3
call probe record 900
session r2 --state listening
sleep 1.1
like "Reduce Motion: the tab or the peek, no frame between" "$(call probe frames)" 'between=0$'
say r2 '{"state":"cancelled"}'
hangup r2
call probe reduce false
sleep 1

# ---- contrast on the bar's floor
session k --state listening
say k '{"partial":"Meet me at the station at five"}'
for mode in dark light; do
    for glass in true false; do
        for wall in calm busy split; do
            call probe look "$mode" "$glass" "$wall"
            sleep 1.3
            echo "CONTRAST $mode $([[ $glass == true ]] && echo glass || echo solid) $wall $(call probe contrast)"
        done
    done
done
say k '{"state":"cancelled"}'
hangup k
call probe look dark true calm

# ---- a reload: the new shell answers on the same socket
call probe reload
sleep 1
for _ in $(seq 1 60); do [[ "$(call probe ready)" == true ]] && break; sleep 0.5; done
session z --state listening
check "after Quickshell.reload the shell answers on the same socket" "$(cat "$WORK/z.out")" '{"koompi":1,"draws":true}'
say z '{"state":"cancelled"}'
hangup z
echo DONE
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY WORK="$WORK" REPO_ROOT="$REPO_ROOT" PROBE_WORK="$WORK" \
    PROBE_PALETTE="$(jq -c . "$SHELL_ROOT/scripts/colors/palette.json")" \
    PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" QT_QPA_PLATFORM=wayland HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/rt" \
    DBUS_SYSTEM_BUS_ADDRESS="unix:path=$WORK/no-system-bus" \
    XDG_CONFIG_HOME="$WORK/config" XDG_STATE_HOME="$WORK/state" XDG_CACHE_HOME="$WORK/cache" XDG_DATA_HOME="$WORK/data" KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    timeout 300 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1280 --height 800 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1

grep -E '^(PASS|FAIL|CONTRAST) ' "$WORK/kwin.log"
grep -qx DONE "$WORK/kwin.log" || { tail -40 "$WORK/qs.log" >&2; fail "the probe did not finish"; }
grep -q '^FAIL ' "$WORK/kwin.log" && fail "the dictation peek did not behave as the design says"

# the contrast table: every look attached, on the bar's floor, the peek the one surface holding it
while read -r _ mode surface wall rest; do
    fg="$(sed -n 's/.*\bfg=\([0-9.]*\).*/\1/p' <<< "$rest")"
    sub="$(sed -n 's/.*\bsubtext=\([0-9.]*\).*/\1/p' <<< "$rest")"
    glyph="$(sed -n 's/.*\bglyph=\([0-9.]*\).*/\1/p' <<< "$rest")"
    [[ -n $fg && -n $sub && -n $glyph ]] || { fail "contrast $mode $surface $wall: no reading ('$rest')"; continue; }
    [[ $rest == *"attached=true"* && $rest == *"hangers=1"* && $rest == *"peek=dictation"* && $rest == *"same=true"* && $rest == *"glyphIsLive=true"* ]] \
        || fail "contrast $mode $surface $wall: the peek is not the one attached surface on the bar's floor ($rest)"
    awk -v f="$fg" -v s="$sub" -v g="$glyph" 'BEGIN { exit !(f >= 4.5 && s >= 4.5 && g >= 3) }' \
        || fail "contrast $mode $surface $wall: under 4.5:1 for text or 3:1 for the glyph ($rest)"
done < <(grep '^CONTRAST ' "$WORK/kwin.log")
(( $(grep -c '^CONTRAST ' "$WORK/kwin.log") == 12 )) || fail "the contrast table has $(grep -c '^CONTRAST ' "$WORK/kwin.log") of 12 looks"

plain="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log")"
errors="$(grep -E 'TypeError|ReferenceError|SyntaxError|Binding loop|Cannot assign|Unable to assign|is not a type' <<< "$plain" | grep -E 'island/|services/Dictation|bar/ModeIndicators|shell\.qml')"
[[ -z "$errors" ]] || { printf '%s\n' "$errors" >&2; fail "the dictation peek logged errors"; }
(( failed )) && exit 1
echo "ok   dictation in the island: the shell answers it draws, the peek held from hello to the last word (Starting, Listening with a 20 Hz level, the newest words in view at the peek's widest, Transcribing, the text with a check, Didn't hear anything, errors with their fix, Khmer said plainly), gone on a cancel at once and on a killed Kiri within 2 s, the bar's light out while the island shows it, an open island and a volume peek in front, a notice behind, declined while locked, Reduce Motion, any bar, 4.5:1 text and 3:1 glyph in all 12 looks, answering after a reload"
