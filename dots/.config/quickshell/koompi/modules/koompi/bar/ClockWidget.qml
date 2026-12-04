import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts
import Quickshell

Item {
    id: root
    // the colours of the surface it is drawn on: the bar's glass may be the other tone (BarScheme)
    readonly property BarScheme barScheme: root.QsWindow.window?.barScheme ?? ownBarScheme
    BarScheme {
        id: ownBarScheme
    }
    property bool showDate: true
    property color color: root.barScheme.fg
    implicitWidth: rowLayout.implicitWidth
    implicitHeight: Appearance.sizes.barHeight

    RowLayout {
        id: rowLayout
        anchors.centerIn: parent
        spacing: Appearance.spacing.small

        StyledText {
            objectName: "clockDate"
            visible: root.showDate
            font.pixelSize: Appearance.font.pixelSize.large
            color: root.color
            text: DateTime.longDate
        }

        StyledText {
            id: time
            objectName: "clockTime"
            font.pixelSize: Appearance.font.pixelSize.large
            // tabular digits: a ticking second does not nudge the date beside it
            font.features: ({ "tnum": 1 })
            color: root.color
            text: DateTime.time
        }

        // centred, apart from the digits, so it does not read as a degree sign;
        // its place is kept while it is away, so an arriving notification moves nothing
        Item {
            implicitWidth: unreadDot.implicitWidth
            implicitHeight: unreadDot.implicitHeight

            NotificationUnreadCount {
                id: unreadDot
                anchors.centerIn: parent
            }
        }
    }
}
