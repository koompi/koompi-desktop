pragma Singleton
import QtQuick
import Quickshell
import qs.modules.koompi.bar

// a short screen gets tighter rows so the whole list still fits under the bar
Singleton {
    property bool compact: false
    readonly property real tileHeight: compact ? 52 : 60
    readonly property real rowHeight: compact ? 44 : 54
    readonly property real plate: compact ? 30 : 36
    // rows of tiles before More: the notifications keep at least half the panel
    readonly property int rows: compact ? 3 : 4
    // More is one thin line, small icons and a word, so it costs the notifications little
    readonly property real moreHeight: compact ? 30 : 34

    // the theme's colours under the bar's names, for a part outside the panel's window
    readonly property BarScheme theme: BarScheme {}
}
