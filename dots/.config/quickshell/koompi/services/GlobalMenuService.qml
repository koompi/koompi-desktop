pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// The single data owner for every monitor's global-menu renderer. The daemon owns
// com.canonical.AppMenu.Registrar, which has one owner, and applications must not have
// to register again when focus changes monitors or the shell restarts.
//
// koompi-global-menu.service runs it for the whole session, on the socket systemd holds
// (koompi-global-menu.socket); the shell is one of its clients. Only where that socket
// does not exist (a nested test, a machine without the unit) does the shell start a
// daemon of its own, as it always did, so there is never a second registrar.
Singleton {
    id: root

    // first one present wins: KOOMPI_GLOBAL_MENU_DAEMON (a test or dev build, as KOOMPI_SHELLD is for
    // ShellServices), ./setup's ~/.local/bin (sdata/install/setups/globalmenu.sh), the koompi-shell
    // package's /usr/lib/koompi; the installed two share a basename, so a restart stops either by name
    readonly property var daemonCandidates: [Quickshell.env("KOOMPI_GLOBAL_MENU_DAEMON"), Quickshell.env("HOME") + "/.local/bin/koompi-global-menu-daemon", "/usr/lib/koompi/koompi-global-menu-daemon"].filter(path => path && path.length > 0)
    // koompi-global-menu.socket's ListenStream, %t/koompi/global-menu.sock
    readonly property string socketPath: (Quickshell.env("XDG_RUNTIME_DIR") ?? "") + "/koompi/global-menu.sock"
    // where the menu comes from: "socket" (the unit), "child" (the shell's own daemon) or ""
    readonly property string transport: link.connected ? "socket" : daemon.running ? "child" : ""

    property var menuItems: []
    // Lazy submenu contents keyed by the stable daemon item id.
    property var patchedChildren: ({})
    // The id space menuItems belongs to. Item ids are handed out per payload and
    // reused, so the daemon stamps every payload with one and refuses any
    // command carrying a generation it has already replaced. Zero means nothing
    // has arrived yet, which the daemon never issues.
    property int generation: 0

    // Renderers use this to close local popup state before adopting a new
    // focused application's menu tree.
    signal menuReset()

    function send(command) {
        if (link.connected) {
            link.write(command + "\n");
            link.flush();
        } else if (daemon.running) {
            daemon.write(command + "\n");
        }
    }

    /// Sends a command that names an item id. The generation the id came from
    /// goes with it, so a click the user made just before focus moved cannot
    /// land on the menu that replaced it.
    function sendForItem(command) {
        root.send(command + " " + root.generation);
    }

    function childrenOf(entry) {
        if (!entry)
            return [];
        const patched = root.patchedChildren[entry.id];
        return patched ?? entry.items ?? [];
    }

    function hasChildrenFor(entry) {
        if (!entry)
            return false;
        return entry.sub === true || root.childrenOf(entry).length > 0;
    }

    function receive(line) {
        let payload;
        try {
            payload = JSON.parse(line);
        } catch (e) {
            return;
        }
        if (payload.patch !== undefined) {
            // A patch extends the payload it was requested for. If the
            // menu has been replaced since, its ids mean nothing here.
            if (payload.gen !== root.generation)
                return;
            const next = Object.assign({}, root.patchedChildren);
            next[payload.patch] = payload.items ?? [];
            root.patchedChildren = next;
            return;
        }
        root.menuReset();
        root.patchedChildren = ({});
        // Adopt the new id space before the items that live in it, so
        // nothing reacting to menuItems can send against the old one.
        root.generation = payload.gen ?? 0;
        root.menuItems = payload.items ?? [];
    }

    function clear() {
        root.menuReset();
        root.patchedChildren = ({});
        root.generation = 0;
        root.menuItems = [];
    }

    Component.onCompleted: link.connected = true

    Socket {
        id: link

        path: root.socketPath
        parser: SplitParser {
            onRead: line => root.receive(line)
        }

        onConnectionStateChanged: {
            if (link.connected) {
                daemon.running = false;
                return;
            }
            root.clear();
            reconnect.start();
        }

        // nothing listens there: no unit on this machine, or the unit was stopped
        onError: {
            if (link.connected)
                return;
            link.connected = false;
            if (!daemon.running && daemon.exitedWith !== 127)
                daemon.running = true;
        }
    }

    // the service restarting: systemd keeps the socket, so this connects and waits for the new daemon
    Timer {
        id: reconnect
        interval: 500
        onTriggered: link.connected = true
    }

    Process {
        id: daemon

        property int exitedWith: 0

        command: ["bash", "-c", 'for bin; do if [ -x "$bin" ]; then exec "$bin"; fi; done; exit 127', "bash", ...root.daemonCandidates]
        stdinEnabled: true

        stdout: SplitParser {
            onRead: line => {
                if (!link.connected)
                    root.receive(line);
            }
        }

        onRunningChanged: {
            if (!running && !link.connected)
                root.clear();
        }

        onExited: (exitCode, exitStatus) => {
            daemon.exitedWith = exitCode;
            if (link.connected)
                return;
            // 127: none installed, which a retry cannot change; the next shell start looks again
            if (exitCode === 127) {
                console.warn("[GlobalMenuService] no global menu daemon in", root.daemonCandidates.join(", "), "- the bar shows no app menus");
                return;
            }
            restartTimer.start();
        }
    }

    Timer {
        id: restartTimer
        interval: 3000
        onTriggered: {
            if (!link.connected)
                daemon.running = true;
        }
    }

    IpcHandler {
        target: "globalmenu"

        // the top-level titles the bar shows, and where they came from: `qs ipc call globalmenu menus`
        function menus(): string {
            return root.transport + " " + JSON.stringify(root.menuItems.map(item => item.label));
        }
    }
}
