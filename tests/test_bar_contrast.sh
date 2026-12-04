#!/usr/bin/env bash
# J22 (audit B3): every text and glyph colour the bar draws reaches 4.5:1 (WCAG AA)
# against the bar composited over the worst wallpaper pixel: white under the dark
# bar, black under the light one. The colours are read out of the bar's own QML
# (every colOn*, colSubtext and colBar* a `color:` line names), then
# the real Appearance singleton is loaded in dark and in light and each one is
# measured. Both palettes are the shipped one, scripts/colors/palette.json, set
# key by key onto the theme: the colours are fixed, so that is every scheme a user can have.
# The glass bar (BarScheme.tintOver) is measured too: over a dark, a bright and a busy
# wallpaper, in both tones, at whatever tint it settles on. So are the accent and error
# pairs, on the glass in both tones (the light primary is the palette's darker KOOMPI green).
# On the solid bar, its graphics in the scheme's error and accent reach 3:1 (WCAG 1.4.11), and
# the text on an open panel's button, the bar's veil (elementActive), 4.5:1.
# bar.showBackground false is the user's explicit choice and is exempt.
# Headless qs in a virtual KWin, on a private bus with its own HOME and runtime dir.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

for tool in qs kwin_wayland dbus-run-session jq; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed"; exit 0; }
done

files=("$SHELL_ROOT"/modules/koompi/bar/{ActiveWindow,BarContent,BarPanelButton,BatteryIndicator,ClockWidget,HyprlandXkbIndicator,ModeIndicators,NotificationUnreadCount,UpdateBadge}.qml
       "$SHELL_ROOT"/modules/koompi/verticalBar/{VerticalBarContent,VerticalClockWidget,BatteryIndicator}.qml)
tokens="$(grep -hE '^[[:space:]]*(property color )?(icon)?[cC]olor:|^[[:space:]]*property color colText:' "${files[@]}" \
    | grep -oE 'Appearance\.colors\.(colOn[A-Za-z0-9]*|colSubtext|colBar(Subtext|TextInactive))' | sed 's/Appearance\.colors\.//' | sort -u | tr '\n' ' ')"
# the widgets draw through BarScheme (the glass bar); its unflipped colours are theme tokens too.
# colOnPrimary and colOnError are drawn on the accent and the error, not on the bar: pairs() below
tokens="$tokens $(grep -oE 'Appearance\.colors\.(colOn[A-Za-z0-9]*|colSubtext|colBar(Subtext|TextInactive))' "$SHELL_ROOT/modules/koompi/bar/BarScheme.qml" \
    | grep -vE '\.colOn(Primary|Error)$' | sed 's/Appearance\.colors\.//' | sort -u | tr '\n' ' ')"
tokens="$(tr ' ' '\n' <<< "$tokens" | sort -u | tr '\n' ' ')"
[[ -n "$tokens" ]] || { fail "found no bar text colours in the bar QML; the scan broke"; exit 1; }
echo "bar text colours: $tokens"

WORK="$(mktemp -d)" || { fail "mktemp -d failed"; exit 1; }
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/shell" "$WORK/xdg/config" "$WORK/xdg/state" "$WORK/xdg/cache" "$WORK/xdg/data" "$WORK/home" "$WORK/rt"
chmod 700 "$WORK/rt"
for entry in "$SHELL_ROOT"/*; do
    ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"
done

cat > "$WORK/shell/contrast_probe.qml" <<'QML'
import Quickshell
import QtQuick
import qs
import qs.modules.common
import qs.modules.koompi.bar

ShellRoot {
    id: probe
    property var tokens: Quickshell.env("PROBE_TOKENS").trim().split(/\s+/)
    property int ticks: 0

    function lin(c) { return c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4); }
    function lum(c) { return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b); }
    function ratio(a, b) {
        const x = lum(a), y = lum(b);
        return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05);
    }
    function over(bar, wall) {
        return Qt.rgba(bar.a * bar.r + (1 - bar.a) * wall, bar.a * bar.g + (1 - bar.a) * wall, bar.a * bar.b + (1 - bar.a) * wall, 1);
    }
    function report(mode, name, fg, bg) {
        const r = probe.ratio(fg, bg);
        console.log((r >= 4.5 ? "PASS " : "FAIL ") + mode + " " + name + " " + r.toFixed(2) + ":1 on " + bg.toString());
    }
    function graphic(mode, name, fg, bg) {
        const r = probe.ratio(fg, bg);
        console.log((r >= 3 ? "PASS " : "FAIL ") + mode + " " + name + " " + r.toFixed(2) + ":1 (a graphic, 3:1) on " + bg.toString());
    }
    function layer(c, under) {
        return Qt.rgba(c.a * c.r + (1 - c.a) * under.r, c.a * c.g + (1 - c.a) * under.g, c.a * c.b + (1 - c.a) * under.b, 1);
    }
    function measure(mode) {
        const c = Appearance.colors;
        const bg = probe.over(c.colBarBackground, Appearance.m3colors.darkmode ? 1 : 0);
        for (const name of probe.tokens) probe.report(mode, name, c[name], bg);
        probe.graphic(mode, "error (a resource's warning, low battery, recording)", ownScheme.error, bg);
        probe.graphic(mode, "accent (a running pomodoro, the assistant's news)", ownScheme.accent, bg);
        probe.report(mode, "fg on elementActive (an open panel's button)", ownScheme.fg, probe.layer(ownScheme.elementActive, bg));
    }
    BarScheme { id: ownScheme }
    BarScheme { id: otherScheme; flipped: true }
    // The glass bar: whatever tint a scheme settles on over a wallpaper, every text colour of
    // that scheme reaches 4.5:1 over the blurred wallpaper's worst (one spread past the mean).
    // A bright wallpaper in dark mode, or a dark one in light mode, takes the other tone's
    // glass at the floor - dark text on light glass, as the macOS menu bar turns.
    function glass(mode) {
        const column = (mean, sd) => [0, 1, 2, 3, 4, 5].map(() => ({ "mean": mean, "sd": sd }));
        const walls = { "dark": column(0.06, 0.04), "bright": column(0.9, 0.08), "busy": column(0.5, 0.25) };
        for (const scheme of [ownScheme, otherScheme]) {
            for (const name in walls) {
                const columns = walls[name];
                const tint = scheme.tintOver(columns, 0.3);
                const worst = scheme.lightText ? Math.min(1, columns[0].mean + columns[0].sd) : Math.max(0, columns[0].mean - columns[0].sd);
                const under = probe.over(Qt.rgba(scheme.glass.r, scheme.glass.g, scheme.glass.b, tint), worst);
                for (const token of ["fg", "subtext", "inactive"])
                    probe.report(mode + " glass" + (scheme.flipped ? " flipped" : "") + " on " + name + " at " + tint.toFixed(2), token, scheme[token], under);
            }
        }
        const easy = Appearance.m3colors.darkmode ? "bright" : "dark";
        const floor = otherScheme.tintOver(walls[easy], 0.3);
        console.log((floor === 0.3 ? "PASS " : "FAIL ") + mode + " the other tone's glass sits at the 0.3 floor on a " + easy + " wallpaper, at " + floor.toFixed(2));
    }
    // The accent and error pairs, in the bar's own tone and flipped: each on the glass, and the
    // text drawn on each on it.
    function pairs(mode) {
        for (const scheme of [ownScheme, otherScheme]) {
            const tag = mode + (scheme.flipped ? " flipped" : " own tone");
            probe.report(tag, "accent", scheme.accent, scheme.glass);
            probe.report(tag, "onAccent on accent", scheme.onAccent, scheme.accent);
            probe.report(tag, "error", scheme.error, scheme.glass);
            probe.report(tag, "onError on error", scheme.onError, scheme.error);
        }
    }
    // palette.json's set for a mode, onto the theme as MaterialThemeLoader puts colors.json there
    function palette(mode) {
        const set = JSON.parse(Quickshell.env("PROBE_PALETTE"))[mode];
        const m = Appearance.m3colors;
        m.darkmode = mode === "dark";
        for (const key in set) {
            const name = "m3" + key.replace(/_([a-z])/g, (_, ch) => ch.toUpperCase());
            if (m[name] !== undefined) m[name] = set[key];
        }
    }

    Timer {
        interval: 400; running: true; repeat: true
        onTriggered: {
            probe.ticks++;
            if (probe.ticks === 1) probe.palette("dark");
            if (probe.ticks === 3) { probe.measure("dark"); probe.glass("dark"); probe.pairs("dark"); }
            if (probe.ticks === 4) probe.palette("light");
            if (probe.ticks === 6) { probe.measure("light"); probe.glass("light"); probe.pairs("light"); console.log("PROBE DONE"); Qt.quit(); }
        }
    }
}
QML

printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/koompi-shelld"
chmod +x "$WORK/koompi-shelld"
cat > "$WORK/inner.sh" <<SH
#!/usr/bin/env bash
cd "$WORK/shell"
unset HYPRLAND_INSTANCE_SIGNATURE
timeout 40 qs -p "$WORK/shell/contrast_probe.qml" > "$WORK/qs.log" 2>&1
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY \
    PROBE_TOKENS="$tokens" PROBE_PALETTE="$(jq -c . "$SHELL_ROOT/scripts/colors/palette.json")" KOOMPI_SHELLD="$WORK/koompi-shelld" QT_QPA_PLATFORM=wayland HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/rt" XDG_DATA_HOME="$WORK/xdg/data" \
    XDG_CONFIG_HOME="$WORK/xdg/config" XDG_STATE_HOME="$WORK/xdg/state" XDG_CACHE_HOME="$WORK/xdg/cache" \
    timeout 90 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 800 --height 600 --no-lockscreen --no-global-shortcuts \
        --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1
out="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log")"
grep -E '^ DEBUG qml: (PASS|FAIL|PROBE)' <<< "$out" | sed 's/^ DEBUG qml: //'
if ! grep -q "PROBE DONE" <<< "$out" || grep -q '^ DEBUG qml: FAIL' <<< "$out"; then
    grep -E "ERROR|TypeError|ReferenceError" <<< "$out" | head -30 >&2
    fail "a bar colour is under 4.5:1 on the worst wallpaper, or the probe did not finish"
fi
(( failed )) || echo "ok   contrast: every bar text colour reaches 4.5:1 in dark and light, solid and glass; the accent and error pairs in both tones"
exit $failed
