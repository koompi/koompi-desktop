import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.modules.common

// The tab's own window, at the screen's edge over the bar's centre. Nothing the island does moves or resizes it: the
// island comes out from under the bar beneath it and goes back, and the half-star stays where it is. It keeps to no
// zone, so the compositor never places it by the bar's zone: quickshell 0.3.2 drops a change of zone that lands before
// a surface's first frame, and a tab that changed its zone on the way back from a fullscreen screen stayed put.
PanelWindow {
    id: win

    required property var island

    readonly property bool bottomBar: Config.options.bar.bottom && !Config.options.bar.vertical
    // the bar's colours where the tab is, the bar's text on the bar's own surface
    readonly property IslandScheme scheme: IslandScheme {
        bar: BarSurface.bars[win.island.screen?.name ?? ""]?.barScheme ?? null
        detached: false
        detach: 0
    }
    // what the tip comes out of: the bar's whole depth, so the tip is past the bar, never on the half-star
    readonly property Item tipSurface: depth

    // both from the island's screen, never this window's own (see Island.qml)
    screen: win.island.screen
    visible: win.island.tabMapped
    color: "transparent"
    WlrLayershell.namespace: "quickshell:islandTab"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: !win.bottomBar
        bottom: win.bottomBar
    }
    implicitWidth: IslandMetrics.tabWidth
    implicitHeight: Appearance.sizes.barHeight
    mask: Region {
        item: win.island.tabShown ? tab.hit : null
    }

    // the island's window signs the tab up for its focus grab with itself, so a click on the tab while the island is
    // held open is the tab's, not a click away; a tab that goes leaves it
    onBackingWindowVisibleChanged: {
        if (!win.backingWindowVisible)
            GlobalFocusGrab.removeDismissable(win);
    }
    Component.onDestruction: GlobalFocusGrab.removeDismissable(win)

    Item {
        id: depth
        anchors.fill: parent
    }

    IslandTab {
        id: tab
        island: win.island
        visible: win.island.tabShown
        flipped: win.bottomBar
        ink: win.scheme.fg
        x: Math.round((win.width - tab.width) / 2)
        y: win.bottomBar ? win.height - tab.height : 0
    }
}
