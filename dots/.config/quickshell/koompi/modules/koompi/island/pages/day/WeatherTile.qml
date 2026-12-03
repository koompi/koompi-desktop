import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import qs.modules.koompi.island

// the Weather service is only named inside the loader: naming it anywhere else would start its fetch
DayTile {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    readonly property bool on: Config.options.bar.weather.enable

    objectName: "day-tile-weather"
    icon: "partly_cloudy_day"
    label: root.on ? (now.item?.place ?? "") : Translation.tr("Weather")

    Loader {
        id: now
        Layout.fillWidth: true
        Layout.fillHeight: true
        active: root.on
        sourceComponent: ColumnLayout {
            readonly property string place: Weather.data.city ? `${Weather.data.city}` : Translation.tr("Weather")
            spacing: Appearance.spacing.hairline

            StyledText {
                font.family: Appearance.font.family.numbers
                font.variableAxes: Appearance.font.variableAxes.numbers
                font.pixelSize: Appearance.font.pixelSize.huge
                color: root.scheme.fg
                text: Weather.data.temp || "--"
            }
            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.pixelSize.small
                color: root.scheme.fg
                text: Weather.data.condition
            }
            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: root.scheme.subtext
                text: Weather.data.high ? Translation.tr("High %1, low %2").arg(Weather.data.high).arg(Weather.data.low) : ""
            }
        }
    }

    ColumnLayout {
        objectName: "day-weather-off"
        Layout.fillWidth: true
        visible: !root.on
        spacing: Appearance.spacing.small

        StyledText {
            Layout.fillWidth: true
            elide: Text.ElideRight
            font.pixelSize: Appearance.font.pixelSize.small
            color: root.scheme.fg
            text: Translation.tr("Weather is off")
        }
        IslandPill {
            objectName: "day-weather-on"
            label: Translation.tr("Turn on")
            onClicked: Config.options.bar.weather.enable = true
        }
        StyledText {
            Layout.fillWidth: true
            elide: Text.ElideRight
            font.pixelSize: Appearance.font.pixelSize.smallest
            color: root.scheme.subtext
            text: Config.options.bar.weather.enableGPS ? Translation.tr("Sends your location to wttr.in") : Translation.tr("Sends your city to wttr.in")
        }
    }
}
