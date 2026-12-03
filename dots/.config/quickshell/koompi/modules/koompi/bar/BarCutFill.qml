import QtQuick
import qs.services
import qs.modules.common
import qs.modules.common.functions

// The fill of a surface cut from the bar on `screen`, over the band `top`..`bottom` (px from the screen's top):
// on glass the bar's glass at the least tint the band's wallpaper asks, never under the bar's own; on a solid bar
// its surface. `color` is drawn: it fades to `target` on the effects role, from the same frame as the bar's own fade.
QtObject {
    id: root

    property var screen: null
    property real top: 0
    property real bottom: 0

    readonly property var bar: BarSurface.bars[root.screen?.name ?? ""] ?? null
    readonly property BarScheme scheme: root.bar?.barScheme ?? own
    readonly property color target: {
        const glass = root.bar?.barGlass ?? null;
        if (!glass) {
            const solid = root.bar ? root.bar.barSurfaceTarget : Appearance.colors.colBarBackground;
            return solid.a > 0 ? solid : Appearance.colors.colBarBackground;
        }
        const height = root.screen?.height || 1;
        const tiles = BarTone.under(root.bar.barWallpaper, root.top / height, root.bottom / height);
        return ColorUtils.applyAlpha(root.scheme.glass, tiles ? root.scheme.tintOver(tiles, glass.tint) : 1);
    }
    readonly property color color: root._progress >= 1 ? root._to : root.scheme.blend(root._from, root._to, root._progress)

    readonly property BarScheme _own: BarScheme {
        id: own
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

    onTargetChanged: {
        if (!root._ready)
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
