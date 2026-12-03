import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import qs.modules.koompi.island

ColumnLayout {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    readonly property var kinds: ["weather", "week", "focus", "battery", "moon"]
    readonly property var titles: ({
            "weather": Translation.tr("Weather"),
            "week": Translation.tr("This week"),
            "focus": Translation.tr("Focus today"),
            "battery": Translation.tr("Battery"),
            "moon": Translation.tr("Moon")
        })
    readonly property var icons: ({
            "weather": "partly_cloudy_day",
            "week": "date_range",
            "focus": "local_fire_department",
            "battery": "battery_full",
            "moon": "dark_mode"
        })
    readonly property var components: ({
            "weather": weatherTile,
            "week": weekTile,
            "focus": focusTile,
            "battery": batteryTile,
            "moon": moonTile
        })
    // the key's known names in order, then the defaults, until there are two; an unknown name is passed over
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

    function usable(name: string): bool {
        return root.kinds.includes(name) && (name !== "battery" || Battery.available);
    }

    function choose(name: string): void {
        if (root.shown.includes(name) || !root.usable(name))
            return;
        Config.options.island.widgets = [root.shown[root.shown.length - 1], name];
    }

    spacing: Appearance.spacing.small

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.small

        StyledText {
            Layout.fillWidth: true
            elide: Text.ElideRight
            font.family: Appearance.font.family.title
            font.variableAxes: Appearance.font.variableAxes.title
            font.pixelSize: Appearance.font.pixelSize.large
            color: root.scheme.fg
            text: DateTime.fullDate
        }
        IslandIconButton {
            objectName: "day-tiles-edit"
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
        id: batteryTile
        BatteryTile {}
    }
    Component {
        id: moonTile
        MoonTile {}
    }
}
