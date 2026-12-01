pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.common
import qs.modules.common.widgets

// untimed lyrics have no current line, so nothing is lit and the reader scrolls
StyledFlickable {
    id: root

    property var lines: []

    objectName: "lyrics-plain"
    clip: true
    contentWidth: root.width
    contentHeight: column.implicitHeight

    Column {
        id: column
        width: root.width
        spacing: Appearance.spacing.small

        Repeater {
            model: root.lines

            delegate: StyledText {
                required property var modelData

                width: column.width
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                font.pixelSize: Appearance.font.pixelSize.small
                color: Appearance.colors.colOnLayer0
                text: modelData.text
            }
        }
    }
}
