import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import "calendar_layout.js" as CalendarLayout
import Quickshell
import qs.modules.koompi.island

ColumnLayout {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    readonly property var kinds: ["weather", "week", "focus", "screentime", "battery", "moon"]
    readonly property var titles: ({
            "weather": Translation.tr("Weather"),
            "week": Translation.tr("This week"),
            "focus": Translation.tr("Focus today"),
            "screentime": Translation.tr("Screen time"),
            "battery": Translation.tr("Battery"),
            "moon": Translation.tr("Moon")
        })
    readonly property var icons: ({
            "weather": "partly_cloudy_day",
            "week": "date_range",
            "focus": "local_fire_department",
            "screentime": "hourglass_top",
            "battery": "battery_full",
            "moon": "dark_mode"
        })
    readonly property var components: ({
            "weather": weatherTile,
            "week": weekTile,
            "focus": focusTile,
            "screentime": screenTimeTile,
            "battery": batteryTile,
            "moon": moonTile
        })
    // the key's known names in order, then the defaults, until there are two; a name that cannot show is passed over
    readonly property var shown: {
        const out = [];
        const add = name => {
            if (out.length < 2 && root.usable(name) && !out.includes(name))
                out.push(name);
        };
        Array.from(Config.options.island.widgets ?? []).forEach(add);
        root.kinds.forEach(add);
        return out;
    }
    property bool editing: false

    // weather that is off is skipped like a missing battery: a tile that only says it is off wastes the column
    function usable(name: string): bool {
        return root.kinds.includes(name) && (name !== "battery" || Battery.available) && (name !== "weather" || Config.options.bar.weather.enable);
    }

    // what choosing a tile that is off turns on, said before the choice; empty when there is nothing to turn on
    function offer(name: string): string {
        if (name !== "weather" || Config.options.bar.weather.enable)
            return "";
        return Config.options.bar.weather.enableGPS ? Translation.tr("Sends your location to wttr.in") : Translation.tr("Sends your city to wttr.in");
    }

    function choose(name: string): void {
        if (root.offer(name).length > 0)
            Config.options.bar.weather.enable = true;
        if (root.shown.includes(name) || !root.usable(name))
            return;
        Config.options.island.widgets = [root.shown[root.shown.length - 1], name];
    }

    spacing: Appearance.spacing.normal

    // the date is the column's hero: the day large, its weekday and week beside it, wrapped and never cut (a Khmer
    // weekday is long); read whole, it is the full date
    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.normal
        Accessible.role: Accessible.StaticText
        Accessible.name: DateTime.fullDate

        StyledText {
            objectName: "day-hero-number"
            Layout.alignment: Qt.AlignVCenter
            font.family: Appearance.font.family.numbers
            font.variableAxes: Appearance.font.variableAxes.numbers
            font.pixelSize: Appearance.font.pixelSize.normal * 3
            color: root.scheme.fg
            text: DateTime.clock.date.getDate()
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 0

            StyledText {
                objectName: "day-hero-weekday"
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                font.family: Appearance.font.family.title
                font.variableAxes: Appearance.font.variableAxes.title
                font.pixelSize: Appearance.font.pixelSize.large
                color: root.scheme.fg
                text: Qt.locale().toString(DateTime.clock.date, "dddd")
            }
            StyledText {
                objectName: "day-hero-week"
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: root.scheme.subtext
                text: Translation.tr("Today · W%1").arg(CalendarLayout.isoWeek(DateTime.clock.date))
            }
        }
        IslandIconButton {
            objectName: "day-tiles-edit"
            Layout.alignment: Qt.AlignTop
            symbol: root.editing ? "check" : "edit"
            tip: root.editing ? Translation.tr("Done") : Translation.tr("Choose tiles")
            onClicked: root.editing = !root.editing
        }
    }

    Repeater {
        model: root.editing ? [] : root.shown

        delegate: Loader {
            required property string modelData
            Layout.fillWidth: true
            Layout.fillHeight: true
            sourceComponent: root.components[modelData]
        }
    }

    TileChooser {
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: root.editing
        kinds: root.kinds
        titles: root.titles
        icons: root.icons
        shown: root.shown
        usable: name => root.usable(name)
        offer: name => root.offer(name)
        onChosen: name => root.choose(name)
    }

    Component {
        id: weatherTile
        WeatherTile {}
    }
    Component {
        id: weekTile
        WeekTile {}
    }
    Component {
        id: focusTile
        FocusTile {}
    }
    Component {
        id: screenTimeTile
        ScreenTimeTile {}
    }
    Component {
        id: batteryTile
        BatteryTile {}
    }
    Component {
        id: moonTile
        MoonTile {}
    }
}
