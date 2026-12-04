import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.modules.koompi.bar as Bar

MouseArea {
    id: root
    // the bar's colours; with no scheme on this bar's window, the theme's under the same names
    readonly property Bar.BarScheme barScheme: root.QsWindow.window?.barScheme ?? ownBarScheme
    Bar.BarScheme {
        id: ownBarScheme
    }
    readonly property bool isCharging: Battery.isCharging
    readonly property real percentage: Battery.percentage
    readonly property bool isLow: percentage <= Config.options.battery.low / 100
    // low is said by the glyph's shape as well as its colour; the number stays text in the bar's colour
    readonly property bool warns: root.isLow && !root.isCharging
    property color color: root.barScheme.fg

    implicitHeight: column.implicitHeight
    hoverEnabled: !Config.options.bar.tooltips.clickToShow

    ColumnLayout {
        id: column
        anchors.centerIn: parent
        spacing: -2

        MaterialSymbol {
            Layout.alignment: Qt.AlignHCenter
            objectName: "batteryGlyph"
            text: root.isCharging ? "battery_charging_full" : root.warns ? "battery_android_alert" : Icons.getBatteryIcon(root.percentage * 100)
            fill: 1
            iconSize: Appearance.font.pixelSize.larger
            color: root.warns ? root.barScheme.error : root.color
        }
        StyledText {
            objectName: "batteryPercent"
            Layout.alignment: Qt.AlignHCenter
            font.pixelSize: Appearance.font.pixelSize.smallest
            color: root.color
            text: Math.round(root.percentage * 100)
        }
    }

    Bar.BatteryPopup {
        id: batteryPopup
        hoverTarget: root
    }
}
