pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.services

// File, Edit, View and Help for an app that exports no menu of its own, as every Mac app has them, around our Window
// (AppWindowMenus). Each item sends the app the chord it shows, letters and digits by key code so a layout without
// Latin letters still has them, once the menu has let go of the keyboard (Cliphist.sendWhenBack). A terminal, or a
// window no desktop entry claims, gets no Undo, Cut or Select All: in a shell Ctrl+Z, Ctrl+X and Ctrl+A are not those.
QtObject {
    id: root

    // the window the menus act on (AppWindowMenus.target), and whether the menu has let go of the keyboard yet
    property var target: null
    property var released: () => true

    readonly property string appClass: root.target?.class ?? ""
    // heuristicLookup("") answers with an arbitrary entry
    readonly property var entry: root.appClass ? DesktopEntries.heuristicLookup(root.appClass) : null
    readonly property bool terminal: !root.entry || (root.entry.categories ?? []).indexOf("TerminalEmulator") >= 0 || Cliphist.terminalClass.test(root.appClass)
    // kitty's zoom chords are Ctrl+Shift ones (kitty.conf: kitty_mod+equal, kitty_mod+minus, kitty_mod+backspace)
    readonly property bool kitty: /^kitty$/i.test(root.appClass)

    // [mods, xkb key code, what the shortcut column shows]
    readonly property var chords: {
        const zoom = root.kitty ? ["CTRL SHIFT", "Ctrl+Shift+"] : ["CTRL", "Ctrl+"];
        const copy = root.terminal ? ["CTRL SHIFT", "Ctrl+Shift+"] : ["CTRL", "Ctrl+"];
        return {
            "undo": ["CTRL", 52, "Ctrl+Z"],
            "cut": ["CTRL", 53, "Ctrl+X"],
            "copy": [copy[0], 54, copy[1] + "C"],
            "paste": [copy[0], 55, copy[1] + "V"],
            "selectall": ["CTRL", 38, "Ctrl+A"],
            "zoomin": [zoom[0], 21, zoom[1] + "="],
            "zoomout": [zoom[0], 20, zoom[1] + "-"],
            "actualsize": root.kitty ? ["CTRL SHIFT", 22, "Ctrl+Shift+Backspace"] : ["CTRL", 19, "Ctrl+0"]
        };
    }

    readonly property var menus: ["file", "edit", "view", "help"]

    function top(name: string, label: string): var {
        return {
            "id": "ours:" + name,
            "ours": name,
            "label": label,
            "enabled": true
        };
    }

    // the row for an app with no titles of its own: Window, when there is one, before Help
    function titles(windowTitle): var {
        const head = [root.top("file", Translation.tr("File")), root.top("edit", Translation.tr("Edit")), root.top("view", Translation.tr("View"))];
        return head.concat(windowTitle ? [windowTitle] : [], [root.top("help", Translation.tr("Help"))]);
    }

    function send(name: string, label: string): var {
        return {
            "id": "ours:send " + name,
            "label": label,
            "shortcut": root.chords[name][2],
            "enabled": true
        };
    }

    // every entry carries `enabled` outright: the popup reads a missing one as disabled
    function childrenOf(menu: string): var {
        if (menu === "file")
            return (root.entry ? [
                        {
                            "id": "ours:new",
                            "label": Translation.tr("New Window"),
                            "enabled": true
                        }
                    ] : []).concat([
                    {
                        "id": "ours:close",
                        "label": Translation.tr("Close Window"),
                        "shortcut": "Super+Q",
                        "enabled": true
                    }
                ]);
        if (menu === "edit")
            return root.terminal ? [root.send("copy", Translation.tr("Copy")), root.send("paste", Translation.tr("Paste"))] : [root.send("undo", Translation.tr("Undo")), {
                        "sep": true
                    }, root.send("cut", Translation.tr("Cut")), root.send("copy", Translation.tr("Copy")), root.send("paste", Translation.tr("Paste")), root.send("selectall", Translation.tr("Select All"))];
        if (menu === "view")
            return [root.send("zoomin", Translation.tr("Zoom In")), root.send("zoomout", Translation.tr("Zoom Out")), root.send("actualsize", Translation.tr("Actual Size"))];
        if (menu === "help")
            return [
                {
                    "id": "ours:shortcuts",
                    "label": Translation.tr("Keyboard Shortcuts"),
                    "shortcut": "Super+/",
                    "enabled": true
                }
            ];
        return [];
    }

    function toplevelOf(address: string): var {
        return ToplevelManager.toplevels.values.find(t => Cliphist.addressOf(t) === address) ?? null;
    }

    function run(action: string): void {
        if (action === "new" && root.entry)
            LauncherSearch.launch(root.entry);
        else if (action === "shortcuts")
            GlobalStates.cheatsheetOpen = true;
        else if (action.startsWith("send ")) {
            const chord = root.chords[action.slice(5)];
            const window = root.toplevelOf(root.target?.address ?? "");
            if (chord && window)
                Cliphist.sendWhenBack(window, root.released, chord[0], "code:" + chord[1]);
        }
    }
}
