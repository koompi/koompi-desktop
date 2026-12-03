import QtQuick
import QtQuick.Controls
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import qs.modules.koompi.island

Row {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    required property var island
    property var rows: []

    visible: root.rows.length > 1
    spacing: 0

    Repeater {
        model: root.rows

        delegate: AbstractButton {
            id: dot
            required property var modelData
            readonly property bool current: root.island.page === dot.modelData.id

            implicitWidth: IslandMetrics.dotTarget
            implicitHeight: IslandMetrics.dotTarget
            hoverEnabled: true
            focusPolicy: Qt.NoFocus
            Accessible.name: dot.modelData.title
            onClicked: root.island.switchTo(dot.modelData.id)

            background: null
            contentItem: Item {
                Rectangle {
                    anchors.centerIn: parent
                    width: dot.current ? IslandMetrics.dotBar : IslandMetrics.dot
                    height: IslandMetrics.dot
                    radius: height / 2
                    color: dot.current ? root.scheme.accent : root.scheme.subtext
                    Behavior on width {
                        animation: Appearance.animation.elementMoveSmall.numberAnimation.createObject(this)
                    }
                }
            }

            StyledToolTip {
                text: dot.modelData.title
            }
        }
    }
}
