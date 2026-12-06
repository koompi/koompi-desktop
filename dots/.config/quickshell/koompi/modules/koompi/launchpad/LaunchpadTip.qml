import QtQuick
import Quickshell
import qs.modules.common.widgets

// an app's whole name where its cell cuts it: out of the card's far edge, level with the cell, in the card's colours,
// so it never lies over another app's icon or name (IslandTip's way)
PopupToolTip {
    id: tip

    readonly property var card: tip.QsWindow.window

    // PopupToolTip measures the card's edge from the cell when `outside` is set, and not as the cell moves: the grid
    // places a cell after making it, and a filter or another page makes new ones. So it measures again each time the
    // cell moves and each time the tip is wanted
    property bool _measured: true
    function measure(): void {
        tip._measured = false;
        tip._measured = true;
        tip.updateAnchor();
    }

    scheme: tip.card?.scheme ?? null
    outside: tip._measured ? (tip.card?.tipSurface ?? null) : null
    anchorEdges: Edges.Right
    onAlternativeVisibleConditionChanged: tip.measure()

    Connections {
        target: tip.parent
        function onXChanged(): void {
            tip.measure();
        }
        function onYChanged(): void {
            tip.measure();
        }
    }
}
