#!/usr/bin/env bash
# right-panel-flush-session.sh room WxH|doors|pinned|screens|join: tests/test_right_panel_flush.sh's sessions.
#   room WxH: the real SidebarRight in a headless KWin of that size, on a private bus and runtime dir, under a stand-in
#     bar with a 40 px zone that picks its glass as the bar does. The card's top is the window's (the bar's lower edge)
#     and its right edge the window's (the screen's); its height is what it holds asks for, never more than the window
#     less the foot's room, with the default tiles, with the founder's (More shut and open) and with 0, 1 and 12
#     notifications; a change of height is one move of the lower edge, frame by frame, with nothing else moving, and
#     no move at all with Reduce Motion. Then the text's contrast on the card over a calm, a busy and a split
#     wallpaper, dark and light, glass and solid: computed from the card's fill over the wallpaper's worst under it,
#     4.5:1 or more in every one; over the split one the glass reaches it on the bar's tint floor (BarFloor).
#   doors, pinned, screens, join: the repo's Hyprland config and the whole shell, nested in a headless KWin
#     (tests/with-nested-hyprland.sh); each reads the shell's own report of the card (`qs ipc prop get sidebarRight`),
#     `hyprctl layers` against the output's edges and its reserved top (the bar's lower edge), and grim.
#   doors: Super+N opens the panel flush under the bar at the screen's right edge and closes it; every frame of the
#     slide keeps the card's top on the bar and its right edge on the screen's; Escape closes it and the keyboard goes
#     back to the window that had it; a click outside closes it; the island and the apps card each close it and are
#     closed by it
#   pinned: pinned, the card's width is reserved to the screen's edge, a tiled window ends one gap short of the card,
#     the bar still spans the screen, and neither the island nor the apps card closes it
#   screens: on a second output at 1366x768 it opens where the focus is, flush and inside the screen; 200 focus
#     switches past a fullscreen window on the other output with the panel opened: the shell lives and the panel never
#     turns up there; over the fullscreen window it floats a gap in from the screen's corner
#   join: with koompi-shelld (glass needs its window list), over a flat wallpaper and two split under the bar, glass
#     and solid: down columns through the join the step from the bar's last row to the card's first is no more than 2
#     levels past the largest step between neighbouring rows either side, open and part way out, and no hairline along
#     the hug corner's arc at the card's top right
# The nested session runs under prlimit --core=1, so a shell that crashes here never reaches systemd-coredump or the
# live desktop's crash toast; a crash is read from the shell's own crash folder and its pid.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
part=${1:-doors}

failed=0
fail() { printf 'FAIL: %s\n' "$1"; failed=$(( failed + 1 )); }

# ---------------------------------------------------------------------------------------------------------- room
if [[ $part == room ]]; then
    size=${2:-1920x1200}
    for tool in qs kwin_wayland dbus-run-session magick jq notify-send; do
        command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, the card's height not run"; exit 0; }
    done
    [[ -f "$SHELL_ROOT/modules/common/widgets/shapes/material-shapes.js" ]] || { echo "skip: the shapes submodule is not checked out, the shell cannot load"; exit 0; }
    WORK="$(mktemp -d)" || { fail "mktemp -d failed"; exit 1; }
    RUN="$(mktemp -d /tmp/rp.XXXXXX)"
    trap '(( failed )) && echo "kept $WORK" || rm -rf "$WORK"; rm -rf "$RUN"' EXIT
    chmod 700 "$RUN"
    mkdir -p "$WORK/shell" "$WORK/home/.config/koompi" "$WORK/home/.local/state/quickshell/user" "$WORK/home/.cache" "$WORK/home/.local/share" "$WORK/bin"
    for entry in "$SHELL_ROOT"/*; do
        ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"
    done
    echo greeted > "$WORK/home/.local/state/quickshell/user/first_run.txt"
    echo '{"windows": {"workspaceHelp": false}}' > "$WORK/home/.config/koompi/config.json"
    printf '#!/usr/bin/env bash\nexec cat > /dev/null\n' > "$WORK/bin/koompi-shelld"
    printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/easyeffects"
    printf '#!/usr/bin/env bash\necho "Status update: Disconnected"\nexit 0\n' > "$WORK/bin/warp-cli"
    chmod +x "$WORK/bin"/*
    magick -size 640x400 xc:'#6a7080' "$WORK/calm.png"
    # busy all over, the strip under the bar as much as the band under the card: 15 px squares, near black and near white
    magick -size 640x400 tile:pattern:checkerboard +level-colors '#20242c,#d8dce4' "$WORK/busy.png"
    magick -size 640x400 xc:'#e8e8e8' -fill '#585858' -draw 'rectangle 0,0 639,59' "$WORK/split.png"
    cat > "$WORK/shell/flush_probe.qml" <<'QML'
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.koompi.bar
import qs.modules.koompi.sidebarRight

ShellRoot {
    id: probe
    readonly property string work: Quickshell.env("PROBE_WORK")
    property string wall: probe.work + "/calm.png"
    property bool smart: true
    property var samples: []
    property real t0: 0
    property real until: 0

    SidebarRight {
        id: sr
    }
    BarScheme {
        id: ownTone
    }
    BarScheme {
        id: otherTone
        flipped: true
    }

    // stands in for Bar.qml's window: a strip along the top with its zone, choosing its glass as BarContent does
    PanelWindow {
        id: host
        WlrLayershell.namespace: "quickshell:bar"
        anchors { left: true; right: true; top: true }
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
        // while a surface hangs flush from the bar (BarHang), the glass's tint has a floor, as in BarContent
        readonly property BarFloor barFloor: BarFloor {
            scheme: host.barScheme
            wallpaper: probe.wall
            screenHeight: host.screen?.height ?? 0
            own: host.barGlass?.tint ?? 0
        }
        readonly property color barSurface: host.barScheme.surface
        readonly property color barSurfaceTarget: host.barGlass ? ColorUtils.applyAlpha(host.barScheme.glass, host.barFloor.tint) : Appearance.colors.colBarBackground
        readonly property string barWallpaper: probe.wall
    }

    function walk(item, out) {
        if (!item)
            return out;
        out.push(item);
        for (const child of item.children ?? [])
            probe.walk(child, out);
        return out;
    }
    function named(name) { return probe.walk(sr.panel?.contentItem, []).find(i => i.objectName === name) ?? null; }
    function read() {
        const w = sr.panel, card = probe.named("panel-surface"), head = sr.content?.head;
        if (!w || !card || !head)
            return null;
        return [Math.round(card.x), Math.round(card.y * 100) / 100, Math.round(card.width), Math.round(card.height * 100) / 100, Math.round(w.width),
                Math.round(head.mapToItem(null, 0, 0).y * 100) / 100];
    }
    FrameAnimation {
        running: probe.until > 0
        onTriggered: {
            const v = probe.read();
            if (v)
                probe.samples.push([Date.now() - probe.t0].concat(v));
            if (Date.now() > probe.until)
                probe.until = 0;
        }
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

    IpcHandler {
        target: "probe"

        function ready(): bool {
            return Config.ready && ["calm", "busy", "split"].every(n => BarTone.tones[`${probe.work}/${n}.png`] !== undefined) && host.screen !== null;
        }
        function begin(): void {
            BarSurface.register(host.screen.name, host);
        }
        function state(): string {
            const w = sr.panel, v = probe.read(), c = sr.content;
            if (!w || !v)
                return "none";
            return `card=${v[0]},${v[1]} ${v[2]}x${v[3]} win=${v[4]}x${Math.round(w.height)} natural=${Math.ceil(c.natural)} avail=${Math.round(w.avail)}`
                + ` attached=${w.attached} reveal=${w.reveal} notes=${Math.round(c.notes.height)}/${Math.round(c.notes.contentHeight)}`
                + ` more=${c.head.more} n=${Notifications.list.length} hang=${w.hang.bar !== null}/${w.hang.out}/${Math.round(w.hang.top)}-${Math.round(w.hang.bottom)}`;
        }
        // Bluetooth and the battery exist on the founder's laptop and not in a headless session
        function founder(): void {
            Config.options.controlCenter.extraModules = ["screenRecord", "gameMode", "easyEffects", "cloudflareWarp", "antiFlashbang", "mic"];
            const bt = probe.named("cc-bluetooth");
            bt.available = true;
            const battery = sr.content.head.column.children.find(k => String(k).startsWith("QQuickLoader") && !k.active);
            if (battery) {
                battery.active = true;
                battery.visible = true;
            }
        }
        function more(on: bool): void {
            sr.content.head.setMore(on);
        }
        function reduce(on: bool): void {
            Config.options.appearance.reduceMotion = on;
        }
        function clear(): void {
            Notifications.discardAllNotifications();
        }
        function record(ms: int): void {
            probe.samples = [];
            probe.t0 = Date.now();
            probe.until = probe.t0 + ms;
        }
        function frames(): string {
            return probe.samples.map(s => s.join(" ")).join("\n");
        }
        function look(mode: string, glass: bool, wall: string): void {
            probe.palette(mode);
            probe.smart = glass;
            probe.wall = `${probe.work}/${wall}.png`;
        }
        // the text on the card against the card's fill over the wallpaper's worst under it
        function contrast(): string {
            const w = sr.panel, s = w.scheme, h = host.screen.height, c = w.fill;
            const tiles = BarTone.under(probe.wall, w.hang.top / h, w.hang.bottom / h);
            const wall = s.lightText ? Math.max(...tiles.map(t => Math.min(1, t.mean + t.sd))) : Math.min(...tiles.map(t => Math.max(0, t.mean - t.sd)));
            const under = Qt.rgba(c.a * c.r + (1 - c.a) * wall, c.a * c.g + (1 - c.a) * wall, c.a * c.b + (1 - c.a) * wall, 1);
            const strip = BarTone.tones[probe.wall];
            return `fg=${s.contrast(s.fg, under).toFixed(2)} subtext=${s.contrast(s.subtext, under).toFixed(2)} alpha=${c.a.toFixed(2)}`
                + ` glass=${host.barGlass !== null} flipped=${s.flipped} wall=${wall.toFixed(2)} attached=${w.attached}`
                + ` own=${(host.barGlass?.tint ?? 0).toFixed(2)} floor=${host.barFloor.floor.toFixed(2)} hangers=${host.barFloor.hangers.length}`;
        }
    }

    Timer {
        interval: 500
        running: true
        onTriggered: ["calm", "busy", "split"].forEach(n => BarTone.measure(`${probe.work}/${n}.png`))
    }
}
QML
    cat > "$WORK/inner.sh" <<'SH'
#!/usr/bin/env bash
set -uo pipefail
unset HYPRLAND_INSTANCE_SIGNATURE
cd "$WORK/shell" || exit 1
qs -p flush_probe.qml > "$WORK/qs.log" 2>&1 &
qs_pid=$!
call() { qs -p flush_probe.qml ipc call "$@" 2> /dev/null < /dev/null; }
note() { printf '%s\t%s\n' "$1" "$2" >> "$WORK/readings"; }
for _ in $(seq 1 120); do [[ "$(call probe ready)" == true ]] && break; sleep 0.5; done
[[ "$(call probe ready)" == true ]] || { note dead "the probe never became ready"; kill "$qs_pid" 2> /dev/null; exit 0; }
call probe begin
sleep 1
call sidebarRight open
sleep 2.5
note default "$(call probe state)"
# the slide, frame by frame
call sidebarRight close; sleep 1
call probe record 900; call sidebarRight open; sleep 1.3
call probe frames > "$WORK/frames-open"
call probe record 700; call sidebarRight close; sleep 1.1
call probe frames > "$WORK/frames-close"
call sidebarRight open; sleep 1.5

call probe founder; sleep 2
note founder-shut "$(call probe state)"
call probe record 900; call probe more true; sleep 1.3
call probe frames > "$WORK/frames-more-open"
note founder-open "$(call probe state)"
call probe record 900; call probe more false; sleep 1.3
call probe frames > "$WORK/frames-more-shut"
note founder-shut-again "$(call probe state)"

call probe record 1200
notify-send -a Mail "Session paused" "Your answer is needed"
sleep 1.6
call probe frames > "$WORK/frames-note"
note one "$(call probe state)"
for i in 2 3 4 5 6 7 8 9 10 11 12; do notify-send -a "App $i" "Notice $i" "The body of notice $i, long enough to take its line"; done
sleep 2.5
note twelve "$(call probe state)"
call probe clear; sleep 2
note cleared "$(call probe state)"

call probe reduce true; sleep 0.5
call probe record 700; call probe more true; sleep 1.1
call probe frames > "$WORK/frames-reduce"
note reduce-open "$(call probe state)"
call probe more false; sleep 0.5
call probe reduce false; sleep 0.5

for mode in dark light; do
    for glass in true false; do
        for wall in calm busy split; do
            call probe look "$mode" "$glass" "$wall"
            sleep 1.3
            note "contrast $mode $([[ $glass == true ]] && echo glass || echo solid) $wall" "$(call probe contrast)"
        done
    done
done
note done done
kill "$qs_pid" 2> /dev/null
SH
    chmod +x "$WORK/inner.sh"
    env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY WORK="$WORK" PROBE_WORK="$WORK" \
        PROBE_PALETTE="$(jq -c . "$SHELL_ROOT/scripts/colors/palette.json")" PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" \
        QT_QPA_PLATFORM=wayland HOME="$WORK/home" XDG_RUNTIME_DIR="$RUN" XDG_CONFIG_HOME="$WORK/home/.config" XDG_STATE_HOME="$WORK/home/.local/state" \
        XDG_CACHE_HOME="$WORK/home/.cache" XDG_DATA_HOME="$WORK/home/.local/share" KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
        DBUS_SYSTEM_BUS_ADDRESS="unix:path=$WORK/no-system-bus" \
        timeout 200 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width "${size%x*}" --height "${size#*x}" \
            --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1

    reading() { awk -F'\t' -v k="$1" '$1 == k { print $2; exit }' "$WORK/readings" 2> /dev/null; }
    field() { sed -n "s/.*\b$2=\([^ ]*\).*/\1/p" <<< "$1"; }
    dump() { echo "--- readings ---"; cat -- "$WORK/readings" 2> /dev/null; echo "--- qs.log ---"; grep -vE 'qmlscanner|^\s*$' "$WORK/qs.log" 2> /dev/null | tail -25; }
    [[ "$(reading done)" == done ]] || { dump; fail "room $size: the probe session did not finish ($(reading dead))"; exit 1; }

    # the card fits what it holds, flush at the window's top and right
    fits() { # LABEL
        local s card xy wh x y w h win nat av want notes
        s="$(reading "$1")"
        card="$(sed -n 's/^card=\([^ ]* [^ ]*\) .*/\1/p' <<< "$s")"
        xy="${card%% *}"; wh="${card#* }"; x="${xy%,*}"; y="${xy#*,}"; w="${wh%x*}"; h="${wh#*x}"
        win="$(field "$s" win)"; nat="$(field "$s" natural)"; av="$(field "$s" avail)"
        [[ -n $h && -n $nat && -n $av ]] || { fail "room $size, $1: no reading ('$s')"; return 1; }
        want=$(( nat < av ? nat : av ))
        [[ $y == 0 ]] || fail "room $size, $1: the card's top is $y px below the window's, not on the bar's edge ($s)"
        (( x + w == ${win%x*} )) || fail "room $size, $1: the card ends at $(( x + w )) of a window ${win%x*} wide, not on the screen's edge ($s)"
        [[ $h == "$want" ]] || fail "room $size, $1: the card is $h tall; what it holds asks for $nat and the window gives $av, so $want ($s)"
        (( ${h%.*} <= av )) || fail "room $size, $1: the card is $h tall, more than the $av the window gives ($s)"
        [[ "$(field "$s" attached)" == true ]] || fail "room $size, $1: the card is not joined to the bar ($s)"
        notes="$(field "$s" notes)"
        (( nat > av )) || (( ${notes#*/} <= ${notes%/*} )) || fail "room $size, $1: the card has all it asks for and the notifications still scroll in their room (notes $notes; $s)"
        last_h=$h; last_nat=$nat; last_av=$av
        echo "INFO room $size, $1: $s"
    }
    before=$failed
    fits default; h_default=$last_h
    [[ "$(field "$(reading default)" hang)" == true/true/40-$(( 40 + ${last_h%.*} )) ]] \
        || fail "room $size: out and flush, the panel says so wrongly: hang=$(field "$(reading default)" hang), want true/true/40-$(( 40 + ${last_h%.*} ))"
    fits founder-shut; h_shut=$last_h
    fits founder-open; h_open=$last_h; nat_open=$last_nat
    fits founder-shut-again
    [[ $last_h == "$h_shut" ]] || fail "room $size: More shut again leaves the card $last_h tall, not the $h_shut it was"
    (( nat_open > ${h_shut%.*} )) || fail "room $size: with More open the card asks for no more ($nat_open) than with it shut ($h_shut)"
    fits one; h_one=$last_h
    (( ${h_one%.*} > ${h_shut%.*} || ${h_one%.*} == last_av )) || fail "room $size: one notification left the card $h_one tall, no taller than without ($h_shut)"
    fits twelve; h_twelve=$last_h
    s="$(reading twelve)"; notes="$(field "$s" notes)"
    [[ "$(field "$s" n)" == 12 ]] || fail "room $size: the twelve notifications are $(field "$s" n) in the list"
    if (( last_nat > last_av )); then
        (( ${notes#*/} > ${notes%/*} )) || fail "room $size: twelve notifications ask for $last_nat of $last_av, and their room does not scroll (notes $notes)"
    fi
    fits cleared
    [[ $last_h == "$h_shut" ]] || fail "room $size: with the notifications cleared the card is $last_h tall, not the $h_shut it was"
    (( failed == before )) && echo "PASS room $size: the card is as tall as what it holds, flush under the bar at the screen's edge: the default tiles $h_default, the founder's $h_shut and $h_open with More open, one notification $h_one, twelve $h_twelve of $last_av"

    # frames: T X Y W H WINW HEADY. One move of the lower edge: the top, the right edge, the width and the content hold.
    moved() { # FILE LABEL up|down|none
        local f="$WORK/frames-$1" out
        [[ -s $f ]] || { fail "room $size, $2: no frames"; return; }
        out="$(awk -v want="$3" '
            NR == 1 { x = $2; y = $3; w = $4; h0 = $5; head = $7 }
            { if ($2 != x || $3 != y || $4 != w) other = other " " $1 "ms:" $2 "," $3 " " $4
              if ($7 != head) content = content " " $1 "ms:" $7
              if (NR > 1 && want == "up" && $5 < p - 0.01) back = back " " p "->" $5
              if (NR > 1 && want == "down" && $5 > p + 0.01) back = back " " p "->" $5
              p = $5; hs[NR] = $5 }
            END { for (i = 1; i <= NR; i++) if (hs[i] != h0 && hs[i] != p) mid++
                  printf "%s|%s|%s|%d|%s|%s|%d\n", other, content, back, mid, h0, p, NR }' "$f")"
        IFS='|' read -r other content back mid from to n <<< "$out"
        [[ -z $other ]] || fail "room $size, $2: the card's top, right edge or width moved:$other"
        [[ -z $content ]] || fail "room $size, $2: what the card holds moved:$content"
        [[ -z $back ]] || fail "room $size, $2: the lower edge went back on itself:$back"
        if [[ $3 == none ]]; then
            (( mid == 0 )) || fail "room $size, $2: $mid frames part way between $from and $to, with Reduce Motion"
        elif [[ $from != "$to" ]]; then
            (( mid >= 2 )) || fail "room $size, $2: $mid frames part way between $from and $to; the lower edge jumped"
        fi
        echo "INFO room $size, $2: $n frames, the card $from to $to, $mid part way"
    }
    before=$failed
    moved more-open "More opening" up
    moved more-shut "More shutting" down
    moved note "a notification arriving" up
    moved reduce "More opening with Reduce Motion" none
    (( failed == before )) && echo "PASS room $size: a change of height is one move of the card's lower edge, with its top, its right edge and what it holds still; no move with Reduce Motion"

    # the slide: T X Y W H WINW HEADY; the top on the bar and the right edge on the screen's every frame
    before=$failed
    for way in open close; do
        f="$WORK/frames-$way"
        off="$(awk '$4 > 0 && ($3 != 0 || $2 + $4 != $6) { print $1 "ms " $2 "," $3 " " $4 "x" $5 }' "$f" | head -3 | tr '\n' ';')"
        [[ -z $off ]] || fail "room $size, the slide ($way): a frame with the card's top off the bar or its edge off the screen's: $off"
        widths="$(awk '{ print $4 }' "$f")"
        mids="$(awk -v full="$(sort -n <<< "$widths" | tail -1)" '$1 > 0 && $1 < full' <<< "$widths" | wc -l)"
        (( mids >= 2 )) || fail "room $size, the slide ($way): $mids frames with the card part way out"
        if [[ $way == open ]]; then
            turn="$(awk 'NR > 1 && $1 < p { print p "->" $1 } { p = $1 }' <<< "$widths" | head -3 | tr '\n' ' ')"
        else
            turn="$(awk 'NR > 1 && $1 > p { print p "->" $1 } { p = $1 }' <<< "$widths" | head -3 | tr '\n' ' ')"
        fi
        [[ -z $turn ]] || fail "room $size, the slide ($way): the card turned back: $turn"
        echo "INFO room $size, the slide ($way): $(wc -l < "$f") frames, $mids part way, widths $(tr '\n' ' ' <<< "$widths" | cut -c1-110)"
    done
    (( failed == before )) && echo "PASS room $size: every frame of the slide keeps the card's top on the bar's edge and its right edge on the screen's, out and back"

    # contrast: asserted over the calm, the busy and the split wallpaper (the strip under the bar one tone, the band
    # under the card another), glass and solid, on the attached panel: over the split one the glass holds only because
    # the panel is on the bar's tint floor (SidebarRightWindow.hang, a BarHang), and it is the one hanger there
    before=$failed
    for mode in dark light; do
        for surface in glass solid; do
            for wall in calm busy split; do
                s="$(reading "contrast $mode $surface $wall")"
                fg="$(field "$s" fg)"; sub="$(field "$s" subtext)"
                [[ -n $fg && -n $sub ]] || { fail "room $size, contrast $mode $surface $wall: no reading ('$s')"; continue; }
                [[ $(field "$s" attached) == true ]] || fail "room $size, contrast $mode $surface $wall: the panel is not attached, so this is not the bar's tint"
                [[ $(field "$s" hangers) == 1 ]] || fail "room $size, contrast $mode $surface $wall: $(field "$s" hangers) surfaces hold the bar's floor with the panel out; it is to be the one"
                awk -v a="$fg" -v b="$sub" 'BEGIN { exit !(a >= 4.5 && b >= 4.5) }' \
                    || fail "room $size, contrast $mode $surface $wall: text under 4.5:1 on the card ($s)"
                echo "INFO room $size, contrast $mode $surface $wall: $s"
            done
        done
    done
    (( failed == before )) && echo "PASS room $size: the attached card's text and subtext keep 4.5:1 over the calm, the busy and the split wallpaper, glass and solid, dark and light, the panel the one surface on the bar's floor"

    if errors="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log" | grep -E 'Binding loop|TypeError|ReferenceError|Cannot assign|Unable to assign|is not a type' | grep -E 'sidebarRight/|controlCenter/|bar/BarHungShape|flush_probe\.qml')"; then
        echo "$errors"
        fail "room $size: the right panel logged a binding loop or a script error"
    fi
    (( failed )) && { dump; exit 1; }
    echo "ok   right panel flush (room $size)"
    exit 0
fi

# -------------------------------------------------------------------------------------- the nested Hyprland parts
if [[ ${2:-} != --inner ]]; then
    for tool in Hyprland hyprctl kwin_wayland dbus-run-session qs jq grim magick python3 kitty wtype; do
        command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, nested Hyprland not run"; exit 0; }
    done
    [[ -f "$SHELL_ROOT/modules/common/widgets/shapes/material-shapes.js" ]] || { echo "skip: the shapes submodule is not checked out, the shell cannot load"; exit 0; }
    PANEL_SHELLD="${KOOMPI_SHELLD_BIN:-}"
    for candidate in "$HOME/.local/bin/koompi-shelld" "$REPO_ROOT/shell-services/target/release/koompi-shelld"; do
        [[ -n $PANEL_SHELLD && -x $PANEL_SHELLD ]] && break
        PANEL_SHELLD="$candidate"
    done
    [[ -x $PANEL_SHELLD ]] || PANEL_SHELLD=""
    if [[ $part == join && -z $PANEL_SHELLD ]]; then
        echo "skip: no koompi-shelld, the join between the bar and the panel not measured"
        exit 0
    fi
    export PANEL_SHELLD
    core=()
    command -v prlimit > /dev/null 2>&1 && core=(prlimit --core=1 --)
    # the nested shell keeps off the host's system bus (test_shell_off_host_services); its stand-in easyeffects is
    # at the head of its PATH below
    DBUS_SYSTEM_BUS_ADDRESS="unix:path=${TMPDIR:-/tmp}/no-system-bus-$$" "${core[@]}" "$REPO_ROOT/tests/with-nested-hyprland.sh" bash "${BASH_SOURCE[0]}" "$part" --inner
    rc=$?
    (( rc == 77 )) && { echo "skip: Hyprland or KWin not installed"; exit 0; }
    exit "$rc"
fi

# the shell as a session starts it, with nothing of the host: no first-run greeting, no conflict dialog, no daemon
mkdir -p "$HOME/.config/quickshell" "$HOME/.config/koompi" "$HOME/.local/state/quickshell/user" "$HOME/stubs"
ln -s "$SHELL_ROOT" "$HOME/.config/quickshell/koompi"
ln -s "$REPO_ROOT/dots/.config/fontconfig" "$HOME/.config/fontconfig"
echo greeted > "$HOME/.local/state/quickshell/user/first_run.txt"
echo '{"windows": {"workspaceHelp": false}}' > "$HOME/.config/koompi/config.json"
printf '#!/usr/bin/env bash\nexit 1\n' > "$HOME/stubs/koompi-shelld"
printf '#!/usr/bin/env bash\nexit 0\n' > "$HOME/stubs/easyeffects"
printf '#!/usr/bin/env bash\ncase " $* " in *" kded6 "* | *" mako "* | *" dunst "*) exit 1 ;; esac\nexec %q "$@"\n' "$(command -v pidof)" > "$HOME/stubs/pidof"
chmod +x "$HOME/stubs"/*
export PATH="$HOME/stubs:$PATH" KOOMPI_SHELLD="$HOME/stubs/koompi-shelld"
crashes="$XDG_CACHE_HOME/quickshell/crashes"
states="$XDG_STATE_HOME/quickshell/states.json"

QS=""
clients=()
cleanup() {
    for c in "${clients[@]}"; do kill "$c" 2> /dev/null; done
    [[ -n $QS ]] && { kill "$QS" 2> /dev/null; wait "$QS" 2> /dev/null; }
    hyprctl -j clients 2> /dev/null | jq -r '.[] | select(.pid > 0) | .pid' | xargs -r kill -TERM 2> /dev/null
    hyprctl output remove HEADLESS-2 > /dev/null 2>&1
}
trap cleanup EXIT

a="$(hyprctl -j monitors | jq -r '.[0].name')"
focus() { hyprctl dispatch "hl.dsp.focus({ monitor = \"$1\" })" > /dev/null; }
start_shell() {
    qs -c koompi >> "$HOME/qs.log" 2>&1 &
    QS=$!
    for _ in $(seq 1 120); do qs -c koompi ipc show > /dev/null 2>&1 && break; sleep 0.5; done
    sleep 2
}
prop() { qs -c koompi ipc prop get "${2:-sidebarRight}" "$1" 2> /dev/null; }
call() { qs -c koompi ipc call "$@" > /dev/null 2>&1; }
shortcut() { hyprctl dispatch "hl.dsp.global(\"quickshell:$1\")" > /dev/null; }
# waits up to $2 s (default 3) for `prop opened` to read $1
opened_is() {
    local want=$1 i
    for i in $(seq 1 $(( ${2:-3} * 10 ))); do [[ "$(prop opened)" == "$want" ]] && return 0; sleep 0.1; done
    return 1
}
alive() {
    local state=""
    [[ -r /proc/$QS/stat ]] && state="$(sed 's/^.*) //' "/proc/$QS/stat" | cut -d' ' -f1)"
    [[ -n $state && $state != Z ]] && ! compgen -G "$crashes/*" > /dev/null
}
dead=0
shell_lives() {
    (( dead )) && return 1
    alive && return 0
    fail "$1: the shell died (pid $QS gone or a crash report in $crashes)"
    dead=1
    return 1
}
shell_lives_or_quit() { shell_lives "$1" || { echo "shell log tail:"; tail -15 "$HOME/qs.log"; exit 1; }; }
# "x,y wxh" of layer $2 (default the panel's) on output $1, nothing when it has none
layer_on() {
    hyprctl -j layers | jq -r --arg m "$1" --arg n "quickshell:${2:-sidebarRight}" '.[$m].levels // {} | [.[][] | select(.namespace == $n)] | first // empty | "\(.x),\(.y) \(.w)x\(.h)"'
}
mon() { hyprctl -j monitors | jq -r --arg m "$1" ".[] | select(.name == \$m) | $2"; }
bar_edge() { mon "$1" '.y + .reserved[1]'; }
# a click at x y of output $1, through a virtual pointer over the whole layout, with the clock running
click() {
    local w h ox oy
    w="$(hyprctl -j monitors | jq '[.[] | .x + .width] | max')"
    h="$(hyprctl -j monitors | jq '[.[] | .y + .height] | max')"
    ox="$(mon "$1" .x)"; oy="$(mon "$1" .y)"
    python3 - "$REPO_ROOT/tests" "$w" "$h" $(( ox + $2 )) $(( oy + $3 )) >> "$HOME/click.log" 2>&1 <<'PY'
import os, struct, sys, time
sys.path.insert(0, sys.argv[1])
from wl_virtual_pointer import Wire, create_pointer
width, height, x, y = (int(v) for v in sys.argv[2:6])
if os.path.realpath(os.environ["XDG_RUNTIME_DIR"]) == os.path.realpath(os.path.join("/run", "user", str(os.getuid()))):
    sys.exit("refusing to give the logged-in session a second pointer")
now = lambda: int(time.monotonic() * 1000) & 0xFFFFFFFF
wire = Wire(os.path.join(os.environ["XDG_RUNTIME_DIR"], os.environ["WAYLAND_DISPLAY"]))
pointer = create_pointer(wire)
for dx in (0, 1):  # the second move lands once the surface under the pointer has its enter
    wire.request(pointer, 1, struct.pack("<IIIII", now(), x + dx, y, width, height)); wire.request(pointer, 4); wire.roundtrip()
    time.sleep(0.4)
for state in (1, 0):
    wire.request(pointer, 2, struct.pack("<III", now(), 0x110, state)); wire.request(pointer, 4); wire.roundtrip()
    time.sleep(0.03)
PY
}
# the panel where it should be on output $1, case $2: its layer's right edge the output's and its top the bar's lower
# edge (or $3), the card at the window's top and right, as tall as it asks for and inside the output. $4 `floating`
# for a card a gap in from the corner.
card_seen=""
card_at() {
    local got card xy wh x y w h lx ly lw lh ow oh ox want_y=${3:-$(bar_edge "$1")} heights
    for _ in $(seq 1 30); do got="$(layer_on "$1")"; [[ -n $got ]] && break; sleep 0.1; done
    [[ -n $got ]] || { fail "$2: no panel layer on $1"; return 1; }
    sleep 0.7
    got="$(layer_on "$1")"
    xy="${got%% *}"; wh="${got#* }"; lx="${xy%,*}"; ly="${xy#*,}"; lw="${wh%x*}"; lh="${wh#*x}"
    ox="$(mon "$1" .x)"; ow="$(mon "$1" .width)"; oh="$(mon "$1" .height)"
    (( lx + lw == ox + ow )) || fail "$2: the panel's layer on $1 ends at x $(( lx + lw )), not the output's right edge $(( ox + ow ))"
    [[ $ly == "$want_y" ]] || fail "$2: the panel's layer on $1 starts at y $ly, not $want_y"
    card="$(prop card)"
    [[ $card =~ ^-?[0-9]+,-?[0-9]+\ [0-9]+x[0-9]+$ ]] || { fail "$2: the shell reports no card ('$card')"; return 1; }
    xy="${card%% *}"; wh="${card#* }"; x="${xy%,*}"; y="${xy#*,}"; w="${wh%x*}"; h="${wh#*x}"
    heights="$(prop heights)"
    if [[ ${4:-attached} == attached ]]; then
        [[ $y == 0 ]] || fail "$2: the card's top is $y px under the window's, not on the bar's edge"
        (( x + w == lw )) || fail "$2: the card ends at $(( x + w )) of a window $lw wide, not on the screen's right edge"
        [[ "$(prop attached)" == true ]] || fail "$2: the card is not joined to the bar"
    else
        (( y > 0 && x + w < lw )) || fail "$2: floating, the card is at $x,$y ${w}x$h of a window $lw wide, not a gap in from the corner"
        [[ "$(prop attached)" == false ]] || fail "$2: the card is joined to a bar that is not there"
    fi
    (( h == (${heights%/*} < ${heights#*/} ? ${heights%/*} : ${heights#*/}) )) || fail "$2: the card is $h tall; it asks for ${heights%/*} and the window gives ${heights#*/}"
    (( w > 0 && h > 0 && w * 2 < ow && ly - $(mon "$1" .y) + y + h <= oh )) || fail "$2: the card ${w}x$h does not fit on $1 (${ow}x$oh)"
    card_seen="$card"
}

if [[ $part == doors ]]; then
    focus "$a"
    start_shell
    shell_lives_or_quit "start"
    [[ -z "$(layer_on "$a")" ]] || fail "start: a panel layer on $a at rest: $(layer_on "$a")"
    kitty --class panelprobe sh -c 'cat > "$HOME/typed"' > /dev/null 2>&1 &
    clients+=($!)
    for _ in $(seq 1 50); do hyprctl -j activewindow | jq -e '.class == "panelprobe"' > /dev/null 2>&1 && break; sleep 0.2; done
    hyprctl -j activewindow | jq -e '.class == "panelprobe"' > /dev/null 2>&1 || fail "the terminal for the keyboard check never took focus"
    sleep 0.5

    # Super+N: Hyprland holds the chord for the shell's shortcut, and the shortcut is run as the chord runs it. The
    # chord typed through wtype's virtual keyboard is tried first and reported: nested, Hyprland may not take a
    # modifier from it (tests/test_assistant_window.sh reports the same of Super+A)
    before=$failed
    hyprctl binds -j | jq -e 'any(.[]; .description == "Shell: Quick settings and notifications" and .modmask == 64 and (.key | ascii_downcase) == "n")' > /dev/null \
        || fail "Hyprland holds no Super+N for \"Shell: Quick settings and notifications\""
    grep -q 'hl.bind("SUPER + N", hl.dsp.global("quickshell:sidebarRightToggle")' "$HOME/.config/hypr/hyprland/keybinds.lua" \
        || fail "keybinds.lua does not bind Super+N to the shell's sidebarRightToggle"
    shortcut() { hyprctl dispatch 'hl.dsp.global("quickshell:sidebarRightToggle")' > /dev/null 2>&1; }
    wtype -k Shift_R -M logo -k n -m logo
    if opened_is true; then
        echo "INFO Super+N typed through wtype opened the panel"
        typed=1
    else
        echo "INFO Super+N typed through wtype left the panel shut (opened=$(prop opened)); the shortcut the chord is bound to is run instead"
        typed=0
        shortcut
    fi
    super_n() { if (( typed )); then wtype -k Shift_R -M logo -k n -m logo; else shortcut; fi; }
    if opened_is true; then
        card_at "$a" "Super+N on $a"
        [[ "$(prop screen)" == "$a" ]] || fail "Super+N on $a opened the panel on '$(prop screen)'"
        (( $(mon "$a" '.reserved[2]') == 0 )) || fail "unpinned, the panel reserves $(mon "$a" '.reserved[2]') px of $a's right side"
        wtype -k Escape
        opened_is false || fail "Escape did not close the panel"
        sleep 0.6
        [[ -z "$(layer_on "$a")" ]] || fail "the panel's layer is still on $a after Escape"
        wtype abc; wtype -k Return; sleep 0.6
        [[ "$(cat "$HOME/typed" 2> /dev/null)" == abc ]] || fail "after Escape the keyboard did not go back to the terminal: it got '$(cat "$HOME/typed" 2> /dev/null)'"
        super_n
        opened_is true || fail "a second Super+N opened nothing"
        sleep 0.5
        super_n
        opened_is false || fail "Super+N with the panel open did not close it"
    else
        fail "Super+N opened no panel (opened=$(prop opened))"
    fi
    (( failed == before )) && echo "PASS Super+N opens the panel under the bar at $a's right edge ($card_seen), as tall as it asks ($(prop heights)); Escape closes it and the terminal gets 'abc'; Super+N again closes it"
    shell_lives_or_quit "after Super+N"
    [[ -n $card_seen ]] || { fail "the panel never opened, so the slide and the closing were not tried"; exit 1; }

    # every ~15 ms from a call to 700 ms after it: the card the shell reports and its layer
    sample() {
        local t0 now caller
        t0=$(date +%s%N)
        "$@" > /dev/null 2>&1 &
        caller=$!
        while :; do
            now=$(( ($(date +%s%N) - t0) / 1000000 ))
            (( now > 700 )) && break
            printf '%s|%s|%s\n' "$now" "$(prop card)" "$(layer_on "$a")"
        done
        wait "$caller"
    }
    # a frame is off when its layer does not end on the output's right edge at the bar's lower edge, or the card in it
    # is not at the window's top and right
    off_frames() {
        awk -F'|' -v r="$(( $(mon "$a" .x) + $(mon "$a" .width) ))" -v e="$(bar_edge "$a")" '$3 != "" && $2 != "" {
            split($3, l, /[ ,x]/); split($2, c, /[ ,x]/)
            if (c[3] + 0 == 0) next
            if (l[1] + l[3] != r || l[2] != e || c[2] != 0 || c[1] + c[3] != l[3]) print $1 "ms layer " $3 " card " $2 }' <<< "$1" | head -3 | tr '\n' ';'
    }
    before=$failed
    frames="$(sample qs -c koompi ipc call sidebarRight open)"
    full="${card_seen#* }"; full="${full%x*}"
    off="$(off_frames "$frames")"
    [[ -z $off ]] || fail "open on $a: a frame where the card's top is off the bar or its right edge off the screen's: $off"
    widths="$(awk -F'|' '$3 != "" { split($2, c, /[ x]/); print c[2] }' <<< "$frames")"
    mids="$(awk -v f="$full" '$1 > 0 && $1 < f' <<< "$widths" | wc -l)"
    back="$(awk 'NR > 1 && $1 < p { print p "->" $1 } { p = $1 }' <<< "$widths" | head -3 | tr '\n' ' ')"
    (( mids >= 2 )) || fail "open on $a: only $mids samples with the card part way out; the slide was not seen ($(tr '\n' ' ' <<< "$widths"))"
    [[ -z $back ]] || fail "open on $a: the card went back while opening: $back"
    echo "INFO open on $a: $(wc -l <<< "$frames") samples, $mids of them part way out, widths $(tr '\n' ' ' <<< "$widths" | cut -c1-120)"
    frames="$(sample qs -c koompi ipc call sidebarRight close)"
    off="$(off_frames "$frames")"
    [[ -z $off ]] || fail "close on $a: a frame where the card's top is off the bar or its right edge off the screen's: $off"
    widths="$(awk -F'|' '$3 != "" { split($2, c, /[ x]/); print c[2] }' <<< "$frames")"
    grew="$(awk 'NR > 1 && $1 > p { print p "->" $1 } { p = $1 }' <<< "$widths" | head -3 | tr '\n' ' ')"
    [[ -z $grew ]] || fail "close on $a: the card came out again while closing: $grew"
    [[ -z "$(tail -1 <<< "$frames" | cut -d'|' -f3)" ]] || fail "close on $a: the layer is still there 700 ms later"
    call sidebarRight open; sleep 0.06; call sidebarRight close; sleep 0.05; call sidebarRight open
    opened_is true && sleep 0.9
    [[ "$(prop card)" == "$card_seen" ]] || fail "open, close and open again mid-slide on $a: the card settled at $(prop card), not $card_seen"
    call sidebarRight close; opened_is false; sleep 0.6
    (( failed == before )) && echo "PASS the slide on $a: every frame keeps the card's top on the bar's edge and its right edge on the screen's, it only grows opening and only shrinks closing, and a turn mid-slide settles where it should"

    # one surface hangs from the bar at a time
    before=$failed
    island() { prop state island; }
    call sidebarRight open; opened_is true && sleep 0.5
    click "$a" 700 900
    opened_is false || fail "a click outside the panel did not close it"
    sleep 0.4
    call sidebarRight open; opened_is true && sleep 0.5
    call island open
    opened_is false || fail "opening the island did not close the panel"
    sleep 0.5
    [[ "$(island)" == open ]] || fail "the island did not open over the panel (state '$(island)')"
    call sidebarRight open
    opened_is true || fail "the panel did not open with the island open"
    sleep 0.6
    [[ "$(island)" == rest ]] || fail "opening the panel left the island open (state '$(island)')"
    call launchpad open
    opened_is false || fail "opening the apps card did not close the panel"
    sleep 0.5
    [[ "$(prop opened launchpad)" == true ]] || fail "the apps card did not open over the panel"
    call sidebarRight open
    opened_is true || fail "the panel did not open with the apps card open"
    sleep 0.5
    [[ "$(prop opened launchpad)" == false ]] || fail "opening the panel left the apps card open"
    call sidebarRight close; opened_is false; sleep 0.5
    (( failed == before )) && echo "PASS a click outside closes the panel; the island and the apps card each close it, and it closes each of them"
    shell_lives_or_quit "after the closing cases"
fi

if [[ $part == pinned ]]; then
    focus "$a"
    start_shell
    shell_lives_or_quit "start"
    kitty --class panelside > /dev/null 2>&1 &
    clients+=($!)
    for _ in $(seq 1 50); do hyprctl -j clients | jq -e 'any(.[]; .class == "panelside")' > /dev/null && break; sleep 0.2; done
    sleep 0.5
    win_right() { hyprctl -j clients | jq -r '.[] | select(.class == "panelside") | .at[0] + .size[0]'; }
    free="$(win_right)"
    pin() {
        local now="{}"
        [[ -s $states ]] && now="$(cat "$states")"
        jq --argjson on "$1" '.sidebar.pinned = $on' <<< "$now" > "$states.tmp" && mv "$states.tmp" "$states"
    }
    before=$failed
    pin true
    for _ in $(seq 1 40); do [[ "$(prop pinned)" == true ]] && break; sleep 0.1; done
    [[ "$(prop pinned)" == true ]] || fail "the panel did not take the pin from its state file"
    opened_is true || fail "pinning the panel did not open it"
    sleep 1.2
    card_at "$a" "pinned on $a"
    card="$(prop card)"; w="${card#* }"; w="${w%x*}"
    ox="$(mon "$a" .x)"; ow="$(mon "$a" .width)"
    # the gap a tiled window keeps from the screen's edge with nothing reserved
    gap=$(( ox + ow - free ))
    reserved="$(mon "$a" '.reserved[2]')"
    [[ $reserved == "$w" ]] || fail "pinned: $a keeps $reserved px at its right for a card $w wide"
    edge="$(win_right)"
    (( gap > 0 && edge + gap == ox + ow - w )) || fail "pinned: the tiled window ends at x $edge; the card starts at $(( ox + ow - w )), and the gap a window keeps from the screen's edge is $gap"
    bar="$(layer_on "$a" bar)"
    [[ $bar == "$ox,$(mon "$a" .y) ${ow}x"* ]] || fail "pinned: the bar's layer is $bar, not the output's full width $ow from x $ox"
    grim -o "$a" "$HOME/pinned.png"
    # the bar's right end over the card: no step across the join, as unpinned
    echo "INFO pinned: reserved $reserved, the card $card, the window ends at $edge (it ended at $free unpinned), gaps_out $gap, the bar $bar"
    call island open; sleep 0.6
    [[ "$(prop opened)" == true ]] || fail "pinned: opening the island closed the panel"
    call island close; sleep 0.4
    call launchpad open; sleep 0.6
    [[ "$(prop opened)" == true ]] || fail "pinned: opening the apps card closed the panel"
    [[ "$(prop opened launchpad)" == true ]] || fail "pinned: the apps card did not open beside the panel"
    sleep 0.6
    pad="$(prop card launchpad)"; pad="${pad#* }"; pad="${pad%x*}"
    [[ $pad == "$w" ]] || fail "pinned: the apps card is $pad px wide and the panel $w; the two columns are not a pair"
    call launchpad close; sleep 0.4
    click "$a" 400 900; sleep 0.5
    [[ "$(prop opened)" == true ]] || fail "pinned: a click outside closed the panel"
    pin false
    for _ in $(seq 1 40); do [[ "$(prop pinned)" == false ]] && break; sleep 0.1; done
    sleep 0.8
    (( $(mon "$a" '.reserved[2]') == 0 )) || fail "unpinned again, $a still keeps $(mon "$a" '.reserved[2]') px at its right"
    [[ "$(win_right)" == "$free" ]] || fail "unpinned again, the tiled window ends at $(win_right), not the $free it had"
    call sidebarRight close; opened_is false
    [[ -n ${PANEL_SHOTS:-} ]] && { mkdir -p "$PANEL_SHOTS"; cp "$HOME/pinned.png" "$PANEL_SHOTS/"; }
    (( failed == before )) && echo "PASS pinned: the card's $w px are kept to $a's right edge and no more, a tiled window ends one gap ($gap) short of the card, the bar spans the output, the apps card beside it is as wide, and the island, the apps card and a click outside leave it open"
    shell_lives_or_quit "after the pin"
fi

if [[ $part == screens ]]; then
    focus "$a"
    start_shell
    shell_lives_or_quit "start"
    hyprctl output create headless HEADLESS-2 > /dev/null
    for _ in $(seq 1 30); do (( $(hyprctl -j monitors | jq length) >= 2 )) && break; sleep 0.2; done
    b=HEADLESS-2
    hyprctl eval "hl.monitor({ output = \"$b\", mode = \"1366x768\", position = \"auto\", scale = 1 })" > /dev/null 2>&1
    for _ in $(seq 1 30); do [[ "$(mon "$b" .width)" == 1366 ]] && break; sleep 0.2; done
    sleep 2
    before=$failed
    small=""
    if [[ "$(mon "$b" .width)x$(mon "$b" .height)" != 1366x768 ]]; then
        fail "the second output is $(mon "$b" .width)x$(mon "$b" .height), not 1366x768"
    else
        focus "$b"; sleep 0.5
        shortcut sidebarRightToggle
        if opened_is true; then
            card_at "$b" "the shortcut with the focus on $b at 1366x768"
            [[ "$(prop screen)" == "$b" ]] || fail "the shortcut with the focus on $b opened the panel on '$(prop screen)'"
            [[ -z "$(layer_on "$a")" ]] || fail "the panel asked for on $b has a layer on $a"
            small="$card_seen"
            call sidebarRight close; opened_is false; sleep 0.6
            focus "$a"; sleep 0.5
            shortcut sidebarRightToggle
            opened_is true || fail "the shortcut with the focus back on $a opened nothing"
            card_at "$a" "the shortcut with the focus back on $a"
            [[ "$(prop screen)" == "$a" ]] || fail "the shortcut with the focus on $a opened the panel on '$(prop screen)'"
            [[ -z "$(layer_on "$b")" ]] || fail "the panel's layer stayed on $b after it was asked for on $a"
            call sidebarRight close; opened_is false; sleep 0.6
        else
            fail "the shortcut with the focus on $b opened nothing"
        fi
    fi
    (( failed == before )) && echo "PASS on $b at 1366x768 the panel opens where the focus is, flush and inside the screen ($small, asking/given $(prop heights)), and on $a again after"
    shell_lives_or_quit "after the second output"

    # opened on one output, a fullscreen window on the other, 200 focus switches
    before=$failed
    focus "$b"; sleep 0.4
    kitty --class panelfull > /dev/null 2>&1 &
    clients+=($!)
    for _ in $(seq 1 50); do hyprctl -j clients | jq -e 'any(.[]; .class == "panelfull")' > /dev/null && break; sleep 0.2; done
    hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" })' > /dev/null
    for _ in $(seq 1 25); do hyprctl -j clients | jq -e 'any(.[]; .class == "panelfull" and .fullscreen > 0)' > /dev/null && break; sleep 0.2; done
    hyprctl -j clients | jq -e 'any(.[]; .class == "panelfull" and .fullscreen > 0)' > /dev/null || fail "no fullscreen window on $b"
    focus "$a"; sleep 0.4
    shortcut sidebarRightToggle
    opened_is true || fail "the shortcut on $a opened nothing before the switches"
    # focus going to the fullscreen window is focus leaving the panel, which dismisses it as a click away does; what
    # must hold is the shell, and the panel never turning up on the other output
    for i in $(seq 1 100); do
        focus "$b"; sleep 0.04
        focus "$a"; sleep 0.04
        (( i % 25 == 0 )) && {
            shell_lives "focus switch $(( i * 2 ))" || break
            [[ -z "$(layer_on "$b")" ]] || fail "focus switch $(( i * 2 )): a panel layer on $b, where nothing asked for it"
        }
    done
    if shell_lives "after 200 focus switches"; then
        [[ "$(prop screen)" == "$a" ]] || fail "after 200 switches the panel's screen is '$(prop screen)', not $a"
        echo "INFO after 200 switches the panel reads opened $(prop opened) on $(prop screen)"
        call sidebarRight close; opened_is false
        focus "$a"; sleep 0.3
        shortcut sidebarRightToggle
        if opened_is true; then card_at "$a" "the shortcut on $a after the switches"; else fail "after the switches the shortcut on $a opens nothing"; fi
        call sidebarRight close; opened_is false; sleep 0.5
        focus "$b"; sleep 0.4
        shortcut sidebarRightToggle
        if opened_is true; then
            card_at "$b" "over the fullscreen window on $b" "$(mon "$b" .y)" floating
        else
            fail "the shortcut over the fullscreen window on $b opened nothing"
        fi
        call sidebarRight close; opened_is false; sleep 0.4
        focus "$a"; sleep 0.3
        for i in $(seq 1 10); do focus "$b"; sleep 0.05; focus "$a"; sleep 0.05; done
        shell_lives "after the panel over the fullscreen window"
    fi
    (( failed == before )) && echo "PASS 200 focus switches past a fullscreen window on $b with the panel opened on $a: the shell alive, the panel never on $b, the shortcut opens it again after; over the fullscreen window it floats a gap in from the screen's corner"
fi

# the worst step across the join at row $2 in shot $1, down columns $3...: the change from the bar's last row to the
# card's first, less the largest change between neighbouring rows in the 9 rows above and the 9 below; "worst x:step/
# above/below ..."
join_excess() {
    local img=$1 join=$2 worst=-255 details="" x got
    shift 2
    for x in "$@"; do
        got="$(magick "$img" -crop "1x20+$x+$(( join - 10 ))" +repage -depth 8 txt:- | awk -F'[()]' 'NR > 1 { split($2, c, ","); r[NR-2] = c[1]; g[NR-2] = c[2]; b[NR-2] = c[3] }
            function d(i,  m, v) { m = r[i] - r[i+1]; if (m < 0) m = -m; v = g[i] - g[i+1]; if (v < 0) v = -v; if (v > m) m = v; v = b[i] - b[i+1]; if (v < 0) v = -v; if (v > m) m = v; return m }
            END { a = 0; for (i = 0; i < 9; i++) if (d(i) > a) a = d(i); u = 0; for (i = 10; i < 19; i++) if (d(i) > u) u = d(i); print d(9) - (a > u ? a : u), d(9) "/" a "/" u }')"
        (( ${got%% *} > worst )) && worst=${got%% *}
        details+=" $x:${got#* }"
    done
    echo "$worst$details"
}
# how far out the card shows in a shot taken while it slides: along ROW from the screen's right edge, the first column
# past 30 where three pixels running differ by more than 6 levels from the open card's shot, or WIDTH if none does
shown_width() {
    local mid=$1 open=$2 row=$3 width=$4 wide=$5
    paste -d' ' <(magick "$mid" -crop "${width}x1+$(( wide - width ))+$row" +repage -flop -depth 8 txt:- | awk -F'[(), :]+' 'NR > 1 { print $3, $4, $5 }') \
        <(magick "$open" -crop "${width}x1+$(( wide - width ))+$row" +repage -flop -depth 8 txt:- | awk -F'[(), :]+' 'NR > 1 { print $3, $4, $5 }') \
        | awk -v w="$width" '{ d = $1 - $4; if (d < 0) d = -d; e = $2 - $5; if (e < 0) e = -e; if (e > d) d = e; e = $3 - $6; if (e < 0) e = -e; if (e > d) d = e
              x = NR - 1; if (x >= 30 && d > 6) { if (++run == 3) { print x - 2; found = 1; exit } } else run = 0 }
              END { if (!found) print w }'
}
# the bar's hug corner under the card's top right, a square HUG on a side from the screen's right edge and the bar's
# edge (flopped, so x runs in from that edge): how far the pixels within a pixel and a half of the hug's arc stand off
# the mean of the rings 2.5 to 5 px either side, past how far those rings stand off it themselves (the blur's noise).
# Only where x < 10 or y < 10 into the card, clear of the panel's controls.
corner_excess() {
    local img=$1 join=$2 hug=$3 wide=$4
    magick "$img" -crop "${hug}x${hug}+$(( wide - hug ))+$join" +repage -flop -depth 8 txt:- | awk -F'[(), :]+' -v h="$hug" '
        NR > 1 {
            x = $1; y = $2; if (x >= 10 && y >= 10) next
            r = sqrt((h - x - 0.5) ^ 2 + (h - y - 0.5) ^ 2)
            if (r > h - 1.5 && r < h + 1.5) { n++; ar[n] = $3; ag[n] = $4; ab[n] = $5 }
            else if ((r > h + 2.5 && r < h + 5) || (r > h - 5.5 && r < h - 2.5)) { m++; nr[m] = $3; ng[m] = $4; nb[m] = $5; sr += $3; sg += $4; sb += $5 }
        }
        function off(r, g, b,  d, v) { d = r - sr / m; if (d < 0) d = -d; v = g - sg / m; if (v < 0) v = -v; if (v > d) d = v; v = b - sb / m; if (v < 0) v = -v; if (v > d) d = v; return d }
        END {
            if (!m || !n) { print "0 no-pixels"; exit }
            for (i = 1; i <= n; i++) if (off(ar[i], ag[i], ab[i]) > a) a = off(ar[i], ag[i], ab[i])
            for (i = 1; i <= m; i++) if (off(nr[i], ng[i], nb[i]) > u) u = off(nr[i], ng[i], nb[i])
            printf "%d %d/%d\n", a - u, a, u
        }'
}

if [[ $part == join ]]; then
    printf '#!/usr/bin/env bash\nexport DBUS_SYSTEM_BUS_ADDRESS=unix:path=%q\njq -c --unbuffered %q | %q\n' "$HOME/no-system-bus" \
        'if .cmd == "subscribe" then .services |= map(select(. == "hyprland")) else . end' "$PANEL_SHELLD" > "$HOME/stubs/koompi-shelld-real"
    chmod +x "$HOME/stubs/koompi-shelld-real"
    export KOOMPI_SHELLD="$HOME/stubs/koompi-shelld-real"
    size="$(mon "$a" '"\(.width)x\(.height)"')"
    wide="${size%x*}"
    magick -size "$size" xc:'#6a7080' "$HOME/flat.png"
    # the bar's strip and a hundred rows under it one way, the rest the other: the band under the card is not the bar's
    magick -size "$size" xc:'#d0d4dc' -fill '#1a1d24' -draw "rectangle 0,0 $(( wide - 1 )),139" "$HOME/dark-top.png"
    magick -size "$size" xc:'#20232a' -fill '#e4e6ea' -draw "rectangle 0,0 $(( wide - 1 )),139" "$HOME/light-top.png"
    focus "$a"
    start_shell
    shell_lives_or_quit "start with koompi-shelld"
    sleep 1
    before=$failed
    edge="$(bar_edge "$a")"
    for spec in "glass dark-top" "glass light-top" "glass flat" "solid dark-top" "solid light-top"; do
        bar="${spec%% *}" wall="$HOME/${spec#* }.png" name="${spec#* } $bar"
        shell_lives "the join, $name" || break
        jq --arg w "$wall" --argjson g "$([[ $bar == glass ]] && echo true || echo false)" \
            '.background.wallpaperPath = $w | .bar.smartTransparency = $g' "$HOME/.config/koompi/config.json" > "$HOME/config.tmp" \
            && mv "$HOME/config.tmp" "$HOME/.config/koompi/config.json"
        sleep 4
        call sidebarRight open
        opened_is true && sleep 1.2
        got="$(layer_on "$a")"
        [[ -n $got ]] || { fail "the join, $name: no panel layer on $a"; continue; }
        card="$(prop card)"
        [[ $card =~ ^-?[0-9]+,-?[0-9]+\ [0-9]+x[0-9]+$ ]] || { fail "the join, $name: the shell reports no card ('$card')"; call sidebarRight close; continue; }
        [[ "$(prop attached)" == true ]] || fail "the join, $name: the card is not joined to the bar"
        w="${card#* }"; w="${w%x*}"
        grim -o "$a" "$HOME/join-${spec// /-}.png"
        # part way: six shots back to back as soon as the shell says it has started back, and the first that caught
        # the card part way is the one read; how far out the card still is is read from the shot itself
        call sidebarRight close &
        closer=$!
        for _ in $(seq 1 60); do r="$(prop reveal)"; [[ -n $r && $r != 1 ]] && break; done
        for n in 1 2 3 4 5 6; do grim -t ppm -o "$a" "$HOME/burst-$n.ppm"; done
        wait "$closer"
        shown=0
        for n in 1 2 3 4 5 6; do
            shown="$(shown_width "$HOME/burst-$n.ppm" "$HOME/join-${spec// /-}.png" $(( edge + 4 )) "$w" "$wide")"
            (( shown > 120 && shown < w - 20 )) && break
        done
        magick "$HOME/burst-$n.ppm" "$HOME/join-mid-${spec// /-}.png"
        rm -f "$HOME"/burst-*.ppm
        # through the body, left of the bar's hug corner and right of the far fillet
        seam="$(join_excess "$HOME/join-${spec// /-}.png" "$edge" $(( wide - 40 )) $(( wide - w / 4 )) $(( wide - w / 2 )) $(( wide - w * 3 / 4 )) $(( wide - w + 30 )))"
        (( ${seam%% *} <= 2 )) || fail "the join, $name: a line between the bar and the panel, a step ${seam%% *} levels past the rows either side (column:step/above/below${seam#* })"
        echo "INFO the join, $name: open, worst ${seam%% *} past the rows either side (column:step/above/below${seam#* })"
        # the hug corner: Appearance.rounding.screenRounding, which is rounding.large, 23
        arc="$(corner_excess "$HOME/join-${spec// /-}.png" "$edge" 23 "$wide")"
        (( ${arc%% *} <= 4 )) || fail "the join, $name: a hairline where the card's top right meets the bar's hug corner, ${arc%% *} levels past the blur's noise (arc/rings ${arc#* })"
        echo "INFO the join, $name: the hug corner, ${arc%% *} past the noise (arc/rings ${arc#* })"
        # no wallpaper between the card and the screen's right edge: 60 px under the bar the screen's last column is as
        # the eight beside it, to within what those differ among themselves (the blur's grain) and 4 levels
        side="$(magick "$HOME/join-${spec// /-}.png" -crop "9x1+$(( wide - 9 ))+$(( edge + 60 ))" +repage -depth 8 txt:- | awk -F'[()]' 'NR > 1 { split($2, c, ","); n++; r[n] = c[1]; g[n] = c[2]; b[n] = c[3] }
            function off(i,  d, v) { d = r[i] - mr; if (d < 0) d = -d; v = g[i] - mg; if (v < 0) v = -v; if (v > d) d = v; v = b[i] - mb; if (v < 0) v = -v; if (v > d) d = v; return d }
            END { for (i = 1; i < n; i++) { mr += r[i] / (n - 1); mg += g[i] / (n - 1); mb += b[i] / (n - 1) }
                  for (i = 1; i < n; i++) if (off(i) > grain) grain = off(i)
                  printf "%d %d/%d\n", off(n) - grain, off(n), grain }')"
        (( ${side%% *} <= 4 )) || fail "the join, $name: the screen's last column stands ${side%% *} levels further off the card beside it than the card's own grain (last/grain ${side#* }); the card does not reach the edge"
        if (( shown > 120 && shown < w - 20 )); then
            seam="$(join_excess "$HOME/join-mid-${spec// /-}.png" "$edge" $(( wide - 40 )) $(( wide - shown / 4 )) $(( wide - shown / 2 )))"
            (( ${seam%% *} <= 2 )) || fail "the join, $name: part way out (${shown} px of $w), a line between the bar and the panel, a step ${seam%% *} (column:step/above/below${seam#* })"
            echo "INFO the join, $name: part way out at ${shown} px of $w, worst ${seam%% *} (column:step/above/below${seam#* })"
            arc="$(corner_excess "$HOME/join-mid-${spec// /-}.png" "$edge" 23 "$wide")"
            (( ${arc%% *} <= 4 )) || fail "the join, $name: part way out, a hairline along the hug corner's arc, ${arc%% *} levels past the noise (arc/rings ${arc#* })"
        else
            echo "INFO the join, $name: no shot of six on the way back caught the card part way (the last showed ${shown} px of $w)"
        fi
        opened_is false
        sleep 1
        mids=$(( ${mids:-0} + (shown > 120 && shown < w - 20 ? 1 : 0) ))
    done
    (( ${mids:-0} >= 1 )) || fail "the join: no shot of the five caught the card part way out, so the join was never read while it moves"
    # glass is the wallpaper through the bar: over the same split wallpaper the bar is not the solid one
    glass="$(magick "$HOME/join-glass-dark-top.png" -crop "1x1+$(( wide / 2 + 200 ))+30" -depth 8 txt:- 2> /dev/null | tail -1 | grep -o '#[0-9A-F]\{6\}')"
    solid="$(magick "$HOME/join-solid-dark-top.png" -crop "1x1+$(( wide / 2 + 200 ))+30" -depth 8 txt:- 2> /dev/null | tail -1 | grep -o '#[0-9A-F]\{6\}')"
    [[ -n $glass && $glass != "$solid" ]] || fail "the join: the glass bar is the solid one ($glass and $solid), the glass cases measured nothing"
    [[ -n ${PANEL_SHOTS:-} ]] && { mkdir -p "$PANEL_SHOTS"; cp "$HOME"/join-*.png "$PANEL_SHOTS/"; }
    (( failed == before )) && echo "PASS no line between the bar and the panel, open and part way out, nor along the hug corner's arc, and the card reaches the screen's edge: glass over a wallpaper split under the bar either way and flat, and solid over both splits"
fi

shell_lives "the end" || true
(( failed )) && { echo "shell log tail:"; grep -v qmlscanner "$HOME/qs.log" | tail -15; exit 1; }
echo "ok   right panel flush ($part)"
