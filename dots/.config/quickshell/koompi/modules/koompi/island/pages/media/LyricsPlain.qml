pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import qs.modules.koompi.island

// untimed lyrics have no current line, so nothing is lit and the reader scrolls; centred like the timed ones
StyledFlickable {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    property var lines: []

    objectName: "lyrics-plain"
    clip: true
    contentWidth: root.width
    contentHeight: column.implicitHeight

    IslandScrollTint {
        view: root
        value: root.scheme.subtext
    }

    Column {
        id: column
        width: root.width
        spacing: Appearance.spacing.small

        Repeater {
            model: root.lines

            delegate: StyledText {
                required property var modelData

                width: column.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                font.pixelSize: Appearance.font.pixelSize.small
                color: root.scheme.fg
                text: modelData.text
            }
        }
    }
}
