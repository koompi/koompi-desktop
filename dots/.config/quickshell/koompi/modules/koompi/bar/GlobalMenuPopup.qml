pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs
import qs.modules.common
import qs.modules.common.widgets

// One level of the global menu. A submenu loads this same file again through a
// Loader, because QML refuses to instantiate a type inside itself.
// A layer, not a popup of the bar: it draws its glass from the wallpaper, as the bar
// does (BarGlass), at its own place on the screen, so it is cut from the bar's own glass.
PanelWindow {
    id: popup

    required property var menu // the GlobalMenu root: daemon channel + patches
    required property Item anchorItem
    /// The bar window the chain hangs from. A submenu's anchor is an entry of the
    /// level above, so the level above hands it down.
    property var bar: popup.anchorItem.QsWindow.window
    /// Set for a submenu: the item whose children this popup shows.
    property var parentEntry: null
    /// Set for the top level: the entries to show.
    property var rootEntries: []
    property bool submenu: false
    property int highlight: -1

    readonly property var entries: popup.parentEntry ? popup.menu.childrenOf(popup.parentEntry) : popup.rootEntries

    signal dismissed // an entry was activated: tear the whole chain down

    // the bar's own surface as it draws it, a submenu's too, in its colours: the chain is the bar grown down, so there is
    // no line where the top level meets it
    BarCutFill {
        id: cut
        screen: popup.screen
        flush: true
        top: popup.placedY
        bottom: popup.placedY + popup.implicitHeight
    }
    readonly property BarScheme scheme: cut.scheme
    readonly property color surface: cut.color

    readonly property real visibleGap: 5
    /// Attached: no gap, and no rounding on the edge shared with the bar. The other bar
    /// popups float clear of it and should keep doing so.
    readonly property bool attachedToBar: !popup.submenu
    readonly property bool growsUp: popup.attachedToBar && Config.options.bar.bottom
    // the island's joint: the top level leaves the bar through a concave fillet each side, a submenu is a card
    readonly property real fillet: popup.attachedToBar ? Appearance.rounding.small : 0
    readonly property real pad: Appearance.spacing.small
    readonly property real bodyWidth: Math.max(152, Math.min(420, entryColumn.implicitWidth + 2 * popup.pad))
    readonly property real bodyHeight: entryColumn.implicitHeight + 2 * popup.pad
    // opened from closed the body grows down from the bar, its fillets there from the first frame and its entries
    // uncovered as it goes; a title switched to along the bar starts grown, so nothing plays again. Reduce Motion: the
    // body at once, the entries fading in
    property real reveal: !popup.submenu && popup.menu.fresh ? 0 : 1
    readonly property real drawnHeight: Appearance.reduceMotion ? popup.bodyHeight : popup.bodyHeight * popup.reveal
    Behavior on reveal {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }
    // a window made for an open is drawn a frame or more later: the body grows from the first frame that is there
    Connections {
        target: content.Window.window
        enabled: popup.reveal < 1
        function onFrameSwapped() {
            popup.reveal = 1;
        }
    }
    /// The anchor on the screen, taken as the menu opens (mapToItem is not tracked, and
    /// nothing under an open menu moves). The bar spans its screen from the top edge or
    /// the bottom one, and a level above says where it was placed.
    readonly property rect anchorRect: {
        const host = popup.anchorItem.QsWindow.window;
        const at = popup.anchorItem.mapToItem(null, 0, 0);
        const x = popup.submenu ? host.placedX : 0;
        const y = popup.submenu ? host.placedY : popup.growsUp ? (popup.screen?.height ?? 0) - host.height : 0;
        return Qt.rect(x + at.x, y + at.y, popup.anchorItem.width, popup.anchorItem.height);
    }
    // The top level's body starts at its title's hit target, 10px left of the text, and
    // flush with the bar's edge, its fillets either side; kept on the screen, so both
    // fillets stay on the bar. A submenu sits beside its entry, and turns to the left of
    // it where the screen ends on the right.
    readonly property int placedX: {
        const r = popup.anchorRect, w = popup.implicitWidth, right = popup.bar?.width ?? 0;
        if (!popup.submenu)
            return Math.round(Math.max(0, Math.min(r.x - popup.fillet, right - w)));
        const after = r.x + r.width + popup.visibleGap;
        return Math.round(after + w <= right || r.x - popup.visibleGap - w < 0 ? after : r.x - popup.visibleGap - w);
    }
    readonly property int placedY: {
        const r = popup.anchorRect, h = popup.implicitHeight;
        if (popup.attachedToBar)
            return Math.round(popup.growsUp ? r.y - h : r.y + r.height);
        return Math.round(Math.max(0, Math.min(r.y, (popup.screen?.height ?? 0) - h)));
    }

    screen: popup.bar?.screen ?? null
    anchors {
        left: true
        top: true
    }
    margins {
        left: popup.placedX
        top: popup.placedY
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:barMenu"
    WlrLayershell.layer: WlrLayer.Overlay
    // OnDemand, as the bar's other popups: Exclusive breaks click-outside-to-close
    WlrLayershell.keyboardFocus: popup.menu.menuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "transparent"

    implicitWidth: shape.implicitWidth
    implicitHeight: popup.bodyHeight
    // the fillets are the bar's: a click there goes to what is under them
    mask: Region {
        item: shape.body
    }

    function activate(entry) {
        if (!entry || entry.sep || !entry.enabled)
            return;
        popup.menu.send("activate " + entry.id);
        popup.dismissed();
    }

    function moveHighlight(step) {
        const count = popup.entries.length;
        if (count === 0)
            return;
        let i = popup.highlight;
        for (let n = 0; n < count; n++) {
            i = (i + step + count) % count;
            const entry = popup.entries[i];
            if (!entry.sep && entry.enabled) {
                popup.highlight = i;
                return;
            }
        }
    }

    // The bar owns the focus grab for the whole chain and routes keys here; the
    // deepest open popup is the one that answers.
    function handleKey(key) {
        if (childLoader.item && childLoader.item.handleKey(key))
            return true;
        if (key === Qt.Key_Up) {
            popup.moveHighlight(-1);
            return true;
        }
        if (key === Qt.Key_Down) {
            popup.moveHighlight(1);
            return true;
        }
        if (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space) {
            // Nothing highlighted here (a submenu opened by hover, say) means
            // this level cannot answer; let an outer level try.
            const entry = popup.highlight >= 0 ? popup.entries[popup.highlight] : null;
            if (!entry)
                return false;
            if (popup.menu.hasChildrenFor(entry))
                return popup.openHighlightedChild();
            popup.activate(entry);
            return true;
        }
        return false;
    }

    /// Closes the innermost open submenu. Returns false once this popup is the
    /// innermost one, which is how Escape and Left know to leave the level.
    function closeDeepestChild() {
        if (childLoader.item && childLoader.item.closeDeepestChild())
            return true;
        if (!popup.childEntry)
            return false;
        popup.closeChild();
        return true;
    }

    /// Opens the highlighted entry's submenu in the innermost open popup.
    function openHighlightedChild() {
        if (childLoader.item && childLoader.item.openHighlightedChild())
            return true;
        if (popup.childEntry || popup.highlight < 0)
            return false;
        const entry = popup.entries[popup.highlight];
        if (!entry || !popup.menu.hasChildrenFor(entry))
            return false;
        const item = popup.entryItemAt(popup.highlight);
        if (!item)
            return false;
        popup.openChild(entry, item);
        if (childLoader.item)
            childLoader.item.moveHighlight(1);
        return true;
    }

    // the chosen entry's label at this level and each open level under it, for the tests
    function highlightedPath(): var {
        const mine = popup.entries[popup.highlight]?.label ?? "";
        return [mine].concat(childLoader.item ? childLoader.item.highlightedPath() : []);
    }

    // each open level's window, its body in it and the shape's joint, down the chain, for the tests
    function shapeReport(): var {
        const mine = {
            "x": popup.placedX,
            "y": popup.placedY,
            "width": popup.width,
            "height": popup.height,
            "bodyX": content.x,
            "bodyWidth": shape.bodyWidth,
            "bodyHeight": shape.bodyHeight,
            "fillet": shape.f,
            "detach": shape.detach,
            "radius": shape.radius,
            "anchorX": popup.anchorRect.x,
            "screenWidth": popup.bar?.width ?? 0,
            "reveal": popup.reveal
        };
        return [mine].concat(childLoader.item ? childLoader.item.shapeReport() : []);
    }

    function entryItemAt(i) {
        for (let n = 0; n < entryColumn.children.length; n++) {
            const child = entryColumn.children[n];
            if (child.index === i)
                return child;
        }
        return null;
    }

    // At most one submenu is open per level, which is what keeps the chain a
    // chain rather than a spray of popups.
    property var childEntry: null

    function openChild(entry, item) {
        if (popup.childEntry === entry)
            return;
        popup.closeChild();
        popup.childEntry = entry;
        popup.menu.send("open " + entry.id);
        childLoader.setSource("GlobalMenuPopup.qml", {
            menu: popup.menu,
            anchorItem: item,
            bar: popup.bar,
            parentEntry: entry,
            submenu: true
        });
    }

    function closeChild() {
        if (!popup.childEntry)
            return;
        popup.menu.send("close " + popup.childEntry.id);
        popup.childEntry = null;
        childLoader.setSource("");
        // The closed level's window took the keyboard; take it back here so a
        // second Escape or Left is not swallowed by a dead window.
        keyReceiver.forceActiveFocus();
    }

    // Each level is its own window, so the chain's focus grab has to list all of
    // them; a window the grab does not know about counts as "outside".
    Component.onCompleted: {
        popup.menu.registerPopup(popup);
        popup.chooseFirst();
    }
    // a lazy menu fills in after it opens
    onEntriesChanged: popup.chooseFirst()
    // opened by key (BarKeys, or Left and Right along the titles): the first entry is chosen, as a submenu's is
    function chooseFirst(): void {
        if (!popup.submenu && popup.menu.keyOpened && popup.highlight < 0)
            popup.moveHighlight(1);
    }
    Component.onDestruction: popup.menu.unregisterPopup(popup)

    // Keys only arrive at a window that has an item holding active focus, and
    // the compositor hands the keyboard to whichever window of the chain it
    // last focused, so every level listens and forwards to the same handler.
    Item {
        id: keyReceiver
        anchors.fill: parent
        focus: true
        Component.onCompleted: keyReceiver.forceActiveFocus()

        Keys.onPressed: event => {
            if (popup.menu.handleKey(event.key))
                event.accepted = true;
        }
    }

    Loader {
        id: childLoader
        onLoaded: item.dismissed.connect(popup.dismissed)
    }

    BarDropShape {
        id: shape
        y: popup.growsUp ? popup.bodyHeight - popup.drawnHeight : 0
        bodyWidth: popup.bodyWidth
        bodyHeight: popup.drawnHeight
        width: shape.implicitWidth
        height: shape.implicitHeight
        fillet: popup.fillet
        detach: popup.attachedToBar ? 0 : 1
        radius: Appearance.rounding.normal
        flipped: popup.growsUp
        fill: popup.surface
        floatFill: popup.surface
        floatBorder: popup.scheme.separator
        shadow: false
        glass: true
        glassAt: Qt.point(popup.placedX, popup.placedY + shape.y)
    }

    // laid out at the full size and uncovered as the body grows, so nothing reflows on the way
    Item {
        id: content
        x: shape.f
        y: shape.y
        width: popup.bodyWidth
        height: popup.drawnHeight
        clip: true

        ColumnLayout {
            id: entryColumn
            x: popup.pad
            y: popup.pad - content.y
            width: popup.bodyWidth - 2 * popup.pad
            spacing: 0
            opacity: popup.reveal

            Repeater {
                model: popup.entries

                delegate: GlobalMenuEntry {
                    id: entryItem
                    required property var modelData
                    required property int index

                    entry: modelData
                    menu: popup.menu
                    scheme: popup.scheme
                    Layout.fillWidth: true
                    keyHighlighted: popup.highlight === index

                    onEntered: {
                        popup.highlight = index;
                        if (hasChildren)
                            popup.openChild(modelData, entryItem);
                        else
                            popup.closeChild();
                    }
                    onTriggered: popup.activate(modelData)
                    onOpenChildren: popup.openChild(modelData, entryItem)
                }
            }
        }
    }
}
