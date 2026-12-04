import QtQuick
import QtQuick.Shapes
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// the chevron points where the list opens
BarPanelButton {
    id: root
    objectName: "trayButton"
    property bool attention: false

    // drawn, as the font's expand_more fills half its box: the bell's width (16 of 24 units) and line (2 of 24)
    readonly property real size: Appearance.font.pixelSize.larger
    readonly property real stroke: root.size / 12
    readonly property real reach: (root.size * 2 / 3 - root.stroke) / 2
    readonly property int turn: root.vertical ? (Config.options.bar.bottom ? 90 : -90) : (Config.options.bar.bottom ? 180 : 0)

    // the open list hangs where the tooltip would
    tooltip: root.toggled ? "" : Translation.tr("Background apps")

    contentItem: Item {
        implicitWidth: root.size
        implicitHeight: box.implicitHeight

        // the bell's box: a symbol's line at the same size, in the font instance the bell already holds
        MaterialSymbol {
            id: box
            visible: false
            iconSize: root.size
        }

        Shape {
            objectName: "trayChevron"
            anchors.centerIn: parent
            width: root.size
            height: root.size
            rotation: root.turn
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeWidth: root.stroke
                strokeColor: root.colText
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                startX: root.size / 2 - root.reach
                startY: root.size / 2 - root.reach / 2
                PathLine {
                    x: root.size / 2
                    y: root.size / 2 + root.reach / 2
                }
                PathLine {
                    x: root.size / 2 + root.reach
                    y: root.size / 2 - root.reach / 2
                }
            }
        }
    }

    // on the plate's top edge, straight above the right arm's tip: on the arm's line it read as a check
    Rectangle {
        objectName: "trayAttentionDot"
        visible: root.attention
        anchors {
            top: root.top
            horizontalCenter: root.horizontalCenter
            horizontalCenterOffset: root.reach + root.stroke / 2
        }
        implicitWidth: 7 // the unread dot's size (NotificationUnreadCount)
        implicitHeight: 7
        radius: Appearance.rounding.full
        color: root.barScheme.fg
        border.width: 1
        border.color: root.barScheme.worstCase
    }
}
