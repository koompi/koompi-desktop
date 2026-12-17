import QtQuick
import Quickshell
import qs.modules.common.widgets

// Where the bar's keys are (Super+Alt+B, BarKeys): the shared ring on the item they are on, in the bar's text colour,
// while the bar has the keyboard. It fills its parent; `inset` stands it off a glyph.
FocusRing {
    id: ring

    // the item BarKeys names; the ring's parent unless set
    property Item target: ring.parent
    property real inset: 0
    // the bar window's, or the one a bar popup hands down from it
    readonly property var keys: ring.QsWindow.window?.barKeys ?? null

    objectName: "barKeyRing"
    control: ring.keys ?? ring.parent
    active: ring.keys !== null && ring.keys.current === ring.target
    scheme: ring.keys?.scheme ?? null
    anchors.margins: -ring.inset
    radius: Math.min(width, height) / 2
}
