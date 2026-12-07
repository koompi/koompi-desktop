pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland

/**
 * Whether a screen shows a fullscreen window over the bar: the one answer the island, the apps column and the right
 * panel read, each for the screen it is on (never a window's own `screen`: see Island.qml).
 * A window is over the bar when Hyprland holds it fullscreen (Super+F, or the app's own request) on what that screen
 * shows: its workspace, or the special workspace shown over it (a scratchpad: Telegram, WhatsApp). Maximized (Super+D)
 * keeps the bar, and client-only fullscreen (Super+Alt+F) keeps the window in its tile; Hyprland calls neither
 * fullscreen in the window's toplevel state, so neither counts. A special workspace that is hidden shows nothing.
 * Quickshell 0.3.2 reads no activespecial event: a monitor's activeWorkspace is always the workspace under a special
 * one. The special workspace a screen shows is Hyprland's own monitor list, asked again each time one is shown or
 * hidden, and goes by name: Hyprland 0.57 gives a special workspace no id. The bar's glass reads it too (BarUnder).
 */
Singleton {
    id: root

    // the name of the special workspace shown over the screen's own, "" when none
    function special(screen: var): string {
        return Hyprland.monitorFor(screen)?.lastIpcObject?.specialWorkspace?.name ?? "";
    }

    function covers(screen: var): bool {
        const monitor = Hyprland.monitorFor(screen);
        if (!monitor)
            return false;
        const special = root.special(screen);
        const shown = [monitor.activeWorkspace];
        if (special.length > 0)
            shown.push(Hyprland.workspaces.values.find(ws => ws.name === special));
        return shown.some(ws => ws?.toplevels.values.some(w => w.wayland?.fullscreen) ?? false);
    }

    Connections {
        target: Hyprland
        function onRawEvent(event: var): void {
            if (event.name === "activespecial")
                Hyprland.refreshMonitors();
        }
    }
}
