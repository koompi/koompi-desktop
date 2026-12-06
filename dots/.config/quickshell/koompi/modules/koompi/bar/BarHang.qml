import QtQuick

// what a surface hanging flush from a bar carries: while it is `out` it is on the bar's BarFloor (the bar window's
// barFloor), with the band it covers, `top` to `bottom` in px from the screen's top. A bar with no floor (the vertical
// bar) takes nothing.
QtObject {
    id: root

    // the bar window it hangs from, or null
    property var bar: null
    property bool out: false
    property real top: 0
    property real bottom: 0

    property var _on: null

    function sync(): void {
        const floor = root.out ? (root.bar?.barFloor ?? null) : null;
        if (floor === root._on)
            return;
        root.leave();
        root._on = floor;
        floor?.add(root);
    }
    function leave(): void {
        const was = root._on;
        root._on = null;
        // a bar going away takes its floor with it
        if (was && typeof was.remove === "function")
            was.remove(root);
    }

    onBarChanged: root.sync()
    onOutChanged: root.sync()
    Component.onCompleted: root.sync()
    Component.onDestruction: root.leave()
}
