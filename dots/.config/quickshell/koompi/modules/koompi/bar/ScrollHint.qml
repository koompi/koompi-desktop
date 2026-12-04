import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import Quickshell

Revealer { // Scroll hint
    id: root
    // the colours of the surface it is drawn on: the bar's glass may be the other tone (BarScheme)
    readonly property BarScheme barScheme: root.QsWindow.window?.barScheme ?? ownBarScheme
    BarScheme {
        id: ownBarScheme
    }
    property string icon
    property string side: "left"
    property string tooltipText: ""
    
    MouseArea {
        id: mouseArea
        anchors.right: root.side === "left" ? parent.right : undefined
        anchors.left: root.side === "right" ? parent.left : undefined
        implicitWidth: contentColumn.implicitWidth
        implicitHeight: contentColumn.implicitHeight
        property bool hovered: false

        hoverEnabled: true
        onEntered: hovered = true
        onExited: hovered = false
        acceptedButtons: Qt.NoButton

        property bool showHintTimedOut: false
        onHoveredChanged: showHintTimedOut = false
        Timer {
            running: mouseArea.hovered
            interval: 500
            onTriggered: mouseArea.showHintTimedOut = true
        }

        PopupToolTip {
            objectName: "scrollHintTip"
            extraVisibleCondition: (tooltipText.length > 0 && mouseArea.showHintTimedOut)
            // away from the bar: above a top bar there is no room, and it was pushed back over the bar
            anchorEdges: Config.options.bar.vertical ? (Config.options.bar.bottom ? Edges.Left : Edges.Right)
                : (Config.options.bar.bottom ? Edges.Top : Edges.Bottom)
            text: tooltipText
        }

        Column {
            id: contentColumn
            anchors {
                fill: parent
            }
            spacing: -5
            MaterialSymbol {
                text: "keyboard_arrow_up"
                iconSize: 14
                color: root.barScheme.subtext
            }
            MaterialSymbol {
                text: root.icon
                iconSize: 14
                color: root.barScheme.subtext
            }
            MaterialSymbol {
                text: "keyboard_arrow_down"
                iconSize: 14
                color: root.barScheme.subtext
            }
        }
    }
}