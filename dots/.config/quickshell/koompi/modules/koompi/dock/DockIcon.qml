import QtQuick
import qs.modules.common
import qs.modules.common.widgets

// One app in the dock: its icon on the row's baseline, grown up out of the row by `swell`, and under it a mark while it
// runs (longer while it has the focus). A click goes to it, a middle click opens a new window, a right click asks for
// the menu; a kept app is dragged along the row to its new place.
Item {
    id: root

    required property var row
    required property int index
    required property var scheme
    // 0 rest, 1 the pointer's own
    property real swell: 0
    property bool ringed: false
    readonly property bool still: Appearance.reduceMotion
    readonly property real grown: root.still ? 1 : 1 + (DockMetrics.magnify - 1) * root.swell
    readonly property bool running: root.row.windows.length > 0
    readonly property alias dragging: drag.active

    signal activated
    signal newWindow
    signal menuAsked
    signal dragged(real x)
    signal dropped

    width: DockMetrics.icon * root.grown
    height: DockMetrics.cardHeight

    // the keyboard's place, the island's ring: 2 px in the text colour, round the icon at rest size
    Rectangle {
        objectName: "dockRing"
        visible: root.ringed
        x: (root.width - width) / 2
        y: DockMetrics.pad - 3
        width: DockMetrics.icon + 6
        height: DockMetrics.icon + 6
        radius: Appearance.rounding.small + 3
        color: "transparent"
        border.width: 2
        border.color: root.scheme.fg
    }

    AppIconPlate {
        id: icon
        objectName: "dockIcon"
        // at rest drawn at its own size, one texel to a pixel; while it grows, drawn at the grown size (a plate size of
        // its own) and shrunk, so the icon under the pointer is sharp too
        readonly property bool growing: root.grown > 1
        size: growing ? DockMetrics.icon * DockMetrics.magnify : DockMetrics.icon
        width: size
        height: size
        x: Math.round((root.width - width) / 2)
        y: DockMetrics.pad + DockMetrics.icon - height
        transformOrigin: Item.Bottom
        scale: growing ? root.grown / DockMetrics.magnify : 1
        iconName: root.row.entry?.icon ?? ""
        label: root.row.entry?.name ?? root.row.id
        // as the apps column's: on glass of the other tone a lit plate is a tile on a tile, so the icon goes bare
        bare: (root.scheme.fg.hslLightness > 0.5) !== Appearance.m3colors.darkmode && icon.resolved
        // with Reduce Motion the icon under the pointer lifts instead of growing
        transform: Translate {
            y: root.still ? -DockMetrics.lift * root.swell : 0
        }
    }

    Rectangle {
        objectName: "dockDot"
        visible: root.running
        width: root.row.focused ? DockMetrics.focusedDot : DockMetrics.dot
        height: DockMetrics.dot
        radius: height / 2
        x: (root.width - width) / 2
        y: DockMetrics.pad + DockMetrics.icon + (DockMetrics.pad - height) / 2
        color: root.row.focused ? root.scheme.accent : root.scheme.subtext
    }

    TapHandler {
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onTapped: (point, button) => {
            if (button === Qt.MiddleButton)
                root.newWindow();
            else if (button === Qt.RightButton)
                root.menuAsked();
            else
                root.activated();
        }
    }

    DragHandler {
        id: drag
        enabled: root.row.kept
        target: null
        yAxis.enabled: false
        onActiveChanged: {
            if (!active)
                root.dropped();
        }
        onCentroidChanged: {
            if (active)
                root.dragged(drag.centroid.scenePosition.x);
        }
    }
}
