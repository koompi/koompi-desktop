pragma Singleton

import QtQuick
import Quickshell

/**
 * The wallpaper windows by screen, for the glass the shell draws itself (BarGlass). backgrounds[screenName] is
 * Background.qml's window for that screen: its glassPan and glassCells are the very items that draw the wallpaper, so
 * a glass surface reads where the picture is, its parallax and its swipe included, from the one place that places it.
 * The map is replaced on every change, so a binding on it follows.
 */
Singleton {
    id: root

    property var backgrounds: ({})

    function register(screenName: string, background: var): void {
        const next = Object.assign({}, root.backgrounds);
        next[screenName] = background;
        root.backgrounds = next;
    }
    // where a layer window that keeps to no other layer's zone has its top left on its screen, from its anchors and
    // margins; read in a binding, it follows them
    function windowAt(win: var): point {
        const a = win.anchors, m = win.margins;
        const sw = win.screen?.width ?? 0, sh = win.screen?.height ?? 0;
        const x = a.left ? m.left : a.right ? sw - m.right - win.width : (sw - win.width) / 2;
        const y = a.top ? m.top : a.bottom ? sh - m.bottom - win.height : (sh - win.height) / 2;
        return Qt.point(x, y);
    }
    function unregister(screenName: string, background: var): void {
        if (root.backgrounds[screenName] !== background)
            return;
        const next = Object.assign({}, root.backgrounds);
        delete next[screenName];
        root.backgrounds = next;
    }
}
