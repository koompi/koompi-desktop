import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// picking a tile drops the older of the two showing
ColumnLayout {
    id: root

    required property var kinds
    required property var titles
    required property var icons
    required property var shown
    required property var usable

    signal chosen(string name)

    spacing: Appearance.spacing.hairline

    Repeater {
        model: root.kinds

        delegate: RippleButton {
            id: row
            required property string modelData
            readonly property bool picked: root.shown.includes(row.modelData)
            readonly property bool can: root.usable(row.modelData)

            objectName: `day-choose-${row.modelData}`
            Layout.fillWidth: true
            implicitHeight: line.implicitHeight + 2 * Appearance.spacing.small
            enabled: row.can
            buttonRadius: Appearance.rounding.small
            colBackground: row.picked ? Appearance.colors.colBarElementBackground : "transparent"
            colBackgroundHover: Appearance.colors.colBarElementBackgroundActive
            colRipple: Appearance.colors.colBarElementBackgroundActive
            onClicked: root.chosen(row.modelData)

            contentItem: RowLayout {
                id: line
                spacing: Appearance.spacing.small

                MaterialSymbol {
                    Layout.leftMargin: Appearance.spacing.small
                    text: root.icons[row.modelData]
                    iconSize: Appearance.font.pixelSize.normal
                    color: row.can ? Appearance.colors.colOnLayer0 : Appearance.colors.colSubtext
                }
                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: row.can ? Appearance.colors.colOnLayer0 : Appearance.colors.colSubtext
                    text: row.can ? root.titles[row.modelData] : Translation.tr("%1 (none on this computer)").arg(root.titles[row.modelData])
                }
                MaterialSymbol {
                    Layout.rightMargin: Appearance.spacing.small
                    visible: row.picked
                    text: "check"
                    iconSize: Appearance.font.pixelSize.normal
                    color: Appearance.colors.colPrimary
                }
            }
        }
    }

    Item {
        Layout.fillHeight: true
    }
}
