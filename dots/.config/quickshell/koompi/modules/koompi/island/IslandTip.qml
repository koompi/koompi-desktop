import QtQuick
import Quickshell
import qs.modules.common.widgets

// a tip in the island: out of the card's far edge, level with its control, in the island's colours, after a rest
PopupToolTip {
    id: tip

    readonly property var island: tip.QsWindow.window

    scheme: tip.island?.scheme ?? IslandMetrics.theme
    outside: tip.island?.tipSurface ?? null
    anchorEdges: tip.island?.bottomBar ? Edges.Top : Edges.Bottom
}
