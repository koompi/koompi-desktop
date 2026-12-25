pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.modules.common

/**
 * The bar windows by screen, for a window that touches the bar and is cut from its surface.
 * bars[screenName] is the bar window or undefined; a reader takes barScheme, barGlass,
 * barSurface, barSurfaceTarget and barWallpaper from it as a child of the bar does. The map is
 * replaced on every change, so a binding on it follows.
 * The focused screen's bar is also described in $XDG_RUNTIME_DIR/koompi-bar-surface.json for
 * what is drawn outside the shell: Kiri's dictation pill and the Files window.
 */
Singleton {
    id: root

    property var bars: ({})

    function register(screenName: string, bar: var): void {
        const next = Object.assign({}, root.bars);
        next[screenName] = bar;
        root.bars = next;
    }
    // a bar that is not the one registered for its screen, one already replaced, takes nothing with it
    function unregister(screenName: string, bar: var): void {
        if (!(screenName in root.bars) || (bar !== undefined && root.bars[screenName] !== bar))
            return;
        const next = Object.assign({}, root.bars);
        delete next[screenName];
        root.bars = next;
        // the last bar takes the file with it, at a quit or a reload too: this singleton is not torn down then
        if (Object.keys(next).length === 0)
            root.withdraw();
    }

    // with no answer from Hyprland (a nested test session) the first screen's bar
    readonly property var focusedBar: {
        const name = Hyprland.focusedMonitor?.name ?? "";
        if (name.length > 0)
            return root.bars[name] ?? null;
        const names = Object.keys(root.bars).sort();
        return names.length > 0 ? root.bars[names[0]] ?? null : null;
    }

    readonly property string path: {
        const runtime = Quickshell.env("XDG_RUNTIME_DIR") ?? "";
        return runtime.length > 0 ? `${runtime}/koompi-bar-surface.json` : "";
    }
    // the wallpaper's darkest and brightest tile, as gray: Hyprland's blur (xray) shows a window about a tile's mean.
    // undefined while a new wallpaper is measured, when ground keeps the last one; null when it cannot be read
    readonly property var measured: {
        const path = root.focusedBar?.barWallpaper ?? "";
        const strip = BarTone.tones[path];
        if (!strip)
            return strip;
        const tiles = [].concat(...BarTone.bands[path]).map(tile => tile.mean);
        return [Math.min(...tiles), Math.max(...tiles)].map(v => Math.round(v * 1000) / 1000);
    }
    property var ground: null
    onMeasuredChanged: {
        if (root.measured !== undefined)
            root.ground = root.measured;
    }
    // where the bar is going, never a frame of its fade; empty when there is no surface to describe
    readonly property string description: {
        const bar = root.focusedBar;
        const scheme = bar?.barScheme ?? null;
        if (!scheme || !Config.options.bar.showBackground)
            return "";
        const surface = bar.barSurfaceTarget;
        if (surface.a === 0)
            return "";
        const set = scheme.target;
        return JSON.stringify({
            "version": 1,
            "pid": Quickshell.processId,
            "solid": !bar.barGlass,
            "flipped": scheme.flipped,
            "surface": root.hex(surface),
            "alpha": Math.round(surface.a * 1000) / 1000,
            "ink": root.hex(set.fg),
            "subtext": root.hex(set.subtext),
            "accent": root.hex(set.accent),
            "on_accent": root.hex(set.textOnAccent),
            "error": root.hex(set.error),
            "bar_height": Appearance.sizes.barHeight,
            "fade_ms": Appearance.animation.elementMoveFast.duration,
            "ground": root.ground
        });
    }
    property string written: ""

    function hex(c: color): string {
        return "#" + [c.r, c.g, c.b].map(v => Math.round(v * 255).toString(16).padStart(2, "0")).join("");
    }
    function publish(): void {
        if (root.path.length === 0 || root.description === root.written)
            return;
        if (root.description.length === 0) {
            root.withdraw();
            return;
        }
        root.written = root.description;
        file.setText(root.written);
    }
    function withdraw(): void {
        if (root.path.length === 0 || root.written.length === 0)
            return;
        root.written = "";
        Quickshell.execDetached(["rm", "-f", root.path]);
    }

    onDescriptionChanged: writer.restart()
    Timer {
        id: writer
        // one write for a burst of changes, and after a reloaded shell's predecessor has removed its file
        interval: 100
        onTriggered: root.publish()
    }
    FileView {
        id: file
        // pathless while there is no file: FileView skips a write of the text it last wrote, removed or not
        path: root.written.length > 0 ? root.path : ""
        preload: false
        printErrors: false
        watchChanges: false
        atomicWrites: true
    }
    Component.onCompleted: writer.restart()
}
