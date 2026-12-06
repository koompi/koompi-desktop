pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs
import qs.services
import qs.modules.common

// Where the apps card is and how big, for every door: the bar's logo asks for its own screen, the gesture, the
// shortcuts, IPC and the tour for the focused one. GlobalStates.launchpadOpen stays the one flag; this takes the screen
// when it turns on, before `wanted` follows it, so the card's window is never built on one screen and moved to another.
Singleton {
    id: root

    // the screen the card is on, or was last on; held while it is open, so focus moving elsewhere leaves it where it is
    property var screen: null
    // the flag, a beat behind GlobalStates so the screen is already set when the window reads it
    readonly property bool wanted: root._wanted
    property bool _wanted: false
    property var _requested: null
    // asked for on another screen while open: the card goes back first, then comes out there
    property var _next: null
    // what the field holds as the column comes out: a scope's sigil (Super+V, Super+.), else nothing
    property string query: ""

    // as big as choosing an app needs, as a column: 4 icons wide on every screen, the right panel's mirror (436 px to
    // its 420), and 5 tall, 4 on a screen under 1000 px tall so it ends well above the bottom of a 768 px one
    readonly property bool compact: (root.screen?.height ?? 1200) < 1000
    readonly property int columns: 4
    readonly property int rows: root.compact ? 4 : 5

    function focusedScreen(): var {
        return Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0] ?? null;
    }

    function open(screen: var, query = ""): void {
        if (GlobalStates.launchpadOpen) {
            if (screen && screen.name !== root.screen?.name) {
                root._next = screen;
                GlobalStates.launchpadOpen = false;
            }
            return;
        }
        root._requested = screen ?? null;
        root.query = query;
        GlobalStates.launchpadOpen = true;
    }

    function close(): void {
        root._next = null;
        GlobalStates.launchpadOpen = false;
    }

    // a logo opens it on its own screen and, pressed again there, closes it
    function toggle(screen: var): void {
        if (GlobalStates.launchpadOpen && (!screen || screen.name === root.screen?.name))
            root.close();
        else
            root.open(screen);
    }

    // a tap of Super, and Search's old toggle: on the focused screen, as the logo there would
    function tap(): void {
        root.toggle(root.focusedScreen());
    }

    // Super+V and Super+.: the column on that scope, or that scope closed; the other one switches scope in place
    function toggleScope(prefix: string): void {
        if (GlobalStates.launchpadOpen && LauncherSearch.query.startsWith(prefix))
            root.close();
        else if (GlobalStates.launchpadOpen)
            LauncherSearch.query = prefix;
        else
            root.open(root.focusedScreen(), prefix);
    }

    // the window is gone from the old screen: come out on the one asked for, unless another surface came out meanwhile
    function gone(): void {
        const next = root._next;
        root._next = null;
        if (next && !GlobalStates.launchpadOpen && !GlobalStates.islandOpen && (!GlobalStates.sidebarRightOpen || Persistent.states.sidebar.pinned))
            root.open(next);
    }

    Connections {
        target: GlobalStates
        function onLaunchpadOpenChanged() {
            if (GlobalStates.launchpadOpen) {
                root.screen = root._requested ?? root.focusedScreen();
                root._requested = null;
            } else {
                root.query = "";
            }
            root._wanted = GlobalStates.launchpadOpen;
        }
    }
}
