pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

// a layer, not a popup: hyprland blurs a layer from the wallpaper, as it blurs the bar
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

    BarScheme {
        id: ownScheme
    }
    readonly property BarScheme scheme: list.bar?.barScheme ?? ownScheme

    // the bar's glass, its tint raised for the band under the list (GlobalMenuPopup)
    readonly property color surface: {
        const glass = list.bar?.barGlass ?? null;
        if (!glass) {
            const solid = list.bar?.barSurface ?? Appearance.colors.colBarBackground;
            return solid.a > 0 ? solid : Appearance.colors.colBarBackground;
        }
        const height = list.screen?.height || 1;
        const tiles = BarTone.under(list.bar.barWallpaper, list.placedY / height, (list.placedY + list.implicitHeight) / height);
        return ColorUtils.applyAlpha(list.scheme.glass, tiles ? list.scheme.tintOver(tiles, glass.tint) : 1);
    }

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

    function openMenu(index: int): void {
        const item = list.rows[index];
        if (!item?.hasMenu)
            return;
        const again = appMenu.active && appMenu.trayItem === item;
        list.closeMenu();
        if (again)
            return;
        list.highlight = index;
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

    function handleKey(key: int): bool {
        if (key === Qt.Key_Escape) {
            if (appMenu.active)
                list.closeMenu();
            else
                list.dismissed();
            return true;
        }
        if (appMenu.active)
            return false;
        if (key === Qt.Key_Up || key === Qt.Key_Down) {
            list.moveHighlight(key === Qt.Key_Up ? -1 : 1);
            return true;
        }
        if ((key === Qt.Key_Return || key === Qt.Key_Enter) && list.highlight >= 0) {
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
    }

    Item {
        id: keyReceiver
        anchors.fill: parent
        focus: true
        Component.onCompleted: keyReceiver.forceActiveFocus()
        Keys.onPressed: event => {
            if (list.handleKey(event.key))
                event.accepted = true;
        }
    }

    Loader {
        id: appMenu
        property var trayItem: null
        property Item row: null
        property bool keepList: false
        readonly property int side: list.vertical && !list.atEnd ? Edges.Right : Edges.Left
        active: false
        sourceComponent: SysTrayMenu {
            trayItemMenuHandle: appMenu.trayItem?.menu ?? null
            trayItemId: appMenu.trayItem?.id ?? ""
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
        color: list.surface
        radius: Appearance.rounding.small
        topLeftRadius: background.squareTop || background.squareLeft ? 0 : radius
        topRightRadius: background.squareTop || background.squareRight ? 0 : radius
        bottomLeftRadius: background.squareBottom || background.squareLeft ? 0 : radius
        bottomRightRadius: background.squareBottom || background.squareRight ? 0 : radius
        border.width: 1
        border.color: list.scheme.lightText ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.16)
        clip: true

        implicitWidth: Math.max(200, rowColumn.implicitWidth + innerPadding * 2) // 200: one short name still reads as a list
        implicitHeight: rowColumn.implicitHeight + innerPadding * 2

        // hyprland blurs no pixel under 0.2 alpha: the glass is there at once, only the rows fade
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
                    menuColumn: list.rows.some(i => i?.hasMenu)

                    onEntered: list.highlight = index
                    onTriggered: list.trigger(index)
                    onMenuRequested: list.openMenu(index)
                    onPinRequested: list.pin(index)
                }
            }
        }
    }
}
