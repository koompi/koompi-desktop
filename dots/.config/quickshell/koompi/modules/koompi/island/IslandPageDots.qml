import QtQuick
import QtQuick.Controls
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import Quickshell
import qs.modules.koompi.island

// The page row: each page's own glyph; a rest on one names it and its key. The page on show is written in fg on a plate; the plate
// and the ink go over on the switch's progress, with the card and the pages.
Row {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    required property var island
    property var rows: []
    property IslandResize motion: null

    visible: root.rows.length > 1
    spacing: 0

    Repeater {
        model: root.rows

        delegate: AbstractButton {
            id: mark
            required property var modelData
            required property int index
            readonly property bool current: root.island.page === mark.modelData.id
            // 1 the page on show, 0 another
            readonly property real weight: root.motion ? root.motion.weight(mark.modelData.id) : mark.current ? 1 : 0

            implicitWidth: IslandMetrics.markWidth
            implicitHeight: IslandMetrics.markHeight
            hoverEnabled: true
            focusPolicy: Qt.NoFocus
            Accessible.name: mark.modelData.title
            onClicked: root.island.switchTo(mark.modelData.id)

            background: Item {
                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: root.scheme.element
                    visible: mark.hovered && !mark.current
                }
                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: root.scheme.elementActive
                    opacity: mark.weight
                    visible: opacity > 0
                }
            }
            contentItem: MaterialSymbol {
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                iconSize: IslandMetrics.markIcon
                color: ColorUtils.mix(root.scheme.fg, root.scheme.subtext, mark.weight)
                text: mark.modelData.icon
            }

            IslandTip {
                objectName: "islandPageTip"
                // the name and the key that reaches it while the island has the keyboard
                text: mark.modelData.title + "  ·  Ctrl+" + (mark.index + 1)
            }
        }
    }
}
