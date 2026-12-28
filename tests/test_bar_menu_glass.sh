#!/usr/bin/env bash
# The menus that hang from the bar (the global menu, the window actions) are the bar's own surface
# grown down. The real GlobalMenu and GlobalMenuPopup run under a Hyprland nested in headless KWin
# (private bus, own HOME and runtime dir) with the repo's Hyprland config, below a fixture bar
# window that carries what Bar.qml's window does (barScheme, barGlass, barSurface, barWallpaper).
#   Glass: the menu is the bar's surface as the bar draws it, its text the bar's scheme, flipped too.
#   The bar turns tone under the open menu: the menu is the bar's strip and its text the bar's on
#   every frame, and the three land together on the bar's fade; Reduce Motion: within its step. The
#   fixture's bar builds its surface as BarContent does, on the scheme's one fade.
#   Selection: an island control's hover, the bar's light veil (hover) with the text unchanged, 4.5:1.
#   On screen: a white window sits under the menu, and the menu still shows the same pixels as the
#   bar, because the menu draws its glass from the wallpaper, as the bar does. A popup would show the window.
#   The join: in every shot, down columns through the menu, the step from the bar's last row to the
#   menu's first is no more than 2 levels past the largest step between neighbouring rows either
#   side: no line where they meet.
#   A band under the menu brighter than the bar's strip, a little (band) and far (split), dark and
#   light: the menu keeps the bar's surface, no tint of its own (which drew a line there), and its
#   fg and subtext keep 4.5:1 on the band's worst, because while it hangs the bar's tint has a floor
#   at what the band asks (BarFloor). The fixture's bar carries the floor as Bar.qml's window does.
#   The floor's rise as the menu opens over split and its fall as it closes: the bar's surface alone
#   moves, on its fade, inside the effects role (200 ms, 100 with Reduce Motion) and a frame; the
#   menu is the bar's surface on every frame and lands with it; closed, the bar's own tint again.
#   A solid bar, or one drawn with no background: the bar's solid colour.
#   Placement: flush under the title (over it, for a bar along the bottom), its body under the
#   title's start with a fillet either side, a submenu beside its entry, turned left at the screen's edge.
#   Keys: Down and Return activate the first entry.
#   BarTone: the strip is the top of the wallpaper (a crop honoured the fill's gravity, and cut the
#   middle), and the bands run top down.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

for tool in Hyprland hyprctl kwin_wayland qs dbus-run-session jq magick grim wtype; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, the bar's menus not drawn"; exit 0; }
done

# the fixture bar stands in for Bar.qml's window: it has to carry the same names
for name in barScheme barGlass barSurface barSurfaceTarget barWallpaper barFloor; do
    grep -q "readonly property [a-zA-Z]* $name: barContent\." "$SHELL_ROOT/modules/koompi/bar/Bar.qml" \
        || fail "Bar.qml's window no longer carries $name, which the bar's menus read"
done

WORK="$(mktemp -d)" || { fail "mktemp -d failed"; exit 1; }
RUN="$WORK/no-session-yet"
HOME_DIR="$WORK/home"
session_pids() {
    grep -lzxF "XDG_RUNTIME_DIR=$RUN" /proc/[0-9]*/environ 2> /dev/null | sed -e 's|^/proc/||' -e 's|/environ$||'
}
reap_session() {
    local pids pid
    for _ in 1 2 3 4 5 6 7 8 9 10; do
        mapfile -t pids < <(session_pids)
        (( ${#pids[@]} )) || return 0
        sleep 0.5
    done
    for pid in "${pids[@]}"; do
        fail "LEAK: pid $pid ($(cat "/proc/$pid/comm" 2> /dev/null)) outlived the nested session"
    done
    kill -KILL "${pids[@]}" 2> /dev/null
}
# MENU_SHOTS=<dir> keeps the screenshots and the shell's log
keep_shots() {
    [[ -n ${MENU_SHOTS:-} ]] || return 0
    mkdir -p "$MENU_SHOTS" && cp -- "$WORK"/*.png "$WORK/qs.log" "$MENU_SHOTS/" 2> /dev/null || true
}
trap 'reap_session; keep_shots; if (( failed )); then echo "kept $WORK" >&2; else rm -rf "$WORK" "$RUN"; fi' EXIT

mkdir -p "$WORK/shell" "$WORK/bin" "$HOME_DIR/.config/hypr/hyprland" "$HOME_DIR/.config/koompi" \
    "$HOME_DIR/.local/state/quickshell/user" "$HOME_DIR/.local/bin" "$HOME_DIR/.cache"
for entry in "$SHELL_ROOT"/*; do
    ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"
done
# the repo's own Hyprland config, for its blur and layer rules; nothing started at login
hypr_src="$REPO_ROOT/dots/.config/hypr"
for entry in "$hypr_src"/*; do
    name=$(basename -- "$entry")
    [[ $name == hyprland || $name == hyprland.lua || $name == custom ]] && continue
    ln -s "$entry" "$HOME_DIR/.config/hypr/$name"
done
cp -r -- "$hypr_src/hyprland/." "$HOME_DIR/.config/hypr/hyprland/"
echo '-- nothing at login' > "$HOME_DIR/.config/hypr/hyprland/execs.lua"
grep -v 'custom\.' "$hypr_src/hyprland.lua" > "$HOME_DIR/.config/hypr/hyprland.lua"
cat >> "$HOME_DIR/.config/hypr/hyprland.lua" <<'LUA'
hl.monitor({ output = "WAYLAND-1", mode = "1280x800", position = "auto", scale = 1 })
hl.config({ misc = { disable_watchdog_warning = true }, ecosystem = { no_update_news = true, no_donation_nag = true } })
LUA
echo greeted > "$HOME_DIR/.local/state/quickshell/user/first_run.txt"
echo '{"windows": {"workspaceHelp": false}, "language": {"ui": "en_US"}}' > "$HOME_DIR/.config/koompi/config.json"
printf '#!/usr/bin/env bash\nexec cat > /dev/null\n' > "$WORK/bin/koompi-shelld"
# the menu daemon writes down what the shell sends it
printf '#!/usr/bin/env bash\nexec cat >> %q\n' "$WORK/daemon.log" > "$HOME_DIR/.local/bin/koompi-global-menu-daemon"
chmod +x "$WORK/bin/koompi-shelld" "$HOME_DIR/.local/bin/koompi-global-menu-daemon"

# 16:10, as the screen: a flat gray; and two with the strip under the bar and the first band under
# it (120 rows on screen, past the blur's reach at the join) one gray, brighter below: a little,
# where the bar's tint still carries the menu's text, and far
magick -size 640x400 xc:'#404040' "$WORK/flat.png"
magick -size 640x400 xc:'#a8a8a8' -fill '#888888' -draw 'rectangle 0,0 639,59' "$WORK/band.png"
magick -size 640x400 xc:'#e8e8e8' -fill '#585858' -draw 'rectangle 0,0 639,59' "$WORK/split.png"
magick -size 480x300 gradient:black-white "$WORK/ramp.png"

cat > "$WORK/shell/menu_glass_probe.qml" <<'QML'
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.koompi.bar

ShellRoot {
    id: probe
    property int failures: 0
    property int waited: 0
    readonly property string work: Quickshell.env("WORK")
    property string wall: probe.work + "/flat.png"
    property var glass: null
    property bool flipped: false
    property bool showBackground: true
    property real menuX: 200
    readonly property var chain: globalMenu.popupWindows
    // the worst of a band for the bar's text: its brightest under light text, its darkest under dark
    function worst(tiles) {
        return host.barScheme.lightText ? Math.max(...tiles.map(t => Math.min(1, t.mean + t.sd))) : Math.min(...tiles.map(t => Math.max(0, t.mean - t.sd)));
    }
    // palette.json's light set, onto the theme as MaterialThemeLoader puts colors.json there
    function light() {
        const set = JSON.parse(Quickshell.env("PROBE_PALETTE")).light;
        const m = Appearance.m3colors;
        m.darkmode = false;
        for (const key in set) {
            const name = "m3" + key.replace(/_([a-z])/g, (_, ch) => ch.toUpperCase());
            if (m[name] !== undefined) m[name] = set[key];
        }
    }

    function verdict(ok, text) {
        console.log((ok ? "PASS " : "FAIL ") + text);
        if (!ok)
            probe.failures++;
    }
    function later(ms, fn) {
        const t = Qt.createQmlObject("import QtQuick; Timer { repeat: false }", probe);
        t.interval = ms;
        t.triggered.connect(() => { t.destroy(); fn(); });
        t.start();
    }
    function run(argv, done) {
        const p = Qt.createQmlObject("import Quickshell.Io; Process {}", probe);
        p.command = argv;
        p.exited.connect(() => { p.destroy(); done(); });
        p.running = true;
    }
    function same(a, b) {
        return Math.abs(a.r - b.r) < 0.002 && Math.abs(a.g - b.g) < 0.002 && Math.abs(a.b - b.b) < 0.002 && Math.abs(a.a - b.a) < 0.002;
    }
    function find(obj, name) {
        if (!obj)
            return null;
        if (obj.objectName === name)
            return obj;
        for (const kid of obj.children ?? []) {
            const hit = probe.find(kid, name);
            if (hit)
                return hit;
        }
        return null;
    }
    function over(c, under) {
        return Qt.rgba(c.a * c.r + (1 - c.a) * under.r, c.a * c.g + (1 - c.a) * under.g, c.a * c.b + (1 - c.a) * under.b, 1);
    }
    // the first entry selected: the bar's light veil under it, its text kept, over the band's worst wallpaper
    function selection(tag, top, then) {
        top.highlight = 0;
        probe.later(150, () => {
            const s = host.barScheme, entry = top.entryItemAt(0), plate = probe.find(entry, "globalMenuSelection");
            const tiles = BarTone.under(probe.wall, top.placedY / 800, (top.placedY + top.implicitHeight) / 800);
            const w = s.lightText ? Math.max(...tiles.map(t => Math.min(1, t.mean + t.sd))) : Math.min(...tiles.map(t => Math.max(0, t.mean - t.sd)));
            const back = plate ? probe.over(plate.color, probe.over(top.surface, Qt.rgba(w, w, w, 1))) : Qt.rgba(0, 0, 0, 1);
            probe.verdict(!!plate && plate.visible && probe.same(plate.color, s.hover),
                tag + ": a selected entry sits on the bar's light veil, as an island control's hover: " + (plate ? plate.color : "no plate"));
            const ratio = s.contrast(entry.foregroundColor, back);
            probe.verdict(probe.same(entry.foregroundColor, s.fg) && ratio >= 4.5, tag + ": its text stays the bar's, " + ratio.toFixed(2) + ":1 on the selection");
            probe.run(["grim", probe.work + "/select-" + tag + ".png"], () => {
                top.highlight = -1;
                then();
            });
        });
    }
    // the columns through the join of the menu and the bar in a shot, for the shell to measure: inside the menu,
    // clear of its edges and of the title it hangs from
    function join(shot, top) {
        const xs = [0.45, 0.65, 0.85].map(f => Math.round(top.placedX + f * top.implicitWidth));
        console.log("JOIN " + shot + " " + top.placedY + " " + xs.join(" "));
    }
    function shoot(shot, top, then) {
        probe.run(["grim", probe.work + "/" + shot + ".png"], () => {
            probe.join(shot, top);
            then();
        });
    }
    function open(index, then) {
        globalMenu.closeMenu();
        probe.later(200, () => {
            globalMenu.switchTopLevel(index);
            probe.later(700, then);
        });
    }
    // a title button, out of the menu's row of them
    function title(index) {
        for (const child of globalMenu.children[0].children) {
            if (child.label === GlobalMenuService.menuItems[index].label)
                return child;
        }
        return null;
    }

    // A: glass in the theme's own tone
    function ownGlass() {
        probe.glass = { "flipped": false, "tint": host.barScheme.tintOver(BarTone.tones[probe.wall], 0.3) };
        probe.open(0, () => {
            const top = probe.chain[0];
            probe.verdict(!!top, "glass: the menu opens");
            if (!top)
                return probe.finish();
            probe.verdict(probe.same(top.surface, host.barSurface), "glass: the menu is the bar's surface, " + top.surface + " and the bar " + host.barSurface);
            const entry = top.entryItemAt(0);
            probe.verdict(probe.same(entry.foregroundColor, host.barScheme.fg), "glass: an entry's text is the bar's: " + entry.foregroundColor);
            const anchor = probe.title(0).mapToItem(null, 0, 0);
            probe.verdict(top.placedX === Math.round(anchor.x - top.fillet) && top.placedY === 40,
                "placement: flush under its title, a fillet to its left, at " + top.placedX + "," + top.placedY + " (title at " + anchor.x + ")");
            const mx = top.placedX + 110, my = top.placedY + 42;
            probe.run(["sh", "-c", "hyprctl -j layers > \"$WORK/layers.json\"; hyprctl -j clients > \"$WORK/clients.json\"; grim \"$WORK/own.png\""], () => {
                console.log("PATCH own " + mx + " " + my);
                probe.join("own", top);
                probe.selection("glass", top, () => probe.toneFade(false, () => probe.toneFade(true, probe.flippedGlass)));
            });
        });
    }

    // A2: the bar turns tone under the open menu: the menu is the bar's strip as drawn on every frame and its text the
    // bar's, all on the bar's one fade, landing together; Reduce Motion: within its step
    property var frames: []
    property var sample: null
    property var sampled: null
    property real t0: 0
    FrameAnimation {
        id: sampler
        running: false
        onTriggered: {
            probe.frames.push(Object.assign({ "t": Date.now() - probe.t0 }, probe.sample()));
            if (Date.now() - probe.t0 > 500) {
                sampler.running = false;
                probe.sampled(probe.frames);
            }
        }
    }
    // the first frame a value is at its end and stays there
    function landing(frames, key, end) {
        return frames.findIndex((f, i) => frames.slice(i).every(g => g[key] === end));
    }
    // its length in frames, from the frame before it first moves to the frame it lands, at the median frame's length
    function motion(frames, key) {
        const start = frames[0][key], end = frames[frames.length - 1][key];
        const from = Math.max(0, frames.findIndex(f => f[key] !== start) - 1), land = probe.landing(frames, key, end);
        const gaps = frames.slice(1).map((f, i) => f.t - frames[i].t).sort((a, b) => a - b);
        const frame = gaps[Math.floor(gaps.length / 2)];
        const count = land < 0 ? Infinity : land - from;
        return { "count": count, "frame": frame, "ms": count * frame, "land": land };
    }
    function toneFade(reduce, then) {
        Config.options.appearance.reduceMotion = reduce;
        const flip = !probe.flipped;
        probe.open(0, () => {
            const top = probe.chain[0], entry = top.entryItemAt(0);
            probe.frames = [];
            probe.sample = () => {
                const bar = host.barSurface, menu = top.surface, text = entry.foregroundColor;
                return { "bar": bar.toString(), "menu": menu.toString(), "text": text.toString(),
                    "flush": probe.same(menu, bar), "ink": probe.same(text, host.barScheme.fg) };
            };
            probe.sampled = frames => {
                const tag = "tone " + (flip ? "flipped" : "back") + (reduce ? ", Reduce Motion: " : ": ");
                const limit = reduce ? 100 : Appearance.animation.elementMoveFast.duration;
                const bar = probe.motion(frames, "bar"), menu = probe.motion(frames, "menu"), text = probe.motion(frames, "text");
                probe.verdict(bar.count >= 2 && bar.ms <= limit + bar.frame, tag + "the bar's strip fades on its role, " + bar.count + " frames of " + bar.frame + " ms");
                probe.verdict(menu.count >= 2 && menu.ms <= limit + menu.frame, tag + "the menu fades with it, " + menu.count + " frames of " + menu.frame + " ms");
                const lands = [bar.land, menu.land, text.land];
                probe.verdict(Math.min(...lands) >= 0 && Math.max(...lands) - Math.min(...lands) <= 1,
                    tag + "the bar's strip, the menu and its text land together, on frames " + lands.join(", "));
                probe.verdict(frames.every(f => f.flush && f.ink), tag + "the menu is the bar's strip and its text the bar's on every frame (ms:strip/menu/text): "
                    + frames.map(f => f.t + ":" + f.bar + "/" + f.menu + "/" + f.text + (f.flush && f.ink ? "" : "!")).join(" "));
                Config.options.appearance.reduceMotion = false;
                then();
            };
            probe.t0 = Date.now();
            probe.flipped = flip;
            probe.glass = { "flipped": flip, "tint": host.barScheme.tintOver(BarTone.tones[probe.wall], 0.3) };
            sampler.running = true;
        });
    }

    // B: the other tone's glass, dark text on light glass in dark mode
    function flippedGlass() {
        probe.flipped = true;
        probe.glass = { "flipped": true, "tint": host.barScheme.tintOver(BarTone.tones[probe.wall], 0.3) };
        probe.open(0, () => {
            const top = probe.chain[0];
            probe.verdict(probe.same(top.surface, host.barSurface), "flipped: the menu is the bar's light glass, " + top.surface + " and the bar " + host.barSurface);
            probe.verdict(probe.same(top.entryItemAt(0).foregroundColor, host.barScheme.ink), "flipped: an entry's text is the bar's dark ink");
            probe.shoot("flipped", top, () => {
                console.log("PATCH flipped " + (top.placedX + 110) + " " + (top.placedY + 42));
                probe.selection("flipped", top, () => {
                    probe.flipped = false;
                    probe.brighterBand();
                });
            });
        });
    }

    // C: a band under the menu brighter than the bar's strip, a little and then far
    function band(shot, then) {
        const mode = Appearance.m3colors.darkmode ? "" : "light";
        probe.wall = probe.work + "/" + shot + ".png";
        probe.glass = { "flipped": false, "tint": host.barScheme.tintOver(BarTone.tones[probe.wall], 0.3) };
        probe.open(0, () => {
            const top = probe.chain[0], scheme = host.barScheme, tag = shot + (mode ? ", light" : ", dark");
            const tiles = BarTone.under(probe.wall, top.placedY / 800, (top.placedY + top.implicitHeight) / 800);
            const wall = probe.worst(tiles), strip = probe.worst(BarTone.tones[probe.wall]);
            if (!mode)
                probe.verdict(wall >= strip + 0.1, tag + ": the band under the menu is brighter than the bar's strip, " + wall.toFixed(2) + " to " + strip.toFixed(2));
            probe.verdict(probe.same(top.surface, host.barSurface), tag + ": the menu is the bar's surface at the bar's tint, no tint of its own: "
                + top.surface + " and the bar " + host.barSurface + " (a tint of its own was " + scheme.tintOver(tiles, probe.glass.tint).toFixed(2) + ")");
            const under = probe.over(top.surface, Qt.rgba(wall, wall, wall, 1));
            console.log("INFO " + tag + ": the bar's own tint " + probe.glass.tint.toFixed(2) + ", drawn at " + host.barSurface.a.toFixed(2) + " while the menu hangs");
            for (const token of ["fg", "subtext"])
                probe.verdict(scheme.contrast(scheme[token], under) >= 4.5, tag + ": its " + token + " keeps 4.5:1 on the band's worst, "
                    + scheme.contrast(scheme[token], under).toFixed(2) + ":1");
            probe.shoot(shot + mode, top, then);
        });
    }
    function brighterBand() {
        probe.band("band", () => probe.band("split", () => probe.floorFade(false, () => probe.floorFade(true, () => {
            probe.wall = probe.work + "/flat.png";
            probe.solid();
        }))));
    }

    // C2: over split, the floor rises as the menu opens and falls as it closes, on the bar's one fade
    function floorFade(reduce, then) {
        Config.options.appearance.reduceMotion = reduce;
        probe.wall = probe.work + "/split.png";
        probe.glass = { "flipped": false, "tint": host.barScheme.tintOver(BarTone.tones[probe.wall], 0.3) };
        globalMenu.closeMenu();
        const tag = "split, the floor" + (reduce ? ", Reduce Motion: " : ": "), limit = reduce ? 100 : Appearance.animation.elementMoveFast.duration;
        const own = probe.glass.tint;
        let top = null;
        probe.sample = () => {
            top = probe.chain[0] ?? null;
            return { "bar": host.barSurface.a.toFixed(4), "menu": top ? top.surface.a.toFixed(4) : "none", "flush": !top || probe.same(top.surface, host.barSurface) };
        };
        const judge = (what, frames, want) => {
            const bar = probe.motion(frames, "bar"), end = Number(frames[frames.length - 1].bar);
            probe.verdict(bar.count >= (reduce ? 1 : 2) && bar.ms <= limit + bar.frame && Math.abs(end - want) <= 1e-3,
                tag + what + ", the bar's surface " + Number(frames[0].bar).toFixed(2) + " to " + end.toFixed(2) + " (" + want.toFixed(2) + " wanted), "
                + bar.count + " frames of " + bar.frame + " ms");
            probe.verdict(frames.every(f => f.flush), tag + what + ", the menu is the bar's surface on every frame it is up");
            return bar;
        };
        probe.later(500, () => {
            probe.verdict(host.barFloor.hangers.length === 0 && Math.abs(host.barSurface.a - own) <= 1e-3,
                tag + "with nothing hanging the bar keeps its own tint, " + host.barSurface.a.toFixed(2) + " for " + own.toFixed(2));
            probe.frames = [];
            probe.sampled = frames => {
                const bar = judge("it rises as the menu opens", frames, host.barFloor.tint);
                const menu = probe.motion(frames.filter(f => f.menu !== "none"), "menu");
                probe.verdict(host.barFloor.tint > own && menu.land >= 0, tag + "the floor " + host.barFloor.tint.toFixed(2) + " over the bar's own "
                    + own.toFixed(2) + ", and the menu lands with the bar, on its frame " + menu.land);
                probe.frames = [];
                probe.sampled = frames => {
                    judge("it falls as the menu closes", frames, own);
                    Config.options.appearance.reduceMotion = false;
                    then();
                };
                probe.t0 = Date.now();
                globalMenu.closeMenu();
                sampler.running = true;
            };
            probe.t0 = Date.now();
            globalMenu.switchTopLevel(0);
            sampler.running = true;
        });
    }

    // D: a solid bar, then a bar drawn with no background
    function solid() {
        probe.glass = null;
        probe.open(0, () => {
            probe.verdict(probe.same(probe.chain[0].surface, Appearance.colors.colBarBackground), "solid: the menu is the solid bar's colour");
            probe.shoot("solid", probe.chain[0], () => {
                probe.showBackground = false;
                probe.later(100, () => {
                    probe.verdict(probe.same(probe.chain[0].surface, Appearance.colors.colBarBackground), "no background: the menu keeps the solid colour, not the bar's nothing");
                    probe.showBackground = true;
                    probe.submenus();
                });
            });
        });
    }

    // E: a submenu beside its entry, and turned left where the screen ends
    function submenus() {
        probe.glass = { "flipped": false, "tint": host.barScheme.tintOver(BarTone.tones[probe.wall], 0.3) };
        probe.open(0, () => {
            const top = probe.chain[0];
            top.highlight = 2;
            top.openHighlightedChild();
            probe.later(500, () => {
                const sub = probe.chain[1];
                const entry = top.entryItemAt(2);
                const at = entry.mapToItem(null, 0, 0);
                probe.verdict(!!sub && sub.placedX === Math.round(top.placedX + at.x + entry.width + 5) && sub.placedY === Math.round(top.placedY + at.y),
                    "submenu: beside its entry at " + sub?.placedX + "," + sub?.placedY);
                probe.verdict(!!sub && probe.same(sub.surface, top.surface), "submenu: the same glass as its parent over the same wallpaper");
                probe.menuX = host.width - 160;
                probe.open(0, () => {
                    const edge = probe.chain[0];
                    edge.highlight = 2;
                    edge.openHighlightedChild();
                    probe.later(500, () => {
                        const turned = probe.chain[1];
                        const e = edge.entryItemAt(2).mapToItem(null, 0, 0);
                        probe.verdict(!!turned && turned.placedX + turned.implicitWidth <= edge.placedX + e.x - 4 && turned.placedX >= 0,
                            "submenu: turned left of its entry at the screen's right edge, at " + turned?.placedX);
                        probe.verdict(edge.placedX + edge.implicitWidth <= host.width, "top level: kept on the screen at the right edge, at " + edge.placedX);
                        probe.menuX = 200;
                        probe.keys();
                    });
                });
            });
        });
    }

    // F: the keyboard reaches the chain through the layers
    function keys() {
        probe.open(0, () => {
            probe.verdict(globalMenu.menuOpen, "keys: the focus grab holds with the menu a layer");
            probe.run(["wtype", "-k", "Down", "-k", "Return"], () => {
                probe.later(400, () => {
                    probe.verdict(!globalMenu.menuOpen, "keys: Down and Return activate and close");
                    probe.bottomBar();
                });
            });
        });
    }

    // G: a bar along the bottom: the menu grows up from its title and ends on the bar's edge
    function bottomBar() {
        Config.options.bar.bottom = true;
        probe.later(300, () => probe.open(0, () => {
            const top = probe.chain[0];
            const barTop = top.screen.height - 40;
            probe.verdict(top.placedY + top.implicitHeight === barTop, "bottom bar: the menu ends flush on the bar's top edge, at " + (top.placedY + top.implicitHeight) + " for " + barTop);
            Config.options.bar.bottom = false;
            probe.lightBands();
        }));
    }

    // H: band and split again in light mode
    function lightBands() {
        probe.light();
        probe.later(400, () => probe.band("band", () => probe.band("split", probe.finish)));
    }

    function finish() {
        console.log("PROBE DONE " + probe.failures);
        Qt.quit();
    }

    // the wallpaper, under everything: what the glass the shell draws reads, as it reads Background.qml's
    PanelWindow {
        id: wallpaper
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "probe-wallpaper"
        exclusionMode: ExclusionMode.Ignore
        anchors { left: true; right: true; top: true; bottom: true }
        color: "black"
        Item {
            id: pan
            anchors.fill: parent
            Item {
                anchors.fill: parent
                Image {
                    id: picture
                    anchors.fill: parent
                    source: "file://" + probe.wall
                    fillMode: Image.Stretch
                }
            }
        }
        Component.onCompleted: GlassWallpaper.register(wallpaper.screen.name, { "glassPan": pan, "glassCells": [picture] })
    }

    // a white window under the menu
    FloatingWindow {
        title: "probe window"
        color: "white"
        implicitWidth: 1100
        implicitHeight: 700
    }

    PanelWindow {
        id: host
        WlrLayershell.namespace: "quickshell:bar"
        WlrLayershell.keyboardFocus: globalMenu.menuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        anchors { left: true; right: true; top: !Config.options.bar.bottom; bottom: Config.options.bar.bottom }
        exclusiveZone: 40
        implicitHeight: 63
        color: "transparent"
        // the bar's surface is at the window's top edge, or its bottom one for a bar along the bottom
        readonly property real surfaceY: Config.options.bar.bottom ? host.height - 40 : 0
        // built as BarContent builds them: the surface drawn moves on the scheme's one fade with its colours, and
        // barSurfaceTarget is where it goes
        readonly property BarScheme barScheme: BarScheme {
            flipped: probe.flipped
            animated: true
            surfaceTarget: host.barSurfaceTarget
        }
        readonly property var barGlass: probe.glass
        readonly property color barSurface: host.barScheme.surface
        readonly property color barSurfaceTarget: !probe.showBackground ? "transparent"
            : probe.glass ? ColorUtils.applyAlpha(host.barScheme.glass, host.barFloor.tint) : Appearance.colors.colBarBackground
        readonly property string barWallpaper: probe.wall
        readonly property BarFloor barFloor: BarFloor {
            scheme: host.barScheme
            wallpaper: probe.wall
            screenHeight: 800
            own: probe.glass?.tint ?? 0
        }

        // the bar's glass, drawn as Bar.qml draws it
        Rectangle {
            id: barCut
            y: host.surfaceY
            width: parent.width
            height: 40
            visible: false
        }
        BarGlass {
            y: host.surfaceY
            width: parent.width
            height: 40
            mask: barCut
            tint: host.barSurface
            at: Qt.point(0, (Config.options.bar.bottom ? (host.screen?.height ?? 0) - host.height : 0) + host.surfaceY)
        }
        GlobalMenu {
            id: globalMenu
            x: probe.menuX
            y: host.surfaceY
            height: 40
        }
    }

    Timer {
        interval: 100
        repeat: true
        running: true
        onTriggered: {
            probe.waited++;
            if (probe.waited > 400) {
                console.log("FAIL setup: the wallpaper was never measured");
                probe.finish();
            }
            if (probe.waited === 1) {
                BarTone.measure(probe.work + "/flat.png");
                BarTone.measure(probe.work + "/band.png");
                BarTone.measure(probe.work + "/split.png");
                BarTone.measure(probe.work + "/ramp.png");
                GlobalMenuService.menuItems = [
                    { "id": 1, "label": "File", "enabled": true, "items": [
                        { "id": 11, "label": "New", "enabled": true },
                        { "id": 12, "label": "Open", "enabled": true },
                        { "id": 13, "label": "Recent", "enabled": true, "items": [
                            { "id": 131, "label": "notes.txt", "enabled": true },
                            { "id": 132, "label": "plan.md", "enabled": true }] },
                        { "id": 14, "sep": true },
                        { "id": 15, "label": "Quit", "enabled": true, "shortcut": "Ctrl+Q" }] },
                    { "id": 2, "label": "Edit", "enabled": true, "items": [{ "id": 21, "label": "Copy", "enabled": true }] }];
            }
            const ramp = BarTone.tones[probe.work + "/ramp.png"];
            if (!Config.ready || BarTone.tones[probe.work + "/flat.png"] === undefined || BarTone.tones[probe.work + "/band.png"] === undefined
                || BarTone.tones[probe.work + "/split.png"] === undefined || ramp === undefined)
                return;
            running = false;
            // the menus find the bar here, as they find Bar.qml's window
            BarSurface.register((host.screen ?? Quickshell.screens[0]).name, host);
            const rows = BarTone.bands[probe.work + "/ramp.png"];
            probe.verdict(!!ramp && ramp.every(t => t.mean < 0.05), "BarTone: the strip is the top of a black-to-white ramp: " + (ramp ? ramp[0].mean.toFixed(3) : "unread"));
            probe.verdict(!!rows && rows.length === 10 && rows[0][0].mean < rows[9][0].mean && rows[9][0].mean > 0.9, "BarTone: ten bands, top down");
            probe.ownGlass();
        }
    }
}
QML

cat > "$WORK/inner.sh" <<'SH'
#!/usr/bin/env bash
set -uo pipefail
source "$REPO_ROOT/tests/nested-hyprland.sh"

cleanup() { nested_hyprland_stop "$hypr_pid" "$HYPRLAND_INSTANCE_SIGNATURE"; }
if nested_hyprland_start "$HOME/.config/hypr/hyprland.lua" "$WORK/hyprland.log"; then
    trap cleanup EXIT
    size="$(nested_hyprland_is_size 1280x800)" || { echo "$size" > "$WORK/monitor"; exit 1; }
    echo ready > "$WORK/monitor"
    cd "$WORK/shell" || exit 1
    QT_QPA_PLATFORM=wayland timeout 150 qs -p menu_glass_probe.qml > "$WORK/qs.log" 2>&1
else
    echo missing > "$WORK/monitor"
fi
SH
chmod +x "$WORK/inner.sh"

palette="$(jq -c . "$SHELL_ROOT/scripts/colors/palette.json")"
run_session() {
    RUN="$(mktemp -d /tmp/hr.XXXXXX)"
    chmod 700 "$RUN"
    rm -f "$WORK/monitor" "$WORK/qs.log"
    env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY -u QT_QPA_PLATFORM WORK="$WORK" REPO_ROOT="$REPO_ROOT" PROBE_PALETTE="$palette" \
        HOME="$HOME_DIR" XDG_RUNTIME_DIR="$RUN" XDG_CONFIG_HOME="$HOME_DIR/.config" \
        XDG_STATE_HOME="$HOME_DIR/.local/state" XDG_CACHE_HOME="$HOME_DIR/.cache" \
        PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" \
        timeout 250 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1480 --height 1000 \
            --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1
    reap_session
    rm -rf "$RUN"
}

for attempt in 1 2 3; do
    run_session
    [[ "$(cat "$WORK/monitor" 2> /dev/null)" == ready ]] && break
    grep -s ', not ' "$WORK/monitor" >&2 && { fail "setup: a session of another size than the test asks for"; exit 1; }
    echo "attempt $attempt: KWin gave the nested Hyprland no output, starting the session again" >&2
done
[[ "$(cat "$WORK/monitor" 2> /dev/null)" == ready ]] || { fail "setup: the nested Hyprland never got an output from KWin, so nothing can be drawn"; exit 1; }

out="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log")"
grep -E '^ DEBUG qml: (PASS|FAIL|INFO|PROBE)' <<< "$out" | sed 's/^ DEBUG qml: //'
if ! grep -q '^ DEBUG qml: PROBE DONE' <<< "$out" || grep -q '^ DEBUG qml: FAIL' <<< "$out"; then
    echo "--- probe output ---" >&2
    grep -vE "qmlscanner|GlobalShortcut|global_shortcuts|MESA|^\s*$" <<< "$out" | tail -40 >&2
    fail "the bar menu probe did not pass"
fi
if grep -qE 'Binding loop|TypeError|ReferenceError|Cannot assign' <<< "$out"; then
    grep -E 'Binding loop|TypeError|ReferenceError|Cannot assign' <<< "$out" >&2
    fail "a QML error while the menus ran"
fi

# the menu is a layer of its own, not a popup of the bar's
jq -e '.. | objects | select(.namespace? == "quickshell:barMenu")' "$WORK/layers.json" > /dev/null 2>&1 \
    || fail "the menu is not the quickshell:barMenu layer: $(jq -c '[.. | objects | .namespace? // empty]' "$WORK/layers.json" 2> /dev/null)"

# the pixels: a patch of the bar against a patch of the menu that has the white window under it
mean() { magick "$1" -crop "$4x$5+$2+$3" +repage -format '%[fx:round(mean.r*255)] %[fx:round(mean.g*255)] %[fx:round(mean.b*255)]' info:; }
while read -r _ shot mx my; do
    png="$WORK/$shot.png"
    [[ -f $png ]] || { fail "pixels: no $shot screenshot"; continue; }
    read -r br bg bb <<< "$(mean "$png" 1000 8 60 20)"
    read -r mr mg mb <<< "$(mean "$png" "$mx" "$my" 30 12)"
    if [[ $shot == own ]]; then
        jq -e --argjson x "$mx" --argjson y "$my" '[.[] | select(.title == "probe window")
            | select(.at[0] <= $x and .at[1] <= $y and .at[0] + .size[0] >= $x + 30 and .at[1] + .size[1] >= $y + 12)] | length > 0' \
            "$WORK/clients.json" > /dev/null 2>&1 \
            || fail "pixels: the probe window is not under the menu's patch: $(jq -c '[.[] | {title, at, size}]' "$WORK/clients.json" 2> /dev/null)"
        read -r wr _ _ <<< "$(mean "$png" 900 400 40 40)"
        (( wr >= 240 )) || fail "pixels: the window under the menu is not white ($wr)"
    fi
    for pair in "$br $mr" "$bg $mg" "$bb $mb"; do
        read -r b m <<< "$pair"
        (( b - m <= 3 && m - b <= 3 )) || { fail "pixels ($shot): the menu ($mr,$mg,$mb) is not the bar's glass ($br,$bg,$bb)"; break; }
    done
    echo "pixels ($shot): bar $br,$bg,$bb  menu $mr,$mg,$mb"
done < <(grep -oE 'PATCH [a-z]+ [0-9]+ [0-9]+' <<< "$out")

# the join: down each column, the step from the bar's last row to the menu's first, less the largest step between
# neighbouring rows in the 9 rows above and the 9 below (the blur's noise); over 2 levels is a line. "worst x:step/above/below ..."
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
joins=0
while read -r _ shot y xs; do
    png="$WORK/$shot.png"
    [[ -f $png ]] || { fail "the join: no $shot screenshot"; continue; }
    # shellcheck disable=SC2086
    seam="$(join_excess "$png" "$y" $xs)"
    (( ${seam%% *} <= 2 )) || fail "the join ($shot): a line where the menu meets the bar, a step ${seam%% *} levels past the rows either side (column:step/above/below${seam#* })"
    echo "the join ($shot): worst ${seam%% *} past the rows either side (column:step/above/below${seam#* })"
    joins=$(( joins + 1 ))
done < <(grep -oE 'JOIN [a-z]+ [0-9]+( [0-9]+)+' <<< "$out")
(( joins == 7 )) || fail "the join: measured in $joins shots, not the seven (own, flipped, band, split, solid, and band and split in light)"

grep -q '^activate 11 ' "$WORK/daemon.log" 2> /dev/null || fail "keys: the daemon was not asked to activate the first entry: $(tr '\n' '|' < "$WORK/daemon.log" 2> /dev/null)"

(( failed )) && exit 1
echo "ok   bar menus: the bar's own surface, own tone or flipped, and the same on screen over a white window; the bar's surface over a brighter band too, its fg and subtext 4.5:1 over a little and far brighter, dark and light, on the bar's floor, which rises with the menu and falls after it inside the effects role; no line where the menu meets the bar, glass and solid; solid under a solid bar; flush under the title, submenus beside and turned at the edge; keys through the layers; BarTone reads the top strip"
