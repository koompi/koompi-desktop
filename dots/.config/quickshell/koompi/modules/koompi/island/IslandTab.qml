import QtQuick
import Quickshell
import qs.services
import qs.modules.common.widgets
import "../cheatsheet/cheatsheet-binds.js" as CheatsheetBinds

// The island's tab: the KOOMPI star in the bar, cut on its centre line by the screen's edge, so its lower half shows
// (its upper half under a bottom bar). It is the star alone, in the bar's text colour, on the bar's own surface. A click
// toggles the island as its key does, at rest and open alike; the tooltip is that key's chord, read from the bind.
Item {
    id: root

    objectName: "islandTab"
    required property var island
    property bool flipped: false
    property color ink: "transparent"
    readonly property bool hovered: hover.hovered
    // the half that shows is the whole input region: a bar control beside or under it keeps its own clicks
    readonly property Item hit: hit

    implicitWidth: IslandMetrics.tabStar
    implicitHeight: IslandMetrics.tabHeight

    function chord(): string {
        const bind = HyprlandKeybinds.keybinds.find(b => (b.expr ?? "").includes("quickshell:islandToggle") || b.arg === "quickshell:islandToggle");
        if (!bind)
            return "";
        const key = HyprlandKeybinds.keyOf(bind);
        const mods = CheatsheetBinds.byModOrder(CheatsheetBinds.withoutSent(HyprlandKeybinds.modifiersOf(bind.modmask), key));
        // the keys in words: the cheatsheet's super glyph is only in the cheatsheet's font, not the tip's
        return mods.concat([key]).map(name => CheatsheetBinds.keyLabel(name)).filter(label => label.length > 0).join("+");
    }

    CustomIcon {
        id: star
        objectName: "islandTabStar"
        width: IslandMetrics.tabStar
        height: IslandMetrics.tabStar
        x: Math.round((root.width - star.width) / 2)
        y: Math.round(root.flipped ? root.height - star.height / 2 : -star.height / 2)
        source: "koompi-symbolic.svg"
        colorize: true
        color: root.ink
    }

    Item {
        id: hit
        objectName: "islandTabHit"
        anchors.fill: parent

        HoverHandler {
            id: hover
        }
        TapHandler {
            onTapped: root.island.toggle()
        }
    }

    IslandTip {
        id: tip
        objectName: "islandTabTip"
        // read on hover, so the binds are asked for only when someone looks; no bind, no tip, and none over the open
        // island hanging under it
        text: root.hovered && !root.island.opened ? root.chord() : ""
        extraVisibleCondition: tip.text.length > 0
    }
}
