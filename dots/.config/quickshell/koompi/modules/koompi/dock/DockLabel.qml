import QtQuick
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.koompi.bar

// The name of the app under the pointer, or under the keys, above its icon: on the dock's glass with its hairline,
// clear of the grown icon, so it covers no other control.
Item {
    id: root

    // the DockRow, while the dock is open
    property var row: null
    required property var scheme
    property color fill: "transparent"
    property bool hidden: false
    // where its top left is on the screen, for its glass
    property point glassAt: Qt.point(0, 0)
    // read so the place follows the row as the dock comes up
    property real moving: 0

    readonly property int index: root.row?.named ?? -1
    readonly property var app: root.index >= 0 ? (root.row?.rows[root.index] ?? null) : null
    readonly property string text: root.app?.entry?.name ?? root.app?.id ?? ""
    // the top of the named icon as it is drawn, grown or lifted, in the window
    readonly property point at: {
        if (!root.app || root.moving < 0)
            return Qt.point(0, 0);
        const centre = root.row.centreOf(root.index);
        const swell = root.row.swells[root.index] ?? 0;
        const tall = Appearance.reduceMotion ? DockMetrics.icon + DockMetrics.lift * swell : DockMetrics.icon * (1 + (DockMetrics.magnify - 1) * swell);
        return Qt.point(centre.x, centre.y + DockMetrics.icon / 2 - tall);
    }

    visible: !root.hidden && root.text.length > 0 && root.opacity > 0
    width: Math.ceil(Math.min(name.implicitWidth + 2 * Appearance.spacing.normal, 320))
    height: DockMetrics.labelHeight
    x: Math.round(root.at.x - root.width / 2)
    y: Math.round(root.at.y - DockMetrics.labelGap - root.height)

    BarGlassCard {
        anchors.fill: parent
        radius: Appearance.rounding.small
        color: root.fill
        border.color: root.scheme.separator
        at: root.glassAt
    }

    StyledText {
        id: name
        objectName: "dockLabel"
        anchors.centerIn: parent
        width: Math.min(implicitWidth, root.width - 2 * Appearance.spacing.normal)
        text: root.text
        elide: Text.ElideRight
        font.pixelSize: Appearance.font.pixelSize.smallie
        color: root.scheme.fg
    }
}
