import qs
import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts
import Quickshell

MouseArea {
    id: root
    // the colours of the surface it is drawn on: the bar's glass may be the other tone (BarScheme)
    readonly property BarScheme barScheme: root.QsWindow.window?.barScheme ?? ownBarScheme
    BarScheme {
        id: ownBarScheme
    }
    readonly property bool isCharging: Battery.isCharging
    readonly property real percentage: Battery.percentage
    readonly property bool isLow: percentage <= Config.options.battery.low / 100
    // low is said by the glyph's shape as well as its colour; the percent stays text in the bar's colour
    readonly property bool warns: root.isLow && !root.isCharging
    property color color: root.barScheme.fg

    implicitWidth: row.implicitWidth
    implicitHeight: Appearance.sizes.barHeight

    cursorShape: Qt.PointingHandCursor
    onClicked: root.open()
    // a click, and Enter from the bar's keys (BarKeys)
    function open(): void {
        GlobalStates.toggleSidebarRightOn("battery");
    }
    BarKeyRing {
        anchors.fill: undefined
        anchors.centerIn: parent
        width: row.width + 12
        height: row.height + 8
        radius: height / 2
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 2

        MaterialSymbol {
            objectName: "batteryGlyph"
            text: root.isCharging ? "battery_charging_full" : root.warns ? "battery_android_alert" : Icons.getBatteryIcon(root.percentage * 100)
            fill: 1
            iconSize: Appearance.font.pixelSize.larger
            color: root.warns ? root.barScheme.error : root.color
        }
        StyledText {
            objectName: "batteryPercent"
            font.pixelSize: Appearance.font.pixelSize.small
            color: root.color
            text: Math.round(root.percentage * 100) + "%"
        }
    }
}
