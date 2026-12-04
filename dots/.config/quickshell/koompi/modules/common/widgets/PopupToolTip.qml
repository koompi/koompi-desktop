pragma ComponentBehavior: Bound
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell

Item {
    id: root
    property string text: ""
    property bool extraVisibleCondition: true
    property bool alternativeVisibleCondition: false
    property real horizontalPadding: 10
    property real verticalPadding: 5
    property real horizontalMargin: horizontalPadding
    property real verticalMargin: verticalPadding
    // the colours of the surface it hangs from (a BarScheme or an IslandScheme); unset, the theme's tooltip
    property QtObject scheme: null
    // on such a surface a tip waits the usual half second, so passing over a control puts nothing on it
    property int dwell: root.scheme ? 500 : 0
    // the surface the tip points out of: set, it leaves that item's edge in anchorEdges, level with its control
    property Item outside: null

    function updateAnchor() {
        tooltipLoader.item?.anchor.updateAnchor();
    }

    readonly property bool internalVisibleCondition: (extraVisibleCondition && (parent.hovered === undefined || parent?.hovered)) || alternativeVisibleCondition
    property var anchorEdges: Edges.Top
    property var anchorGravity: anchorEdges
    property bool _rested: false

    function rearm(): void {
        rest.stop();
        root._rested = false;
        if (root.internalVisibleCondition && root.dwell > 0)
            rest.restart();
    }
    onInternalVisibleConditionChanged: root.rearm()
    Component.onCompleted: root.rearm()
    Timer {
        id: rest
        interval: root.dwell
        onTriggered: root._rested = true
    }

    property Item contentItem: StyledToolTipContent {
        id: contentItem
        anchors.centerIn: parent
        text: root.text
        shown: false
        Component.onCompleted: shown = true
        horizontalPadding: root.horizontalPadding
        verticalPadding: root.verticalPadding
        fillColor: root.scheme?.worstCase ?? Appearance.colors.colTooltip
        textColor: root.scheme?.fg ?? Appearance.colors.colOnTooltip
        borderColor: root.scheme?.separator ?? "transparent"
    }

    // the control's span along the edge, stretched to the surface's far side
    Item {
        id: spot
        readonly property bool across: (root.anchorEdges & (Edges.Top | Edges.Bottom)) !== 0
        readonly property rect box: {
            const o = root.outside, p = root.parent;
            if (!o || !p)
                return Qt.rect(0, 0, 0, 0);
            // the sizes are read first so the box follows the surface as it resizes
            const ow = o.width, oh = o.height, pw = p.width, ph = p.height;
            const r = o.mapToItem(root, 0, 0), own = p.mapToItem(root, 0, 0);
            return spot.across ? Qt.rect(own.x, r.y, pw, oh) : Qt.rect(r.x, own.y, ow, ph);
        }
        x: spot.box.x
        y: spot.box.y
        width: spot.box.width
        height: spot.box.height
    }

    Loader {
        id: tooltipLoader
        anchors.fill: parent
        active: root.internalVisibleCondition && (root.dwell <= 0 || root._rested)
        sourceComponent: PopupWindow {
            visible: true
            anchor {
                window: root.QsWindow.window
                item: root.outside ? spot : root.parent
                edges: root.anchorEdges
                gravity: root.anchorGravity
            }
            mask: Region {
                item: null
            }

            color: "transparent"
            implicitWidth: root.contentItem.implicitWidth + root.horizontalMargin * 2
            implicitHeight: root.contentItem.implicitHeight + root.verticalMargin * 2

            data: [root.contentItem]
        }
    }
}
