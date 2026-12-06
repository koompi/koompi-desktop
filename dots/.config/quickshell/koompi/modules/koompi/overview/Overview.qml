import qs
import qs.modules.common
import qs.modules.koompi.launchpad
import Quickshell
import Quickshell.Io

// The workspace grid (Super+Tab). Search is the apps column now (modules/koompi/launchpad); the "search" IPC target
// stays for scripts written before, each call going to the surface that owns it.
Scope {
    id: overviewScope

    OverviewPanel {
        id: overviewPanel
    }

    IpcHandler {
        target: "search"

        function toggle() {
            LaunchpadState.tap();
        }
        function workspacesToggle() {
            overviewPanel.toggle();
        }
        function close() {
            LaunchpadState.close();
        }
        function open() {
            LaunchpadState.open(null);
        }
        function toggleReleaseInterrupt() {
            GlobalStates.superReleaseMightTrigger = false;
        }
        function clipboardToggle() {
            LaunchpadState.toggleScope(Config.options.search.prefix.clipboard);
        }
    }
}
