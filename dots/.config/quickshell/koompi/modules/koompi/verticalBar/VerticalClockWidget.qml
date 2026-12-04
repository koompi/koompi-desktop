import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts
import qs.modules.koompi.bar as Bar

Item {
    id: root
    property bool borderless: Config.options.bar.borderless
    property color color: Appearance.colors.colOnLayer0
    implicitHeight: column.implicitHeight
    implicitWidth: Appearance.sizes.verticalBarWidth

    readonly property string dateTimeString: DateTime.time
    readonly property bool hasAmPm: dateTimeString.toLowerCase().includes("am") || dateTimeString.toLowerCase().includes("pm")

    Column {
        id: column
        anchors.centerIn: parent
        spacing: root.hasAmPm ? 6 : 0

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: -4

            Repeater {
                model: root.dateTimeString.split(/[: ]/)
                delegate: StyledText {
                    required property string modelData
                    anchors.horizontalCenter: parent.horizontalCenter
                    font.pixelSize: {
                        if (modelData.match(/am|pm/i))
                            return Appearance.font.pixelSize.smaller;
                        else
                            // Smaller "am"/"pm" text
                            return Appearance.font.pixelSize.large;
                    }
                    color: root.color
                    text: modelData.padStart(2, "0")
                }
            }
        }
        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            font.pixelSize: Appearance.font.pixelSize.smallest
            color: root.color
            text: DateTime.shortDate
        }

        // under the date, centred: beside the digits it read as a degree sign;
        // its place is kept while it is away, so an arriving notification moves nothing
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            implicitWidth: unreadDot.implicitWidth
            implicitHeight: unreadDot.implicitHeight + Appearance.spacing.hairline * 2

            Bar.NotificationUnreadCount {
                id: unreadDot
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
            }
        }
    }
}
