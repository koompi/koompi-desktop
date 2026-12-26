pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.modules.common
import "../modules/koompi/onScreenKeyboard/layouts.js" as Layouts

/**
 * Exposes the active Hyprland Xkb keyboard layout name and code for indicators.
 */
Singleton {
    id: root
    // You can read these
    property list<string> layoutCodes: []
    property var cachedLayoutCodes: ({})
    property string currentLayoutName: ""
    property string currentLayoutCode: ""
    // For the service
    property var baseLayoutFilePath: "/usr/share/X11/xkb/rules/base.lst"
    property bool needsLayoutRefresh: false
    // The keyboard somebody switched last. Each has a layout of its own.
    property string keyboardName: ""

    // A remote control, wtype and input methods type on a keyboard of their own, which Hyprland
    // calls the main one while it is there. Nobody chose its layout.
    function isVirtual(name: string): bool {
        return name.startsWith("hl-virtual-keyboard");
    }

    // Update the layout code according to the layout name (Hyprland gives the name not the code)
    onCurrentLayoutNameChanged: root.updateLayoutCode()
    function updateLayoutCode() {
        if (cachedLayoutCodes.hasOwnProperty(currentLayoutName)) {
            root.currentLayoutCode = cachedLayoutCodes[currentLayoutName];
        } else {
            getLayoutProc.running = true;
        }
    }

    // Get the layout code from the base.lst file by grabbing the line with the current layout name
    Process {
        id: getLayoutProc
        command: ["cat", root.baseLayoutFilePath]

        stdout: StdioCollector {
            id: layoutCollector

            onStreamFinished: {
                const lines = layoutCollector.text.split("\n");
                const targetDescription = root.currentLayoutName;
                const foundLine = lines.find(line => {
                    // Skip comment lines and empty lines
                    if (!line.trim() || line.trim().startsWith('!'))
                        return false;

                    // Match layout: (whitespace + ) key + whitespace + description
                    const matchLayout = line.match(/^\s*(\S+)\s+(.+)$/);
                    if (matchLayout && matchLayout[2] === targetDescription) {
                        root.cachedLayoutCodes[matchLayout[2]] = matchLayout[1];
                        root.currentLayoutCode = matchLayout[1];
                        return true;
                    }

                    // Match variant: (whitespace + ) variant + whitespace + key + whitespace + description
                    const matchVariant = line.match(/^\s*(\S+)\s+(\S+)\s+(.+)$/);
                    if (matchVariant && matchVariant[3] === targetDescription) {
                        const complexLayout = matchVariant[2] + matchVariant[1];
                        root.cachedLayoutCodes[matchVariant[3]] = complexLayout;
                        root.currentLayoutCode = complexLayout;
                        return true;
                    }
                    
                    return false;
                });
            }
        }
    }

    // Find out available layouts and current active layout. Should only be necessary on init
    Process {
        id: fetchLayoutsProc
        running: true
        command: ["hyprctl", "-j", "devices"]

        stdout: StdioCollector {
            id: devicesCollector
            onStreamFinished: {
                const keyboards = JSON.parse(devicesCollector.text)["keyboards"].filter(kb => !root.isVirtual(kb.name));
                const hyprlandKeyboard = keyboards.find(kb => kb.name === root.keyboardName) ?? keyboards.find(kb => kb.main === true) ?? keyboards[0];
                if (!hyprlandKeyboard)
                    return;
                // "layout:variant", the form base.lst yields below, so a variant layout equals currentLayoutCode
                const variants = (hyprlandKeyboard["variant"] ?? "").split(",");
                root.layoutCodes = hyprlandKeyboard["layout"].split(",").map((code, i) => {
                    const variant = (variants[i] ?? "").trim();
                    return variant.length > 0 ? `${code.trim()}:${variant}` : code.trim();
                });
                root.currentLayoutName = hyprlandKeyboard["active_keymap"];
            }
        }
    }

    // Update the layout name when it changes
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            root.hear(event.name, event.data);
        }
    }

    function hear(event: string, data: string): void {
        if (event === "activelayout") {
            // "at-translated-set-2-keyboard,English (UK, Dvorak)": only the first comma splits
            const comma = data.indexOf(",");
            const keyboard = data.substring(0, comma);
            if (root.isVirtual(keyboard)) return;
            root.keyboardName = keyboard;

            if (root.needsLayoutRefresh) {
                root.needsLayoutRefresh = false;
                fetchLayoutsProc.running = true;
            }

            // If there's only one layout, the updated layout is always the same
            if (root.layoutCodes.length <= 1) return;

            // Update when layout might have changed
            root.currentLayoutName = data.substring(comma + 1);

            // Update layout for on-screen keyboard (osk)
            if (Layouts.byName.hasOwnProperty(root.currentLayoutName)) {
                Config.options.osk.layout = root.currentLayoutName;
            }
        } else if (event === "configreloaded") {
            // Mark layout code list to be updated when config is reloaded
            root.needsLayoutRefresh = true;
        }
    }
}
