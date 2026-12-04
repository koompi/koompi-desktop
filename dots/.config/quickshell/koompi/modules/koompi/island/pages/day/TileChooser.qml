import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import qs.modules.koompi.island

// picking a tile drops the older of the two showing; a tile that is off says what picking it turns on and sends
ColumnLayout {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    required property var kinds
    required property var titles
    required property var icons
    required property var shown
    required property var usable
    property var offer: name => ""

    signal chosen(string name)

    spacing: Appearance.spacing.hairline

    Repeater {
        model: root.kinds

        delegate: RippleButton {
            id: row
            required property string modelData
            readonly property bool picked: root.shown.includes(row.modelData)
            readonly property bool can: root.usable(row.modelData)
            readonly property string note: root.offer(row.modelData)
            // a plain flag, not the item's enabled: that one flips as the row is torn down, while root is gone
            readonly property bool open: row.can || row.note.length > 0

            objectName: `day-choose-${row.modelData}`
            Layout.fillWidth: true
            implicitHeight: line.implicitHeight + 2 * Appearance.spacing.small
            enabled: row.open
            buttonRadius: Appearance.rounding.small
            colBackground: row.picked ? root.scheme.target.element : "transparent"
            colBackgroundHover: root.scheme.target.elementActive
            colRipple: root.scheme.target.elementActive
            onClicked: root.chosen(row.modelData)

            contentItem: RowLayout {
                id: line
                spacing: Appearance.spacing.small

                MaterialSymbol {
                    Layout.leftMargin: Appearance.spacing.small
                    text: root.icons[row.modelData]
                    iconSize: Appearance.font.pixelSize.normal
                    color: row.open ? root.scheme.fg : root.scheme.subtext
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    StyledText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.font.pixelSize.small
                        color: row.open ? root.scheme.fg : root.scheme.subtext
                        text: row.open ? root.titles[row.modelData] : Translation.tr("%1 (none on this computer)").arg(root.titles[row.modelData])
                    }
                    StyledText {
                        Layout.fillWidth: true
                        visible: row.note.length > 0
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.font.pixelSize.smallest
                        color: root.scheme.subtext
                        text: row.note
                    }
                }
                StyledText {
                    objectName: "day-choose-turn-on"
                    Layout.rightMargin: Appearance.spacing.small
                    visible: row.note.length > 0
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: root.scheme.fg
                    text: Translation.tr("Turn on")
                }
                MaterialSymbol {
                    Layout.rightMargin: Appearance.spacing.small
                    visible: row.picked
                    text: "check"
                    iconSize: Appearance.font.pixelSize.normal
                    color: root.scheme.accent
                }
            }
        }
    }

    Item {
        Layout.fillHeight: true
    }
}
