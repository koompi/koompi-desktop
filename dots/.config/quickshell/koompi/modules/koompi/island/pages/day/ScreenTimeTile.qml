import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import qs.modules.koompi.island

// today's focus time and the three apps that had most of it; the week stays out of a tile this size
DayTile {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    readonly property var leading: AppUsage.today.slice(0, 3)
    readonly property bool empty: AppUsage.todaySeconds < 60

    function duration(seconds: real): string {
        const minutes = Math.floor(seconds / 60);
        const hours = Math.floor(minutes / 60);
        return hours > 0 ? Translation.tr("%1 h %2 min").arg(hours).arg(minutes % 60) : Translation.tr("%1 min").arg(minutes);
    }

    objectName: "day-tile-screentime"
    icon: "hourglass_top"
    label: Translation.tr("Screen time")

    StyledText {
        objectName: "screentime-total"
        visible: !root.empty
        font.family: Appearance.font.family.numbers
        font.variableAxes: Appearance.font.variableAxes.numbers
        font.pixelSize: Appearance.font.pixelSize.huge
        color: root.scheme.fg
        text: root.duration(AppUsage.todaySeconds)
    }
    StyledText {
        objectName: "screentime-empty"
        Layout.fillWidth: true
        visible: root.empty
        wrapMode: Text.Wrap
        font.pixelSize: Appearance.font.pixelSize.smaller
        color: root.scheme.subtext
        text: Translation.tr("Nothing recorded yet")
    }

    Repeater {
        model: root.empty ? [] : root.leading

        delegate: RowLayout {
            id: row
            required property var modelData
            Layout.fillWidth: true
            Layout.topMargin: Appearance.spacing.hairline
            spacing: Appearance.spacing.small

            AppIconPlate {
                id: plate
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: size
                implicitHeight: size
                size: Appearance.font.pixelSize.normal * 1.25
                iconName: row.modelData.icon ?? ""
                label: row.modelData.name ?? ""
                bare: (root.scheme.fg.hslLightness > 0.5) !== Appearance.m3colors.darkmode && plate.resolved
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: Appearance.spacing.hairline

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Appearance.spacing.small

                    StyledText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: root.scheme.fg
                        text: row.modelData.name
                    }
                    StyledText {
                        font.family: Appearance.font.family.numbers
                        font.variableAxes: Appearance.font.variableAxes.numbers
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: root.scheme.subtext
                        text: root.duration(row.modelData.seconds)
                    }
                }
                // the share of today, on a track of the tile's own veil
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 3
                    radius: height / 2
                    color: root.scheme.separator

                    Rectangle {
                        width: parent.width * Math.min(1, row.modelData.seconds / Math.max(1, AppUsage.todaySeconds))
                        height: parent.height
                        radius: parent.radius
                        color: root.scheme.subtext
                    }
                }
            }
        }
    }
}
