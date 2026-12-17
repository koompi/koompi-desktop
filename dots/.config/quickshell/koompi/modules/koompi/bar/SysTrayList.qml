pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// a layer, not a popup: it draws its glass from the wallpaper, as the bar does (BarGlass)
PanelWindow {
    id: list

    required property Item anchorItem
    required property Item edgeItem
    required property bool open
    property var items: []
    property bool vertical: false
    property var bar: list.anchorItem.QsWindow.window
    property int highlight: -1

    // rows trail the apps a turn, so no row is destroyed under the click that removed its app
    property var rows: []
    onItemsChanged: Qt.callLater(list.syncRows)

    signal dismissed
    signal menuOpened(var window)
    signal menuClosed(bool acted)
    // Escape: closed by key, the bar's keys come back to its button (SysTray)
    signal backedOut

    // opened by the bar's keys: the first row is chosen
    property bool keyOpened: false
    // which part of the chosen row Tab is on: the row, its Pin, its Menu (SysTrayListRow)
    property int part: 0
    onHighlightChanged: list.part = 0

    // the bar's own surface as it draws it, in its colours: the list is the bar grown down, so there is no line where
    // they meet
    BarCutFill {
        id: cut
        screen: list.screen
        flush: true
        top: list.placedY
        bottom: list.placedY + list.implicitHeight
    }
    readonly property BarScheme scheme: cut.scheme
    readonly property color surface: cut.color

    readonly property bool atEnd: Config.options.bar.bottom
    // read once at open: nothing under an open list moves
    readonly property rect anchorRect: list.onScreen(list.anchorItem)
    readonly property rect edgeRect: list.onScreen(list.edgeItem)
    readonly property int placedX: {
        const w = list.implicitWidth, right = list.screen?.width ?? 0;
        if (list.vertical)
            return Math.round(list.atEnd ? list.edgeRect.x - w : list.edgeRect.x + list.edgeRect.width);
        return Math.round(Math.max(0, Math.min(list.anchorRect.x + list.anchorRect.width - w, right - w)));
    }
    readonly property int placedY: {
        const h = list.implicitHeight, bottom = list.screen?.height ?? 0;
        if (list.vertical)
            return Math.round(Math.max(0, Math.min(list.anchorRect.y, bottom - h)));
        return Math.round(list.atEnd ? list.edgeRect.y - h : list.edgeRect.y + list.edgeRect.height);
    }

    function onScreen(item: Item): rect {
        const host = item.QsWindow.window;
        const at = item.mapToItem(null, 0, 0);
        const x = list.vertical && list.atEnd ? (list.screen?.width ?? 0) - host.width : 0;
        const y = !list.vertical && list.atEnd ? (list.screen?.height ?? 0) - host.height : 0;
        return Qt.rect(x + at.x, y + at.y, item.width, item.height);
    }

    screen: list.bar?.screen ?? null
    anchors {
        left: true
        top: true
    }
    margins {
        left: list.placedX
        top: list.placedY
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:barMenu"
    WlrLayershell.layer: WlrLayer.Overlay
    // OnDemand, as the bar's other menus: Exclusive breaks click-outside-to-close
    WlrLayershell.keyboardFocus: list.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "transparent"

    // the border on the edge shared with the bar falls outside the window (GlobalMenuPopup)
    implicitWidth: background.implicitWidth - (list.vertical ? 1 : 0)
    implicitHeight: background.implicitHeight - (list.vertical ? 0 : 1)

    function syncRows() {
        if (appMenu.active && !list.items.includes(appMenu.trayItem))
            list.closeMenu();
        const kept = list.rows[list.highlight] ?? null;
        list.rows = Array.from(list.items);
        const at = kept ? list.rows.indexOf(kept) : -1;
        list.highlight = at >= 0 ? at : Math.min(list.highlight, list.rows.length - 1);
    }

    function trigger(index: int): void {
        const item = list.rows[index];
        if (!item)
            return;
        if (item.onlyMenu && item.hasMenu)
            return list.openMenu(index);
        item.activate();
        list.dismissed();
    }

    function pin(index: int): void {
        const id = list.rows[index]?.id;
        if (id !== undefined)
            Qt.callLater(() => TrayService.togglePin(id));
    }

    function openMenu(index: int, byKey: bool): void {
        const item = list.rows[index];
        if (!item?.hasMenu)
            return;
        const again = appMenu.active && appMenu.trayItem === item;
        list.closeMenu();
        if (again)
            return;
        list.highlight = index;
        appMenu.keyed = byKey === true;
        appMenu.trayItem = item;
        appMenu.row = rowRepeater.itemAt(index);
        appMenu.active = true;
    }

    function closeMenu(): void {
        if (!appMenu.item) {
            appMenu.active = false;
            return;
        }
        appMenu.keepList = true;
        appMenu.item.close();
    }

    function moveHighlight(step: int): void {
        const count = list.rows.length;
        if (count > 0)
            list.highlight = list.highlight < 0 ? (step > 0 ? 0 : count - 1) : (list.highlight + step + count) % count;
    }

    // Up and Down choose a row, Enter or Space opens its app, Right opens its menu (keys go on to it; Left or Escape
    // there come back), Tab and Shift+Tab step to the row's Pin and Menu buttons, Escape closes the list and the
    // bar's keys come back to its button.
    function handleKey(key: int, shift: bool): bool {
        if (appMenu.active) {
            if (appMenu.item?.handleKey(key))
                return true;
            if (key === Qt.Key_Escape || key === Qt.Key_Left)
                list.closeMenu();
            return true;
        }
        if (key === Qt.Key_Escape) {
            list.backedOut();
            return true;
        }
        if (key === Qt.Key_Up || key === Qt.Key_Down) {
            list.part = 0;
            list.moveHighlight(key === Qt.Key_Up ? -1 : 1);
            return true;
        }
        if (key === Qt.Key_Tab || key === Qt.Key_Backtab) {
            const parts = list.rows[list.highlight]?.hasMenu ? 3 : 2;
            if (list.highlight < 0)
                list.moveHighlight(1);
            else
                list.part = (list.part + (key === Qt.Key_Backtab || shift ? parts - 1 : 1)) % parts;
            return true;
        }
        if (list.highlight < 0)
            return false;
        if (key === Qt.Key_Right) {
            list.openMenu(list.highlight, true);
            return true;
        }
        if (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space) {
            if (list.part === 1)
                list.pin(list.highlight);
            else if (list.part === 2)
                list.openMenu(list.highlight, true);
            else
                list.trigger(list.highlight);
            return true;
        }
        return false;
    }

    // one value opens it, as the bar's menus: the rows fade in and the piece settles
    property real shown: 0
    Behavior on shown {
        NumberAnimation {
            duration: Appearance.animationDuration.snap
            easing.type: Easing.OutCubic
        }
    }
    Component.onCompleted: {
        list.rows = Array.from(list.items);
        list.shown = 1;
        if (list.keyOpened)
            list.moveHighlight(1);
    }

    Item {
        id: keyReceiver
        anchors.fill: parent
        focus: true
        Component.onCompleted: keyReceiver.forceActiveFocus(Qt.TabFocusReason)
        Keys.onPressed: event => {
            if (list.handleKey(event.key, (event.modifiers & Qt.ShiftModifier) !== 0))
                event.accepted = true;
        }
    }

    Loader {
        id: appMenu
        property var trayItem: null
        property Item row: null
        property bool keepList: false
        property bool keyed: false
        readonly property int side: list.vertical && !list.atEnd ? Edges.Right : Edges.Left
        active: false
        sourceComponent: SysTrayMenu {
            trayItemMenuHandle: appMenu.trayItem?.menu ?? null
            trayItemId: appMenu.trayItem?.id ?? ""
            scheme: list.scheme
            fill: list.surface
            keyOpened: appMenu.keyed
            anchor {
                window: list
                item: appMenu.row
                edges: appMenu.side | (list.atEnd && !list.vertical ? Edges.Bottom : Edges.Top)
                gravity: appMenu.side | (list.atEnd && !list.vertical ? Edges.Top : Edges.Bottom)
            }
            Component.onCompleted: this.open()
            onMenuOpened: window => list.menuOpened(window)
            onMenuClosed: {
                const acted = !appMenu.keepList;
                appMenu.keepList = false;
                list.menuClosed(acted);
                appMenu.active = false;
            }
        }
    }

    Rectangle {
        id: background
        objectName: "trayListGlass"
        readonly property real innerPadding: 4 // the bar menus' (GlobalMenuPopup)
        readonly property bool squareTop: !list.vertical && !list.atEnd
        readonly property bool squareBottom: !list.vertical && list.atEnd
        readonly property bool squareLeft: list.vertical && !list.atEnd
        readonly property bool squareRight: list.vertical && list.atEnd

        x: background.squareLeft ? -1 : 0
        y: background.squareTop ? -1 : 0
        width: implicitWidth
        height: implicitHeight
        color: "transparent"
        clip: true

        implicitWidth: Math.ceil(Math.max(200, rowColumn.implicitWidth + innerPadding * 2)) // 200: one short name still reads as a list
        implicitHeight: Math.ceil(rowColumn.implicitHeight + innerPadding * 2)

        BarGlassCard {
            anchors.fill: parent
            readonly property real r: Appearance.rounding.small
            topLeftRadius: background.squareTop || background.squareLeft ? 0 : r
            topRightRadius: background.squareTop || background.squareRight ? 0 : r
            bottomLeftRadius: background.squareBottom || background.squareLeft ? 0 : r
            bottomRightRadius: background.squareBottom || background.squareRight ? 0 : r
            color: list.surface
            border.color: list.scheme.lightText ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.16)
            at: Qt.point(list.placedX + background.x, list.placedY + background.y)
        }

        // the glass is there at once, only the rows fade
        scale: Appearance.reduceMotion ? 1 : 0.975 + 0.025 * list.shown
        transformOrigin: list.vertical ? (list.atEnd ? Item.TopRight : Item.TopLeft) : (list.atEnd ? Item.BottomRight : Item.TopRight)

        ColumnLayout {
            id: rowColumn
            objectName: "trayListRows"
            anchors {
                fill: parent
                margins: background.innerPadding
            }
            spacing: 0
            opacity: list.shown

            Repeater {
                id: rowRepeater
                model: ScriptModel {
                    values: list.rows
                }

                delegate: SysTrayListRow {
                    required property var modelData
                    required property int index

                    objectName: "trayRow"
                    item: modelData
                    scheme: list.scheme
                    Layout.fillWidth: true
                    keyHighlighted: list.highlight === index
                    keys: keyReceiver
                    keyPart: list.highlight === index ? list.part : 0
                    menuColumn: list.rows.some(i => i?.hasMenu)
                    tipEdges: list.vertical && list.atEnd ? Edges.Left : Edges.Right

                    onEntered: list.highlight = index
                    onTriggered: list.trigger(index)
                    onMenuRequested: list.openMenu(index)
                    onPinRequested: list.pin(index)
                }
            }
        }
    }
}
