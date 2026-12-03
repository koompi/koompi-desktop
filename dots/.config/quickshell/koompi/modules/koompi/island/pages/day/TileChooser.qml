import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import qs.modules.koompi.island

// picking a tile drops the older of the two showing
ColumnLayout {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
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
                    color: row.can ? root.scheme.fg : root.scheme.subtext
                }
                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: row.can ? root.scheme.fg : root.scheme.subtext
                    text: row.can ? root.titles[row.modelData] : Translation.tr("%1 (none on this computer)").arg(root.titles[row.modelData])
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
