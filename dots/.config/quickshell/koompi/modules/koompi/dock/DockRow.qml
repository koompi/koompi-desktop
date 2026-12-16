import QtQuick
import qs.modules.common
import "dock-apps.js" as Rules

// The dock's one row: the kept apps, a thin line, the running apps that are not kept. Under the pointer the icons
// grow, most under it and less to a neighbour each side, measured from where they sit at rest, so the row widens
// evenly about the pointer and nothing jumps at its ends. A kept icon dragged along the row takes its new place on
// release.
Item {
    id: root

    required property var scheme
    property var rows: []
    property int keptCount: 0
    // the pointer, in px from the left of the row at rest; `weight` eases it in and out, 0 when it is not on the row
    property real pointerX: 0
    property real weight: 0
    property int keyIndex: -1
    property bool keyed: false

    readonly property real step: DockMetrics.icon + DockMetrics.gap
    readonly property bool divided: root.keptCount > 0 && root.rows.length > root.keptCount
    readonly property real restWidth: root.rows.length === 0 ? 0 : 2 * DockMetrics.pad + root.rows.length * DockMetrics.icon + (root.rows.length - 1) * DockMetrics.gap + (root.divided ? DockMetrics.dividerSlot : 0)
    // a kept icon being dragged: from where, to where, and its centre in the row
    property int dragFrom: -1
    property int dragTo: -1
    property real dragCentre: 0

    readonly property var swells: root.rows.map((r, i) => root.dragFrom >= 0 ? 0 : root.weight * Rules.swell((root.pointerX - root.restCentre(i)) / root.step))
    readonly property var extras: root.swells.map(s => Appearance.reduceMotion ? 0 : DockMetrics.icon * (DockMetrics.magnify - 1) * s)
    readonly property real extra: root.extras.reduce((a, b) => a + b, 0)
    // the icon the pointer is on, else the keys', for the name above it; -1 for none
    readonly property int named: {
        if (root.dragFrom >= 0)
            return -1;
        let best = -1;
        for (let i = 0; i < root.swells.length; i++)
            if (root.swells[i] > 0.6 && (best < 0 || root.swells[i] > root.swells[best]))
                best = i;
        return best >= 0 ? best : root.keyed ? root.keyIndex : -1;
    }

    signal activated(int index)
    signal newWindow(int index)
    signal menuAsked(int index)

    width: root.restWidth + root.extra
    height: DockMetrics.cardHeight

    function restLeft(i: int): real {
        return DockMetrics.pad + i * root.step + (root.divided && i >= root.keptCount ? DockMetrics.dividerSlot : 0);
    }
    function restCentre(i: int): real {
        return root.restLeft(i) + DockMetrics.icon / 2;
    }
    function leftOf(i: int): real {
        let at = root.restLeft(i);
        for (let k = 0; k < i; k++)
            at += root.extras[k] ?? 0;
        return at;
    }
    // where icon i sits while one is dragged: the dragged one under the pointer, the rest making room for it
    function slot(i: int): int {
        if (root.dragFrom < 0 || i >= root.keptCount)
            return i;
        const order = Rules.move(root.rows.slice(0, root.keptCount).map((r, k) => k), root.dragFrom, root.dragTo);
        return order.indexOf(i);
    }
    // the centre of icon i on screen, from the row's window
    function centreOf(i: int): point {
        const item = icons.itemAt(i);
        return item ? item.mapToItem(null, item.width / 2, DockMetrics.pad + DockMetrics.icon / 2) : Qt.point(-1, -1);
    }

    Rectangle {
        objectName: "dockDivider"
        visible: root.divided
        width: DockMetrics.dividerWidth
        height: DockMetrics.icon * 0.6
        x: root.leftOf(root.keptCount) - DockMetrics.gap - DockMetrics.dividerWidth
        y: DockMetrics.pad + (DockMetrics.icon - height) / 2
        color: root.scheme.separator
    }

    Repeater {
        id: icons
        // by count: a row changing in place (a window opening, the focus moving) keeps its icon
        model: root.rows.length

        delegate: DockIcon {
            id: icon
            row: root.rows[icon.index] ?? {
                "id": "",
                "kept": false,
                "windows": [],
                "focused": false
            }
            scheme: root.scheme
            swell: root.swells[icon.index] ?? 0
            ringed: root.keyed && root.keyIndex === icon.index
            z: icon.dragging ? 2 : 0
            x: icon.dragging ? root.dragCentre - icon.width / 2 : root.dragFrom >= 0 ? root.restLeft(root.slot(icon.index)) : root.leftOf(icon.index)
            Behavior on x {
                enabled: root.dragFrom >= 0 && !icon.dragging
                animation: Appearance.animation.elementMoveSmall.numberAnimation.createObject(this)
            }

            onActivated: root.activated(icon.index)
            onNewWindow: root.newWindow(icon.index)
            onMenuAsked: root.menuAsked(icon.index)
            onDragged: x => {
                const local = root.mapFromItem(null, x, 0).x;
                root.dragFrom = icon.index;
                root.dragCentre = local;
                root.dragTo = Math.max(0, Math.min(root.keptCount - 1, Math.round((local - DockMetrics.pad - DockMetrics.icon / 2) / root.step)));
            }
            onDropped: {
                const from = root.dragFrom, to = root.dragTo;
                root.dragFrom = -1;
                root.dragTo = -1;
                if (from >= 0 && to >= 0 && from !== to)
                    DockApps.move(from, to);
            }
        }
    }
}
