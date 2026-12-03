import QtQuick
import qs.modules.common

// Every page that exists, built while the island wants its pages (island.pagesLive). One shows at a time, sized
// to its implicit size within maxWidth and maxHeight; it hears opened(arg) and closed(), and takes the focus
// while the island is held.
FocusScope {
    id: root

    required property var island
    property real maxWidth: 0
    property real maxHeight: 0

    readonly property var rows: island.pages.ready()
    property var slots: ({})
    readonly property var available: root.rows.filter(r => {
        const page = root.slots[r.id]?.page;
        return page && page.available !== false;
    })
    readonly property Item current: root.slots[island.page]?.page ?? null
    property string shown: ""
    property int serial: -1

    implicitWidth: root.current ? Math.min(root.current.implicitWidth, root.maxWidth) : 0
    implicitHeight: root.current ? Math.min(root.current.implicitHeight, root.maxHeight) : 0

    function isAvailable(id: string): bool {
        return root.available.some(r => r.id === id);
    }

    function call(page: var, name: string, arg: var): void {
        if (page && typeof page[name] === "function")
            page[name](arg);
    }

    function sync(): void {
        const want = root.island.opened ? root.island.page : "";
        if (want === root.shown && root.serial === root.island.showSerial)
            return;
        if (root.shown !== want)
            root.call(root.slots[root.shown]?.page, "closed");
        root.shown = want;
        root.serial = root.island.showSerial;
        if (want.length > 0)
            root.call(root.slots[want]?.page, "opened", root.island.pageArg);
        root.takeFocus();
    }

    function takeFocus(): void {
        if (!root.island.opened || !root.island.held)
            return;
        const target = root.current?.initialFocusItem ?? null;
        if (target)
            target.forceActiveFocus();
        else
            root.forceActiveFocus();
    }

    Connections {
        target: root.island
        function onShowSerialChanged() {
            root.sync();
        }
        function onOpenedChanged() {
            root.sync();
        }
        function onHeldChanged() {
            root.takeFocus();
        }
    }
    Component.onCompleted: Qt.callLater(root.sync)

    Repeater {
        model: root.rows

        delegate: Item {
            id: slot
            required property var modelData
            readonly property Item page: loader.item
            readonly property bool isCurrent: root.island.page === slot.modelData.id

            width: root.width
            height: root.height
            opacity: slot.isCurrent ? 1 : 0
            visible: opacity > 0
            enabled: slot.isCurrent
            Behavior on opacity {
                animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
            }

            Loader {
                id: loader
                width: Math.min(item?.implicitWidth ?? 0, root.maxWidth)
                height: Math.min(item?.implicitHeight ?? 0, root.maxHeight)
                focus: slot.isCurrent
                active: root.island.pagesLive
                sourceComponent: root.island.pages.component(slot.modelData.id)
                onLoaded: {
                    if ("maxWidth" in item)
                        item.maxWidth = Qt.binding(() => root.maxWidth);
                    if ("maxHeight" in item)
                        item.maxHeight = Qt.binding(() => root.maxHeight);
                    root.slots = Object.assign({}, root.slots, {
                        [slot.modelData.id]: slot
                    });
                }
            }
        }
    }
}
