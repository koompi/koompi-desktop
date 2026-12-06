import QtQuick
import Quickshell
import qs.modules.common.widgets

// an app's whole name where its cell cuts it: out of the card's far edge, level with the cell, in the card's colours,
// so it never lies over another app's icon or name (IslandTip's way)
PopupToolTip {
    id: tip

    readonly property var card: tip.QsWindow.window

    scheme: tip.card?.scheme ?? null
    outside: tip.card?.tipSurface ?? null
    anchorEdges: Edges.Right
}
