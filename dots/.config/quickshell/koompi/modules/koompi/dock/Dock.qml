import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs
import qs.services
import qs.modules.common

// The dock: a tab at the bottom edge of each screen that grows, on a click or its key, into one row of the kept apps
// and the running ones. GlobalStates.dockOpen is its one flag, `screen` the screen it is open on.
Scope {
    id: root

    readonly property bool allowed: Config.options.island.dock.enable && !GlobalStates.screenLocked
    readonly property bool opened: GlobalStates.dockOpen
    property var screen: null
    // opened by its key: the ring shows from the start
    property bool keyed: false
    // the dock's apps from the start, so the launch counts are read before the first open seeds from them
    readonly property var usage: DockApps.usage

    function focusedScreen(): var {
        return Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0] ?? null;
    }

    function open(screen: var, keyed: bool): void {
        if (!root.allowed)
            return;
        root.screen = screen ?? root.focusedScreen();
        root.keyed = keyed;
        DockApps.prepare();
        GlobalStates.dockOpen = true;
    }

    function close(): void {
        GlobalStates.dockOpen = false;
    }

    // a tab opens it on its own screen and, pressed again there, closes it; its key, on the focused screen
    function toggle(screen: var, keyed: bool): void {
        if (root.opened && (!screen || screen.name === root.screen?.name))
            root.close();
        else
            root.open(screen, keyed);
    }

    function windowOn(name: string): var {
        return docks.instances.find(w => w.modelData?.name === name) ?? null;
    }

    onAllowedChanged: {
        if (!root.allowed)
            root.close();
    }

    Variants {
        id: docks
        model: root.allowed ? Quickshell.screens : []
        delegate: DockWindow {
            dock: root
        }
    }

    IpcHandler {
        target: "dock"

        // open, else the focused screen's tab
        readonly property string state: root.opened ? "open" : (root.windowOn(root.focusedScreen()?.name ?? "") ? "tab" : "none")
        readonly property string screen: root.opened ? (root.screen?.name ?? "") : ""
        // the pointer on the focused screen's tab, which lifts it
        readonly property bool lifted: root.windowOn(root.focusedScreen()?.name ?? "")?.lifted ?? false
        readonly property bool seeded: Config.options.island.dock.seeded
        // read by tests/test_dock.sh
        readonly property string kept: JSON.stringify(Array.from(Config.options.island.dock.kept))

        function toggle(): void {
            root.toggle(null, true);
        }
        function open(): void {
            root.open(null, true);
        }
        function close(): void {
            root.close();
        }
        // the row as it is: each app's id, whether kept, running and focused, and its centre on the screen
        function items(): string {
            const win = root.windowOn(root.screen?.name ?? "");
            return JSON.stringify(DockApps.rows.map((r, i) => {
                const at = win?.row?.centreOf(i) ?? Qt.point(-1, -1);
                return {
                    "id": r.id,
                    "kept": r.kept,
                    "running": r.windows.length > 0,
                    "focused": r.focused,
                    "x": Math.round(at.x + (win?.modelData?.x ?? 0)),
                    "y": Math.round(at.y + (win?.modelData?.height ?? 0) - (win?.height ?? 0) + (win?.modelData?.y ?? 0))
                };
            }));
        }
        // where the keys are: the ringed icon's index, -1 when no key has been pressed
        function keys(): int {
            const win = root.windowOn(root.screen?.name ?? "");
            return win?.keyed ? win.keyIndex : -1;
        }
    }

    GlobalShortcut {
        name: "dockToggle"
        description: "Toggles the dock at the bottom of the focused screen"
        onPressed: root.toggle(root.focusedScreen(), true)
    }
}
