import qs
import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// The apps column: one column at the screen's top left, the bar's surface grown down under its logo, and the desktop's
// one search. Every door opens this one: the logo, a tap of Super, Super+V and Super+. on their scopes, the four-finger
// spread and close (hypr/hyprland/general.lua), the shortcuts below and IPC.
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
        // grid, list or emoji
        readonly property string mode: surface.item?.mode ?? ""
        readonly property real listed: surface.item?.listed ?? 0
        readonly property string frames: surface.item?.frames ?? ""

        function toggle(): void {
            LaunchpadState.toggle(null);
        }
        function open(): void {
            LaunchpadState.open(null);
        }
        function close(): void {
            LaunchpadState.close();
        }
        function clipboard(): void {
            LaunchpadState.toggleScope(Config.options.search.prefix.clipboard);
        }
        function emoji(): void {
            LaunchpadState.toggleScope(Config.options.search.prefix.emojis);
        }
        // where the keys are, as JSON, for the tests
        function keys(): string {
            return JSON.stringify(surface.item?.keyState() ?? {});
        }
    }

    // a door by its shortcut name; the old Search names stay for binds written before the column was the one search
    component Door: GlobalShortcut {
        property var run: () => {}
        onPressed: run()
    }

    Door {
        name: "launchpadToggle"
        description: "Toggles the apps column under the bar's logo"
        run: () => LaunchpadState.toggle(null)
    }
    // Open and close are separate so the pinch-in / pinch-out pair is not a
    // toggle: pinching in twice should leave it open, not flap it shut.
    Door {
        name: "launchpadOpen"
        description: "Opens the apps column under the bar's logo"
        run: () => LaunchpadState.open(null)
    }
    Door {
        name: "launchpadClose"
        description: "Closes the apps column"
        run: () => LaunchpadState.close()
    }
    Door {
        name: "launchpadClipboard"
        description: "Toggles the apps column on clipboard history"
        run: () => LaunchpadState.toggleScope(Config.options.search.prefix.clipboard)
    }
    Door {
        name: "overviewClipboardToggle"
        description: "Old name of launchpadClipboard"
        run: () => LaunchpadState.toggleScope(Config.options.search.prefix.clipboard)
    }
    Door {
        name: "launchpadEmoji"
        description: "Toggles the apps column on emoji"
        run: () => LaunchpadState.toggleScope(Config.options.search.prefix.emojis)
    }
    Door {
        name: "overviewEmojiToggle"
        description: "Old name of launchpadEmoji"
        run: () => LaunchpadState.toggleScope(Config.options.search.prefix.emojis)
    }
    Door {
        name: "searchToggle"
        description: "Old name of launchpadToggle, on the focused screen"
        run: () => LaunchpadState.tap()
    }

    // A tap of Super. GlobalShortcut.onReleased fires whether or not another key went down while Super was held, so
    // hyprland/keybinds.lua gives every Super chord a companion bind on searchToggleReleaseInterrupt, which disarms it.
    component Tap: GlobalShortcut {
        onPressed: GlobalStates.superReleaseMightTrigger = true
        onReleased: {
            if (!GlobalStates.superReleaseMightTrigger) {
                GlobalStates.superReleaseMightTrigger = true;
                return;
            }
            LaunchpadState.tap();
        }
    }
    Tap {
        name: "launchpadToggleRelease"
        description: "Toggles the apps column when Super is let go alone"
    }
    Tap {
        name: "searchToggleRelease"
        description: "Old name of launchpadToggleRelease"
    }
    GlobalShortcut {
        name: "searchToggleReleaseInterrupt"
        description: "Another key went down with Super: letting it go does not toggle the apps column"
        onPressed: GlobalStates.superReleaseMightTrigger = false
    }
}
