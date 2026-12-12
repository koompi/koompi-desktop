pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs
import qs.services
import qs.modules.common

// The two menus the shell adds to every app's menubar (GlobalMenu), as a Mac does: the App menu under the bold name
// (About, Hide, Quit) and the Window menu after the app's own titles, before its Help, merged into the app's own
// Window title when it has one; an app with no titles of its own gets File, Edit, View and Help too (AppPlainMenus).
// Their entry ids start "ours:"; GlobalMenu runs those here instead of sending them to the daemon. What they act on
// is taken as a menu opens: the menu has the keyboard, so "focused now" is no answer.
Item {
    id: root

    // the focused window, and the name the bar gives it (ActiveWindow)
    property var live: null
    property string appName: ""
    // a window's title as the bar shows it, without the app's name after it
    property var titleOf: title => String(title ?? "").trim()
    // a menu is up (GlobalMenu.menuOpen)
    property bool hold: false
    // the Window title shows; windows.actionsMenu turns it off
    property bool windowMenu: true

    property var target: null
    // the focused app's windows, the target among them
    property var windows: []
    // {name, icon, comment, version} while About is up (AppAboutCard)
    property var about: null

    readonly property AppPlainMenus plain: AppPlainMenus {
        target: root.target
        // not qt's application state, which a closed bar menu leaves active; send_shortcut lands all the same
        released: () => !root.hold
    }

    readonly property var appTop: ({
            "id": "ours:app",
            "ours": "app",
            "label": root.appName,
            "enabled": true
        })

    onHoldChanged: if (root.hold)
        root.take()

    function take(): void {
        const win = root.live;
        root.target = win;
        const key = win?.class ? TaskbarApps.appKey(win.class) : "";
        const same = key ? HyprlandData.windowList.filter(w => w.class && TaskbarApps.appKey(w.class) === key) : [];
        root.windows = same.length > 0 ? same : (win ? [win] : []);
    }

    // an app names its titles in its own language, which may be English or the desktop's
    function isLabel(entry, english: string, translated: string): bool {
        const label = String(entry?.label ?? "").toLowerCase();
        return label === english || label === translated.toLowerCase();
    }

    // the app's titles with the Window title in place: the app's own, ours merged into it, or ours before its Help
    function row(items): var {
        const own = items ?? [];
        const ours = root.windowMenu ? {
            "id": "ours:window",
            "ours": "window",
            "label": Translation.tr("Window"),
            "enabled": true
        } : null;
        if (own.length === 0)
            return root.plain.titles(ours);
        if (!ours)
            return own;
        const at = own.findIndex(entry => root.isLabel(entry, "window", Translation.tr("Window")));
        if (at >= 0)
            return own.slice(0, at).concat([Object.assign({}, own[at], {
                    "ours": "window",
                    "app": own[at],
                    "sub": true
                })], own.slice(at + 1));
        const help = own.length > 0 && root.isLabel(own[own.length - 1], "help", Translation.tr("Help")) ? own.length - 1 : own.length;
        return own.slice(0, help).concat([ours], own.slice(help));
    }

    // null for an entry of the app's own, which the daemon serves
    function childrenOf(entry): var {
        if (entry?.ours === "app")
            return root.appEntries;
        if (entry?.ours === "window") {
            const own = entry.app ? GlobalMenuService.childrenOf(entry.app) : [];
            return own.length > 0 ? root.windowEntries.concat([{
                    "sep": true
                }], own) : root.windowEntries;
        }
        if (root.plain.menus.indexOf(entry?.ours) >= 0)
            return root.plain.childrenOf(entry.ours);
        if (typeof entry?.id === "string")
            return entry.children ?? [];
        return null;
    }

    readonly property var appEntries: [
        {
            "id": "ours:about",
            "label": Translation.tr("About %1").arg(root.appName),
            "enabled": true
        },
        {
            "sep": true
        },
        {
            "id": "ours:hide",
            "label": Translation.tr("Hide %1").arg(root.appName),
            "enabled": true
        },
        {
            "sep": true
        },
        {
            "id": "ours:quit",
            "label": Translation.tr("Quit %1").arg(root.appName),
            "enabled": true
        }
    ]

    // the ten desks, each with the Super+Alt+number that moves there, so the list and the keys agree
    function desks(current: int): var {
        const out = [];
        for (let id = 1; id <= 10; id++)
            out.push({
                "id": "ours:workspace " + id,
                "label": `${Translation.tr("Workspace")} ${id}`,
                "shortcut": `Super+Alt+${id % 10}`,
                "toggle": true,
                "checked": id === current,
                "enabled": id !== current
            });
        return out;
    }

    // every entry carries `enabled` outright: the popup reads a missing one as disabled
    readonly property var windowEntries: {
        const win = root.target;
        if (!win)
            return [];
        const own = root.windows.map(w => ({
                    "id": "ours:focus " + w.address,
                    "label": root.titleOf(w.title) || root.appName,
                    "toggle": true,
                    "checked": w.address === win.address,
                    "enabled": true
                }));
        return [
            {
                "id": "ours:fullscreen",
                "label": Translation.tr("Fullscreen"),
                "shortcut": "Super+F",
                "toggle": true,
                // a mask: 1 is maximized (Super+D), 2 fullscreen
                "checked": ((win.fullscreen ?? 0) & 2) !== 0,
                "enabled": true
            },
            {
                "id": "ours:float",
                "label": Translation.tr("Float"),
                "shortcut": "Super+Alt+Space",
                "toggle": true,
                "checked": win.floating ?? false,
                "enabled": true
            },
            {
                "id": "ours:pin",
                "label": Translation.tr("Pin above others"),
                "shortcut": "Super+P",
                "toggle": true,
                "checked": win.pinned ?? false,
                // hyprland pins floating windows only
                "enabled": win.floating ?? false
            },
            {
                "id": "ours:workspace",
                "label": Translation.tr("Move to workspace"),
                "children": root.desks(win.workspace?.id ?? 1),
                "enabled": true
            },
            {
                "id": "ours:close",
                "label": Translation.tr("Close"),
                "shortcut": "Super+Q",
                "enabled": true
            },
            {
                "sep": true
            }
        ].concat(own);
    }

    function run(action: string): void {
        const address = root.target?.address ?? "";
        if (!address)
            return;
        const at = a => `window = "address:${a}"`;
        if (action === "about")
            root.showAbout();
        else if (action === "hide")
            // the desktop's one way to put a window aside: the scratchpad Super+Alt+S sends to and Super+S shows
            root.windows.forEach(w => Hyprland.dispatch(`hl.dsp.window.move({ workspace = "special:special", follow = false, ${at(w.address)} })`));
        else if (action === "quit")
            root.windows.forEach(w => Hyprland.dispatch(`hl.dsp.window.close({ ${at(w.address)} })`));
        else if (action === "close")
            Hyprland.dispatch(`hl.dsp.window.close({ ${at(address)} })`);
        else if (action === "float")
            Hyprland.dispatch(`hl.dsp.window.float({ action = "toggle", ${at(address)} })`);
        else if (action === "pin")
            Hyprland.dispatch(`hl.dsp.window.pin({ ${at(address)} })`);
        else if (action === "fullscreen") {
            // fullscreen takes no window selector: it acts on the focused one
            Hyprland.dispatch(`hl.dsp.focus({ ${at(address)} })`);
            Hyprland.dispatch(`hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" })`);
        } else if (action.startsWith("workspace "))
            Hyprland.dispatch(`hl.dsp.window.move({ workspace = ${parseInt(action.slice(10))}, follow = false, ${at(address)} })`);
        else if (action.startsWith("focus "))
            Hyprland.dispatch(`hl.dsp.focus({ ${at(action.slice(6))} })`);
        else
            root.plain.run(action);
    }

    function showAbout(): void {
        const win = root.target;
        const entry = win?.class ? DesktopEntries.heuristicLookup(win.class) : null;
        root.about = {
            "name": entry?.name || root.appName,
            "icon": entry?.icon || AppSearch.guessIcon(win?.class ?? ""),
            "comment": entry?.comment || entry?.genericName || "",
            "version": ""
        };
        versionLookup.running = false;
        versionLookup.command = ["bash", "-c", root.versionScript, "bash", entry?.id ?? "", String(win?.pid ?? 0)];
        versionLookup.running = true;
    }

    // the package that installed the app's entry, else its program: pacman -Qo answers "<path> is owned by <pkg> <ver>"
    readonly property string versionScript: 'command -v pacman > /dev/null || exit 0; f="/usr/share/applications/$1.desktop"; '
        + '[ -n "$1" ] && [ -e "$f" ] || f="$(readlink -f "/proc/$2/exe")"; [ -n "$f" ] && pacman -Qo "$f" 2> /dev/null'

    Process {
        id: versionLookup
        stdout: StdioCollector {
            onStreamFinished: {
                const found = text.match(/is owned by (\S+) (\S+)/);
                if (found && root.about)
                    root.about = Object.assign({}, root.about, {
                        "version": found[2].replace(/^\d+:/, "").replace(/-[^-]+$/, "")
                    });
            }
        }
    }
}
