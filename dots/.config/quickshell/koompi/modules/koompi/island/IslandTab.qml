import QtQuick
import Quickshell
import qs.services
import qs.modules.common.widgets
import "../cheatsheet/cheatsheet-binds.js" as CheatsheetBinds

// The island's tab: one glyph, a chevron pointing the way the island comes out, in the bar's text colour, at the top of
// the island's shape, which at rest is the tab itself under the bar. A click toggles the island as its key does, at
// rest and open alike; the tooltip is that key's chord, read from the bind.
Item {
    id: root

    objectName: "islandTab"
    required property var island
    property bool flipped: false
    property color ink: "transparent"
    // 1 at rest, 0 open: the glyph fades as the page comes in
    property real rest: 1
    property real hitHeight: IslandMetrics.tabTarget
    readonly property bool hovered: hover.hovered
    // the window's input region at rest: the tab, and on past its edge to a full pointer target
    readonly property Item hit: hit

    width: IslandMetrics.tabWidth
    height: IslandMetrics.tabHeight

    function chord(): string {
        const bind = HyprlandKeybinds.keybinds.find(b => (b.expr ?? "").includes("quickshell:islandToggle") || b.arg === "quickshell:islandToggle");
        if (!bind)
            return "";
        const key = HyprlandKeybinds.keyOf(bind);
        const mods = CheatsheetBinds.byModOrder(CheatsheetBinds.withoutSent(HyprlandKeybinds.modifiersOf(bind.modmask), key));
        // the keys in words: the cheatsheet's super glyph is only in the cheatsheet's font, not the tip's
        return mods.concat([key]).map(name => CheatsheetBinds.keyLabel(name)).filter(label => label.length > 0).join("+");
    }

    MaterialSymbol {
        id: glyph
        objectName: "islandTabGlyph"
        width: IslandMetrics.tabGlyph
        height: IslandMetrics.tabGlyph
        x: Math.round((root.width - glyph.width) / 2)
        y: Math.round((root.height - glyph.height) / 2)
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        visible: root.rest > 0
        opacity: root.rest
        // a bottom bar's island comes up
        text: root.flipped ? "keyboard_arrow_up" : IslandMetrics.tabIcon
        iconSize: IslandMetrics.tabGlyph
        color: root.ink
    }

    Item {
        id: hit
        objectName: "islandTabHit"
        width: root.width
        height: root.hitHeight
        y: root.flipped ? root.height - hit.height : 0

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
        // island that grew out of the tab
        text: root.hovered && !root.island.opened ? root.chord() : ""
        extraVisibleCondition: tip.text.length > 0
    }
}
