pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import qs.services
import qs.modules.common
import qs.modules.common.widgets

Item {
    id: root
    property bool vertical: false
    property bool invertSide: false
    property bool showSeparator: true
    property bool listOpen: false
    readonly property var listWindow: listLoader.item
    property var activeMenu: null
    property bool menuFromList: false

    property list<var> pinnedItems: TrayService.pinnedItems
    property list<var> unpinnedItems: TrayService.unpinnedItems
    readonly property bool hasList: root.unpinnedItems.length > 0
    readonly property bool attention: root.unpinnedItems.some(i => i.status === Status.NeedsAttention)

    readonly property real gap: root.vertical ? 8 : 15 // the tray's spacing before the button

    // an unpinned app keeps its slot until it has shrunk away; an app that quits loses it at once
    property var slots: []
    readonly property var liveItems: SystemTray.items.values
    onPinnedItemsChanged: root.syncSlots()
    onLiveItemsChanged: root.syncSlots()
    Component.onCompleted: root.syncSlots()
    onHasListChanged: Qt.callLater(() => {
        if (!root.hasList)
            root.closeList();
    })

    // each icon carries the gap after it; with no button, the last gap goes
    readonly property real slotSum: {
        let sum = 0;
        for (const child of grid.children)
            sum += child.slotShown ?? 0;
        return sum;
    }
    readonly property real trim: root.gap * Math.min(1, root.slotSum) * (1 - buttonSlot.shown)
    implicitWidth: root.vertical ? grid.implicitWidth : Math.max(0, grid.implicitWidth - root.trim)
    implicitHeight: root.vertical ? Math.max(0, grid.implicitHeight - root.trim) : grid.implicitHeight

    function syncSlots() {
        const next = root.pinnedItems.filter(item => !!item);
        const live = root.liveItems;
        root.slots.forEach((item, i) => {
            if (!next.includes(item) && live.includes(item))
                next.splice(Math.min(i, next.length), 0, item);
        });
        root.slots = next;
    }

    function dropSlot(item) {
        if (!item || !root.pinnedItems.includes(item))
            root.slots = root.slots.filter(i => !!i && i !== item);
    }

    function toggleList() {
        if (root.listOpen)
            return root.closeAll();
        if (root.activeMenu)
            root.activeMenu.close();
        root.listOpen = true;
        // what hears a key that comes to the bar meanwhile (handleMenuKey), also when a click opened the list
        root.QsWindow.window?.barKeys?.forceActiveFocus(Qt.TabFocusReason);
    }

    function closeList() {
        if (root.menuFromList)
            root.activeMenu = null;
        root.listOpen = false;
    }

    function closeAll() {
        root.closeList();
        if (root.activeMenu)
            root.activeMenu.close();
        root.activeMenu = null;
    }

    function showMenu(window, fromList, icon) {
        if (!fromList) {
            root.closeList();
            if (root.activeMenu && root.activeMenu !== window)
                root.activeMenu.close();
            root.menuIcon = icon ?? null;
            // an icon's menu is a popup of the bar, with no keyboard of its own: the bar takes the keys for it
            root.QsWindow.window?.barKeys?.forceActiveFocus(Qt.TabFocusReason);
        }
        root.activeMenu = window;
        root.menuFromList = fromList;
    }

    // The bar's keys (BarKeys): the pinned icons, then the button that opens the list of the rest.
    property Item menuIcon: null
    property bool listKeyed: false
    function keyStops(): var {
        const out = [];
        for (const child of grid.children) {
            const icon = child.trayIcon;
            if (icon && child.present)
                out.push({
                    "name": "tray:" + (icon.item?.id ?? ""),
                    "item": icon,
                    "press": icon.activateByKey,
                    "drop": icon.openMenuByKey
                });
        }
        const list = () => {
            if (!root.listOpen) {
                root.listKeyed = true;
                root.toggleList();
            }
        };
        if (root.hasList)
            out.push({
                "name": "tray",
                "item": button,
                "press": list,
                "drop": list
            });
        return out;
    }
    // a key for an icon's menu, which the bar holds; Escape or Left at its top level closes it, and the bar's keys come
    // back to the icon. Every key is the menu's while it is up.
    // The list has keys of its own, but not for sure: with the pointer resting on the bar, Hyprland gives the keyboard to
    // the bar whenever a window joins or leaves the list's grab, or a tip comes up. So the bar hands it every key.
    function handleMenuKey(key: int): bool {
        if (root.listOpen) {
            root.listWindow?.handleKey(key, false);
            return true;
        }
        const menu = root.activeMenu;
        if (!menu || root.menuFromList)
            return false;
        if (menu.handleKey(key))
            return true;
        if (key === Qt.Key_Escape || key === Qt.Key_Left) {
            root.QsWindow.window?.barKeys?.backTo(root.menuIcon);
            menu.close();
        }
        return true;
    }
    onListOpenChanged: if (!root.listOpen)
        root.listKeyed = false

    // for the tests (BarContent.menuReport): the list's chosen row and part, and the entry chosen in an app's menu
    function menuReport(): var {
        const list = root.listWindow;
        return {
            "list": root.listOpen,
            "row": list?.rows[list.highlight]?.id ?? "",
            "part": list?.part ?? 0,
            "appMenu": root.activeMenu ? root.activeMenu.keyLabel() : null
        };
    }

    // An icon's menu opened by a click holds the grab alone, so a click on the bar beside it closes it. Opened by key,
    // the bar is in the grab too, as it holds the keys for it; a click on the empty bar closes it then (BarContent).
    readonly property bool menuKeyed: root.activeMenu?.keyOpened ?? false
    function closeKeyedMenu(): void {
        if (root.menuKeyed && !root.menuFromList)
            root.closeAll();
    }

    HyprlandFocusGrab {
        id: focusGrab
        active: root.listOpen ? root.listWindow !== null : root.activeMenu !== null
        windows: (root.listOpen ? [root.listWindow, root.QsWindow.window, root.activeMenu] : root.menuKeyed ? [root.QsWindow.window, root.activeMenu] : [root.activeMenu]).filter(w => !!w)
        onCleared: root.closeAll()
    }

    GridLayout {
        id: grid
        columns: root.vertical ? 1 : -1
        rowSpacing: 0
        columnSpacing: 0
        width: root.vertical ? root.width : implicitWidth
        height: root.vertical ? implicitHeight : root.height

        Repeater {
            model: ScriptModel {
                values: root.slots
            }

            // one value for the slot's room and its icon's fade
            delegate: Item {
                id: slot
                objectName: "traySlot"
                required property SystemTrayItem modelData
                readonly property bool present: root.pinnedItems.includes(slot.modelData)
                readonly property Item trayIcon: icon
                property real slotShown: 0
                Behavior on slotShown {
                    animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
                }
                Component.onCompleted: slot.slotShown = Qt.binding(() => slot.present ? 1 : 0)
                // callLater keeps one call per function, so each slot drops through its own
                onSlotShownChanged: if (slot.slotShown === 0 && !slot.present) {
                    const item = slot.modelData;
                    Qt.callLater(() => root.dropSlot(item));
                }

                Layout.fillHeight: !root.vertical
                Layout.fillWidth: root.vertical
                implicitWidth: root.vertical ? icon.implicitWidth : (icon.implicitWidth + root.gap) * slot.slotShown
                implicitHeight: root.vertical ? (icon.implicitHeight + root.gap) * slot.slotShown : icon.implicitHeight

                SysTrayItem {
                    id: icon
                    item: slot.modelData
                    enabled: slot.present
                    opacity: slot.slotShown
                    x: root.vertical ? 0 : (slot.width - root.gap * slot.slotShown - icon.width) / 2
                    y: root.vertical ? (slot.height - root.gap * slot.slotShown - icon.height) / 2 : 0
                    width: root.vertical ? slot.width : icon.implicitWidth
                    height: root.vertical ? icon.implicitHeight : slot.height
                    onMenuOpened: window => root.showMenu(window, false, icon)
                    onMenuClosed: root.activeMenu = null
                }
            }
        }

        Item {
            id: buttonSlot
            property real shown: 0
            Behavior on shown {
                animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
            }
            Component.onCompleted: buttonSlot.shown = Qt.binding(() => root.hasList ? 1 : 0)

            Layout.fillHeight: !root.vertical
            Layout.fillWidth: root.vertical
            implicitWidth: root.vertical ? button.implicitWidth : button.implicitWidth * buttonSlot.shown
            implicitHeight: root.vertical ? button.implicitHeight * buttonSlot.shown : button.implicitHeight

            SysTrayButton {
                id: button
                anchors.centerIn: parent
                vertical: root.vertical
                visible: buttonSlot.shown > 0
                opacity: buttonSlot.shown
                toggled: root.listOpen
                attention: root.attention
                onClicked: root.toggleList()
            }
        }
    }

    Loader {
        id: listLoader
        active: root.listOpen
        sourceComponent: SysTrayList {
            anchorItem: button
            edgeItem: root
            open: root.listOpen
            keyOpened: root.listKeyed
            items: root.unpinnedItems
            vertical: root.vertical
            onDismissed: root.closeAll()
            onBackedOut: {
                root.QsWindow.window?.barKeys?.backTo(button);
                root.closeAll();
            }
            onMenuOpened: window => root.showMenu(window, true)
            onMenuClosed: acted => {
                root.activeMenu = null;
                if (acted)
                    Qt.callLater(root.closeAll);
            }
        }
    }
}
