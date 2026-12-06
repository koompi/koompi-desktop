import qs
import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// The apps card: one card at the screen's top left, the bar's surface grown down under its logo. Every door opens this
// one: the logo, the four-finger spread and close (hypr/hyprland/general.lua), the shortcuts below and IPC.
Scope {
    id: launchpadScope
    readonly property bool built: surface.item !== null
    // the card's window while it is built, for the tests (tests/test_launcher_card.sh's probe)
    readonly property var window: surface.item

    LazySurface {
        id: surface
        open: LaunchpadState.wanted

        component: LaunchpadWindow {}
    }

    IpcHandler {
        target: "launchpad"

        // read by tests/test_launcher_card.sh
        readonly property bool opened: GlobalStates.launchpadOpen
        readonly property string screen: LaunchpadState.screen?.name ?? ""
        readonly property bool attached: surface.item?.attached ?? false
        readonly property real reveal: surface.item?.reveal ?? 0
        readonly property string card: surface.item?.cardGeometry ?? ""
        readonly property string grid: `${LaunchpadState.columns}x${LaunchpadState.rows}`
        readonly property bool searching: surface.item?.searching ?? false
        readonly property string query: surface.item?.query ?? ""

        function toggle(): void {
            LaunchpadState.toggle(null);
        }
        function open(): void {
            LaunchpadState.open(null);
        }
        function close(): void {
            LaunchpadState.close();
        }
    }

    GlobalShortcut {
        name: "launchpadToggle"
        description: "Toggles the apps card under the bar's logo"

        onPressed: LaunchpadState.toggle(null)
    }

    // Open and close are separate so the pinch-in / pinch-out pair is not a
    // toggle: pinching in twice should leave it open, not flap it shut.
    GlobalShortcut {
        name: "launchpadOpen"
        description: "Opens the apps card under the bar's logo"

        onPressed: LaunchpadState.open(null)
    }

    GlobalShortcut {
        name: "launchpadClose"
        description: "Closes the apps card"

        onPressed: LaunchpadState.close()
    }
}
