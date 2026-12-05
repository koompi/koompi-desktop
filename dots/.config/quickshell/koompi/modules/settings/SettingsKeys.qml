import QtQuick

// Where the keys go in Settings (docs/navigation.md, Panel contract). Opening puts them on the current page in the
// list. The list is one Tab stop: Up and Down walk it and show each page, Enter, Space or Right go into the page's first
// control. Tab walks the page in the order it reads and comes round to the list by the title bar's two buttons; Qt's
// own walk does that, and this only places the keys where Qt has no say. Escape leaves a value being typed for the list.
Item {
    id: keys

    // the SettingsContent this serves, with its currentPage and pages
    required property Item content
    required property Loader loader
    required property Item rail
    required property Repeater pageButtons
    required property Item configFileButton
    // the page is cross-fading to another
    property bool switching: false

    readonly property Item focusedItem: keys.Window.activeFocusItem
    // a page chosen by key takes the keys once it has loaded
    property bool focusPageOnLoad: false
    // where the keys were among the page's controls, so a control that goes (a row removed, a confirmation
    // answered) hands them to the one now in its place; -1 while they are elsewhere
    property int pageStopIndex: -1
    property bool pageStopByMouse: false
    property var pageStopsSeen: []

    function inside(item, ancestor): bool {
        for (let at = item; at && ancestor; at = at.parent)
            if (at === ancestor)
                return true;
        return false;
    }

    // the page's controls in the order Tab walks them
    function pageStops(): var {
        const page = keys.loader.item;
        const stops = [];
        for (let at = page?.nextItemInFocusChain(true) ?? null; at && keys.inside(at, page) && !stops.includes(at) && stops.length < 500; at = at.nextItemInFocusChain(true))
            stops.push(at);
        return stops;
    }

    function stopIndex(item, stops): int {
        for (let at = item; at; at = at.parent) {
            const index = stops.indexOf(at);
            if (index >= 0)
                return index;
        }
        return -1;
    }

    function focusList(): void {
        keys.pageButtons.itemAt(keys.content.currentPage)?.forceActiveFocus(Qt.OtherFocusReason);
    }

    function focusPageStop(index: int, reason): bool {
        const stops = keys.pageStops();
        if (stops.length === 0)
            return false;
        stops[Math.max(0, Math.min(index, stops.length - 1))].forceActiveFocus(reason ?? Qt.TabFocusReason);
        return true;
    }

    // Enter on a page in the list: its first control, once it has loaded
    function enterPage(index: int): void {
        if (keys.content.currentPage !== index || keys.switching || !keys.loader.item) {
            keys.content.currentPage = index;
            keys.focusPageOnLoad = true;
            return;
        }
        keys.focusPageStop(0);
    }

    // the page loaded: one chosen by key takes the keys, after its first layout, so what it hides is hidden
    function pageLoaded(): void {
        if (!keys.focusPageOnLoad)
            return;
        keys.focusPageOnLoad = false;
        Qt.callLater(() => keys.focusPageStop(0));
    }

    // a key on an entry in the list; index is the page's, or pages.length for "Edit config file" after them
    function listKey(event, index: int): void {
        if ((event.modifiers & ~Qt.KeypadModifier) !== Qt.NoModifier)
            return;
        const last = keys.content.pages.length;
        let to = -1;
        if (event.key === Qt.Key_Up)
            to = Math.max(0, index - 1);
        else if (event.key === Qt.Key_Down)
            to = Math.min(last, index + 1);
        else if (event.key === Qt.Key_Home)
            to = 0;
        else if (event.key === Qt.Key_End)
            to = last;
        else if (index < last && [Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space, Qt.Key_Right].includes(event.key)) {
            event.accepted = true;
            if (!event.isAutoRepeat)
                keys.enterPage(index);
            return;
        } else
            return;
        event.accepted = true;
        (to < last ? keys.pageButtons.itemAt(to) : keys.configFileButton)?.forceActiveFocus(Qt.OtherFocusReason);
        if (to < last)
            keys.content.currentPage = to;
    }

    // Escape in a value being typed: the keys go to the list. False when they were not in one, and Escape closes.
    function leaveValue(): bool {
        const item = keys.focusedItem;
        if (!item || typeof item.cursorPosition !== "number" || item.readOnly === true || !keys.inside(item, keys.loader))
            return false;
        keys.focusList();
        return true;
    }

    // every Flickable between the item and the window scrolls as far as it must to show it
    function reveal(item): void {
        const margin = 16;
        for (let at = item.parent; at && at !== keys.content; at = at.parent) {
            if (at.contentY === undefined || at.contentItem === undefined || at.flickableDirection === undefined)
                continue;
            const top = item.mapToItem(at.contentItem, 0, 0).y;
            const bottom = top + item.height;
            const most = Math.max(0, at.contentHeight - at.height);
            if (top < at.contentY + margin || bottom - top > at.height)
                at.contentY = Math.max(0, Math.min(most, top - margin));
            else if (bottom > at.contentY + at.height - margin)
                at.contentY = Math.max(0, Math.min(most, bottom - at.height + margin));
        }
    }

    onFocusedItemChanged: {
        const item = keys.focusedItem;
        if (item && keys.inside(item, keys.loader.item)) {
            keys.reveal(item);
            keys.pageStopsSeen = keys.pageStops();
            keys.pageStopIndex = keys.stopIndex(item, keys.pageStopsSeen);
            keys.pageStopByMouse = item.focusReason === Qt.MouseFocusReason;
            return;
        }
        if (item && keys.inside(item, keys.rail))
            keys.reveal(item);
        // the keys fell out of the page to nowhere, or to what holds it: the control they were on went
        const fell = !item || (!item.activeFocusOnTab && (keys.inside(keys.loader.item, item) || keys.inside(item, keys.loader)));
        const at = keys.pageStopIndex;
        keys.pageStopIndex = -1;
        if (fell)
            keys.keysFell(at, keys.pageStopByMouse);
    }

    // The control with the keys went (a row removed) or hid with them still on it (a confirmation answered): they go
    // to the control now in its place, the one after the nearest control before it that is still there.
    function keysFell(at: int, byMouse: bool): void {
        if (at < 0 || keys.focusPageOnLoad)
            return;
        const seen = keys.pageStopsSeen;
        Qt.callLater(() => {
            const now = keys.focusedItem;
            if (now && now.activeFocusOnTab && now.visible)
                return;
            const stops = keys.pageStops();
            let to = 0;
            for (let k = at - 1; k >= 0; k--) {
                const kept = seen[k] ? stops.indexOf(seen[k]) : -1;
                if (kept >= 0) {
                    to = kept + 1;
                    break;
                }
            }
            keys.focusPageStop(to, byMouse ? Qt.MouseFocusReason : Qt.TabFocusReason);
        });
    }
    Connections {
        target: keys.focusedItem
        ignoreUnknownSignals: true
        function onVisibleChanged() {
            const item = keys.focusedItem;
            if (item && !item.visible && keys.inside(item, keys.loader.item))
                keys.keysFell(keys.pageStopIndex, keys.pageStopByMouse);
        }
    }

    // a page turned with the keys in the list keeps them there; one turned from inside a page puts them in the new one
    Connections {
        target: keys.content
        function onCurrentPageChanged() {
            const item = keys.focusedItem;
            if (item && keys.inside(item, keys.rail))
                Qt.callLater(keys.focusList);
            else if (item && keys.inside(item, keys.loader.item))
                keys.focusPageOnLoad = true;
            keys.pageStopIndex = -1;
        }
    }

    // opened (the resident window is shown again, not built again): the keys go to the current page in the list
    Component.onCompleted: Qt.callLater(keys.focusList)
    Connections {
        target: keys.Window.window
        function onVisibleChanged() {
            if (keys.Window.window?.visible)
                Qt.callLater(keys.focusList);
        }
    }
}
