import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import qs.modules.koompi.island

DayTile {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    function duration(seconds: real): string {
        const minutes = Math.round(seconds / 60);
        const hours = Math.floor(minutes / 60);
        return hours > 0 ? Translation.tr("%1 h %2 min").arg(hours).arg(minutes % 60) : Translation.tr("%1 min").arg(minutes);
    }

    objectName: "day-tile-battery"
    icon: Battery.isCharging ? "battery_charging_full" : "battery_full"
    label: Translation.tr("Battery")

    StyledText {
        font.family: Appearance.font.family.numbers
        font.variableAxes: Appearance.font.variableAxes.numbers
        font.pixelSize: Appearance.font.pixelSize.huge
        color: Battery.isLowAndNotCharging ? root.scheme.error : root.scheme.fg
        text: `${Math.round(Battery.percentage * 100)}%`
    }
    StyledText {
        Layout.fillWidth: true
        elide: Text.ElideRight
        font.pixelSize: Appearance.font.pixelSize.smaller
        color: root.scheme.subtext
        text: {
            if (Battery.isCharging)
                return Battery.timeToFull > 0 ? Translation.tr("Charging, full in %1").arg(root.duration(Battery.timeToFull)) : Translation.tr("Charging");
            if (Battery.isPluggedIn)
                return Translation.tr("Plugged in");
            return Battery.timeToEmpty > 0 ? Translation.tr("%1 left").arg(root.duration(Battery.timeToEmpty)) : Translation.tr("On battery");
        }
    }
}
