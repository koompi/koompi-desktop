import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import "moon-phase.js" as Moon

DayTile {
    id: root

    readonly property date today: DateTime.clock.date
    // spelled out so the translation scan finds each name
    readonly property var names: ({
            "New moon": Translation.tr("New moon"),
            "Waxing crescent": Translation.tr("Waxing crescent"),
            "First quarter": Translation.tr("First quarter"),
            "Waxing gibbous": Translation.tr("Waxing gibbous"),
            "Full moon": Translation.tr("Full moon"),
            "Waning gibbous": Translation.tr("Waning gibbous"),
            "Last quarter": Translation.tr("Last quarter"),
            "Waning crescent": Translation.tr("Waning crescent")
        })

    objectName: "day-tile-moon"
    icon: "dark_mode"
    label: Translation.tr("Moon")

    StyledText {
        Layout.fillWidth: true
        elide: Text.ElideRight
        font.family: Appearance.font.family.title
        font.variableAxes: Appearance.font.variableAxes.title
        font.pixelSize: Appearance.font.pixelSize.large
        color: Appearance.colors.colOnLayer0
        text: root.names[Moon.phaseName(root.today)]
    }
    StyledText {
        Layout.fillWidth: true
        elide: Text.ElideRight
        font.pixelSize: Appearance.font.pixelSize.smaller
        color: Appearance.colors.colSubtext
        text: Translation.tr("%1% lit").arg(Math.round(Moon.lit(root.today) * 100))
    }
}
