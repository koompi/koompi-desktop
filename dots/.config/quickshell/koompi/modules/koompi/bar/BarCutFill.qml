import QtQuick
import qs.services
import qs.modules.common
import qs.modules.common.functions

// The fill of a surface cut from the bar on `screen`, and the colours to paint on it (`scheme`: the bar's, or the
// theme's under the same names where the screen has no bar).
// Flush, the surface meets the bar's edge (a menu hanging from it): the bar's own surface as the bar draws it, every
// frame of its fades, so where the two meet there is no line. A tint of its own showed one over wallpaper busier
// than the bar's strip; instead, over its band `top`..`bottom` it raises the bar's tint while it lives (BarHang).
// Floating clear of the bar, over the band `top`..`bottom` (px from the screen's top): on glass the bar's glass at the
// least tint the band's wallpaper asks, never under the bar's own; it fades to `target` on the effects role, from the
// same frame as the bar's own fade.
// Solid, the bar's surface; a bar drawn with no background leaves both the solid bar's colour.
QtObject {
    id: root

    property var screen: null
    property bool flush: false
    property real top: 0
    property real bottom: 0
    // floating, a tint floor of its own below the bar's, and the colours it has to keep legible, to `ratio`: for a part
    // that holds no text (the dock's tab and its grip), so it takes the wallpaper's colour. -1 and null: the bar's
    // floor, its text
    property real floor: -1
    property var inks: null
    property real ratio: 4.5

    readonly property var bar: BarSurface.bars[root.screen?.name ?? ""] ?? null
    readonly property BarScheme scheme: root.bar?.barScheme ?? own
    readonly property color target: {
        const glass = root.bar?.barGlass ?? null;
        if (!glass || root.flush) {
            const solid = root.bar ? root.bar.barSurfaceTarget : Appearance.colors.colBarBackground;
            return solid.a > 0 ? solid : Appearance.colors.colBarBackground;
        }
        const height = root.screen?.height || 1;
        const tiles = BarTone.under(root.bar.barWallpaper, root.top / height, root.bottom / height);
        const floor = root.floor >= 0 ? root.floor : glass.tint;
        const tint = !tiles ? 1 : root.inks ? root.scheme.tintUnder(tiles, floor, root.inks, root.ratio) : root.scheme.tintOver(tiles, floor);
        return ColorUtils.applyAlpha(root.scheme.glass, tint);
    }
    readonly property color color: root.flush ? (root.bar && root.bar.barSurfaceTarget.a > 0 ? root.bar.barSurface : root.target)
        : root._progress >= 1 ? root._to : root.scheme.blend(root._from, root._to, root._progress)

    readonly property BarScheme _own: BarScheme {
        id: own
    }
    // flush, while it is out it holds the bar's tint up to what its band asks (BarFloor): its text is drawn on that tint
    readonly property BarHang _hang: BarHang {
        bar: root.flush ? root.bar : null
        out: true
        top: root.top
        bottom: root.bottom
    }
    property bool _ready: false
    property real _progress: 1
    property color _from: "transparent"
    property color _to: "transparent"
    readonly property NumberAnimation _fade: NumberAnimation {
        target: root
        property: "_progress"
        from: 0
        to: 1
        duration: Appearance.animation.elementMoveFast.duration
        easing.type: Appearance.animation.elementMoveFast.type
        easing.bezierCurve: Appearance.animation.elementMoveFast.bezierCurve
    }

    // flush, the bar's surface already fades
    onTargetChanged: {
        if (!root._ready || root.flush)
            return;
        const drawn = root.color;
        root._fade.stop();
        root._from = drawn;
        root._to = root.target;
        root._progress = 0;
        root._fade.start();
    }
    Component.onCompleted: {
        root._to = root.target;
        root._ready = true;
    }
}
