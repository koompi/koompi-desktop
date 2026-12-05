import QtQuick
import Quickshell
import qs.modules.common

// Where the keys are: 2 px in the text colour of the surface under the control, drawn over the item it fills, while
// the control has the keyboard focus and its window has the keyboard. A click never shows it. The colour is the
// scheme the control is given, else its window's (the bar's glass, the island, the right panel), else the theme's
// text colour: never the accent.
Rectangle {
    id: ring

    // whose focus it shows; it is drawn over its own parent
    property Item control: ring.parent
    // a BarScheme or IslandScheme; null reads the window's
    property var scheme: null
    // a control that marks its focus another way turns it off
    property bool active: true

    anchors.fill: parent
    visible: ring.active && ring.control.activeFocus && ring.control.focusReason !== Qt.MouseFocusReason
        && ring.control.Window.active
    color: "transparent"
    border.width: 2
    // read once it shows: every button carries one
    border.color: ring.visible ? ((ring.scheme ?? ring.QsWindow.window?.scheme)?.fg ?? Appearance.colors.colOnLayer0) : "transparent"
}
