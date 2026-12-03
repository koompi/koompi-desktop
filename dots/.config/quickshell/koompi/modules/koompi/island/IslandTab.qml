import QtQuick
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import "../cheatsheet/cheatsheet-binds.js" as CheatsheetBinds

// The island at rest: the KOOMPI star tucked behind the bar, cut on its centre line. A click toggles the island
// as its key does, at rest and open alike; the tooltip names that key from the bind.
Item {
    id: root

    objectName: "islandTab"
    required property var island
    property bool flipped: false
    property color ink: "transparent"
    // 1 at rest, 0 open: the half-star fades as the page comes in
    property real rest: 1
    // at rest the window's input region is this plate, so the window's hover is the tab's
    readonly property bool hovered: root.island.windowHovered && root.rest >= 1

    function chord(): string {
        const bind = HyprlandKeybinds.keybinds.find(b => (b.expr ?? "").includes("quickshell:islandToggle") || b.arg === "quickshell:islandToggle");
        if (!bind)
            return "";
        const key = HyprlandKeybinds.keyOf(bind);
        const mods = CheatsheetBinds.byModOrder(CheatsheetBinds.withoutSent(HyprlandKeybinds.modifiersOf(bind.modmask), key));
        const names = {
            Super: Config.options.cheatsheet.superKey || "Super"
        };
        return mods.concat([key]).map(name => CheatsheetBinds.keyLabel(name, names)).filter(label => label.length > 0).join("+");
    }

    CustomIcon {
        id: star
        objectName: "islandTabStar"
        width: IslandMetrics.tabStar
        height: IslandMetrics.tabStar
        x: Math.round((root.width - star.width) / 2)
        y: Math.round(root.flipped ? root.height - star.height / 2 : -star.height / 2)
        visible: root.rest > 0
        opacity: root.rest
        source: "koompi-symbolic.svg"
        colorize: true
        color: root.ink
    }

    // open, only the padding above the page, so the page keeps every click of its own
    Item {
        id: hit
        objectName: "islandTabHit"
        width: root.width
        height: root.rest >= 1 ? root.height : IslandMetrics.padding
        y: root.flipped ? root.height - hit.height : 0

        TapHandler {
            onTapped: root.island.toggle()
        }
    }

    PopupToolTip {
        objectName: "islandTabTip"
        extraVisibleCondition: root.hovered
        anchorEdges: root.flipped ? Edges.Top : Edges.Bottom
        // read on hover, so the binds are asked for only when someone looks
        text: {
            if (!root.hovered)
                return "";
            const chord = root.chord();
            return chord.length > 0 ? Translation.tr("Island · %1").arg(chord) : Translation.tr("Island");
        }
    }
}
