import QtQuick
import Quickshell

// The column's frame times, for the tests (IPC launchpad frames): with KOOMPI_LAUNCHPAD_FRAMES=1 in the shell's
// environment, each frame its window drew since it last came out as "ms since it came out:gap since the frame before",
// and the moments it came out ("open"), the first thing was typed ("key") and the first rows for it were there
// ("rows") as "name@ms". Unset, it records nothing.
Item {
    id: root

    required property bool listing
    required property int rows
    readonly property bool on: Quickshell.env("KOOMPI_LAUNCHPAD_FRAMES") === "1"
    property string text: ""
    property var log: []
    property double opened: 0
    property double last: 0
    property bool typed: false
    property bool drawn: false

    function write(entry: string): void {
        root.log.push(entry);
        if (root.log.length > 400)
            root.log.shift();
        root.text = root.log.join(" ");
    }

    function start(): void {
        if (!root.on)
            return;
        root.log = [];
        root.typed = false;
        root.drawn = false;
        root.opened = Date.now();
        root.last = root.opened;
        root.write("open@0");
    }

    onListingChanged: {
        if (root.on && root.listing && !root.typed) {
            root.typed = true;
            root.write(`key@${Date.now() - root.opened}`);
        }
    }
    onRowsChanged: {
        if (root.on && root.typed && !root.drawn && root.rows > 0) {
            root.drawn = true;
            root.write(`rows@${Date.now() - root.opened}`);
        }
    }

    Connections {
        target: root.on ? root.Window.window : null
        function onFrameSwapped() {
            const now = Date.now();
            root.write(`${now - root.opened}:${now - root.last}`);
            root.last = now;
        }
    }
}
