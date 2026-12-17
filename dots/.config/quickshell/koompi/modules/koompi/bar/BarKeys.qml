pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.modules.common

// The bar by keyboard. Super+Alt+B gives this bar the keys (Bar.qml) and puts them on the app's first menu: its first menu
// title, else its name, else the logo. Left and Right (Tab and Shift+Tab, Home and End) walk the items in the order
// they are drawn; Enter or Space does what a click does; Down opens what hangs from an item (a menu, the tray's list,
// the apps card). Escape, or Super+Alt+B again, gives the keys back to the window that had them.
// A bar menu opened from here has the keys while it is up; Escape out of it comes back to its item, and anything else
// that closes it (a choice, a click away) gives the keys back. A surface an item opens (the right panel, the island,
// the apps card) takes the keys with its own grab, which ends this.
Item {
    id: keys

    // the bar's colours, for the ring (BarKeyRing)
    required property var scheme
    // the stops in the order they are drawn: { name, item, press, drop? }
    required property var source
    // a bar menu is up and has the keys (BarContent)
    property bool menuUp: false
    // a key for a tray app's menu hung from the bar, which has no window to take keys in: true when it took it
    property var forward: null

    property bool on: false
    property Item current: null
    // the stop's name, for the IPC the tests read
    property string currentName: ""
    // Escape came out of the menu: the keys stay here when it is down
    property bool stay: false

    // a stop counts while it is drawn
    function stops(): var {
        return keys.source().filter(stop => stop && stop.item && stop.item.visible && stop.item.width > 0);
    }

    function names(): var {
        return keys.stops().map(stop => stop.name);
    }

    function place(stop): void {
        keys.current = stop?.item ?? null;
        keys.currentName = stop?.name ?? "";
    }

    function at(): int {
        const all = keys.stops();
        return all.findIndex(stop => stop.item === keys.current);
    }

    function enter(): void {
        const all = keys.stops();
        if (all.length === 0)
            return;
        // the app's first menu: a menu title, else its name; the logo when there is no app
        keys.place(all.find(stop => stop.name.startsWith("menu:")) ?? all.find(stop => stop.name === "app") ?? all[0]);
        keys.on = true;
        keys.forceActiveFocus(Qt.TabFocusReason);
    }

    function leave(): void {
        const was = keys.on;
        keys.on = false;
        keys.place(null);
        if (was)
            keys.gaveBack();
    }
    // the keys went back: a menu still up from here goes with them (Super+Alt+B over an open menu)
    signal gaveBack

    function step(by: int): void {
        const all = keys.stops();
        if (all.length === 0)
            return;
        const from = keys.at();
        const next = from < 0 ? (by > 0 ? 0 : all.length - 1) : (from + by + all.length) % all.length;
        keys.place(all[next]);
    }

    function jump(last: bool): void {
        const all = keys.stops();
        if (all.length > 0)
            keys.place(all[last ? all.length - 1 : 0]);
    }

    // Escape out of a bar menu: the keys come back to the item it hangs from
    function backTo(item: Item): void {
        if (!keys.on)
            return;
        keys.stay = true;
        const stop = keys.stops().find(s => s.item === item);
        if (stop)
            keys.place(stop);
    }

    function act(drop: bool): void {
        const all = keys.stops();
        const stop = all[keys.at()];
        if (!stop)
            return;
        if (!drop)
            stop.press();
        else if (stop.drop)
            stop.drop();
    }

    // for the tests (IPC bar keys): where the keys are, and every ring that shows, with its colour: the bar's, and the
    // card's when the stop is in one (the workspace hint's button)
    function report(): var {
        const rings = [];
        const walk = item => {
            for (const child of item?.children ?? []) {
                if (child.objectName === "barKeyRing" && child.visible)
                    rings.push(String(child.border.color));
                walk(child);
            }
        };
        const top = item => {
            while (item?.parent)
                item = item.parent;
            return item;
        };
        const own = top(keys);
        walk(own);
        const other = top(keys.current);
        if (other && other !== own)
            walk(other);
        const middle = keys.current?.mapToItem(null, keys.current.width / 2, keys.current.height / 2);
        return {
            "on": keys.on,
            "stop": keys.currentName,
            "at": middle ? [Math.round(middle.x), Math.round(middle.y)] : null,
            "focus": keys.activeFocus,
            "menuUp": keys.menuUp,
            "stops": keys.names(),
            "rings": rings,
            "fg": String(keys.scheme?.fg ?? "")
        };
    }

    // an item that went away (a light turned off, a menu title gone with its app) hands the keys to its neighbour
    function settle(): void {
        if (!keys.on || keys.at() >= 0)
            return;
        const all = keys.stops();
        if (all.length === 0)
            keys.leave();
        else
            keys.place(all[0]);
    }

    Timer {
        interval: 250
        repeat: true
        running: keys.on
        onTriggered: keys.settle()
    }

    // a menu came down: after Escape the bar holds the keys again; after a choice or a click away they go back
    onMenuUpChanged: {
        if (keys.menuUp || !keys.on)
            return;
        if (keys.stay)
            regrab.restart();
        else
            keys.leave();
        keys.stay = false;
    }

    // The menu's grab and its popup go first: a grab taken while they are still there leaves the keyboard where the
    // compositor puts it when the popup goes, on the app. Taken a moment after, it brings the keys here, as Super+Alt+B's
    // does.
    Timer {
        id: regrab
        interval: 120
        onTriggered: keys.forceActiveFocus(Qt.TabFocusReason)
    }

    // The keyboard can leave the bar while its grab holds: Enter on a desk, or Super with a digit, takes Hyprland's
    // focus to that desk. Then the bar has the keys no longer, and the ring goes with them. A bar menu up, which has
    // them meanwhile, or the moment after one, is not that.
    onActiveFocusChanged: if (!keys.activeFocus && keys.on)
        lost.restart()
    Timer {
        id: lost
        interval: 300
        onTriggered: {
            if (keys.on && !keys.activeFocus && !keys.menuUp && !regrab.running)
                keys.leave();
        }
    }

    Keys.onPressed: event => {
        if (keys.forward && keys.forward(event.key)) {
            event.accepted = true;
            return;
        }
        if (!keys.on)
            return;
        const plain = (event.modifiers & ~Qt.KeypadModifier) === Qt.NoModifier;
        if (event.key === Qt.Key_Escape)
            keys.leave();
        else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab || (event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier)))
            keys.step(-1);
        else if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab)
            keys.step(1);
        else if (event.key === Qt.Key_Home || event.key === Qt.Key_End)
            keys.jump(event.key === Qt.Key_End);
        else if (plain && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)) {
            if (!event.isAutoRepeat)
                keys.act(false);
        } else if (event.key === Qt.Key_Down) {
            if (!event.isAutoRepeat)
                keys.act(true);
        } else if (event.key !== Qt.Key_Up)
            return;
        event.accepted = true;
    }

    // The keys come to the bar through a grab of its own, as a panel's do: it focuses the bar, and a click anywhere
    // else clears it. A bar menu holds its own grab over the bar while it is up, so this one rests meanwhile.
    HyprlandFocusGrab {
        id: grab
        active: keys.on && !keys.menuUp && !regrab.running
        windows: [keys.QsWindow.window]
        onCleared: {
            if (!keys.menuUp)
                keys.leave();
        }
    }
}
