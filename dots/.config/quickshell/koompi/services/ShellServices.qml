pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// The one koompi-shelld the shell runs, multiplexing every Rust service behind it.
// Consumers never spawn their own: the daemon holds a single system bus connection
// and a second copy would open a second one, plus a second NetworkManager client.
//
// The wire format is shell-services/shelld/PROTOCOL.md. That document, not the Rust,
// is what this file is written against.
Singleton {
    id: root

    // KOOMPI_SHELLD names a test's or a dev build's binary; otherwise the one setups.sh installs
    readonly property string binary: {
        const override = Quickshell.env("KOOMPI_SHELLD");
        return override && override.length > 0 ? override : Quickshell.env("HOME") + "/.local/bin/koompi-shelld";
    }
    // a daemon that exits before its hello is broken rather than unlucky, so each retry waits twice as long
    readonly property int restartBase: 3000
    readonly property int restartCap: 60000
    property int restartDelay: root.restartBase

    // Nothing starts until something asks for it, which is the daemon's own rule:
    // subscribing to power activates power-profiles-daemon, and subscribing to
    // network puts NetworkManager to work scanning.
    property var wanted: ({})

    readonly property bool ready: daemon.running && root.protocol > 0
    property int protocol: 0

    property var hyprland: null
    property var network: null
    property var power: null
    property var brightness: null
    property var bluetooth: null
    property var mpris: null
    property var lyrics: null
    property var usage: null

    // A service the daemon could not reach. Absent from this map means healthy;
    // present means the reason it named.
    property var outages: ({})

    signal replyReceived(int id, bool ok, string error)

    property int nextId: 1

    function subscribe(service) {
        if (root.wanted[service])
            return;
        // a fresh object each time: on Qt 6.12 assigning a var property to itself does not notify other objects
        root.wanted = Object.assign({}, root.wanted, {
            [service]: true
        });
        if (root.ready)
            root.send({
                cmd: "subscribe",
                services: [service]
            });
    }

    // the daemon tears the service down, so its last state goes with it
    function unsubscribe(service) {
        if (!root.wanted[service])
            return;
        root.wanted = root.without(root.wanted, service);
        if (root.outages[service] !== undefined)
            root.outages = root.without(root.outages, service);
        if (service === "mpris" || service === "lyrics")
            root[service] = null;
        if (root.ready)
            root.send({
                cmd: "unsubscribe",
                services: [service]
            });
    }

    /// Returns the request id, so a caller that cares can match `replyReceived`.
    function send(message) {
        const id = root.nextId++;
        message.id = id;
        if (daemon.running)
            daemon.write(JSON.stringify(message) + "\n");
        else
            root.replyReceived(id, false, "unavailable");
        return id;
    }

    function command(service, cmd, args) {
        const message = args ? Object.assign({}, args) : ({});
        message.cmd = cmd;
        message.service = service;
        return root.send(message);
    }

    /// The panel driving a screen, by the connector name `Quickshell.screens` uses.
    function brightnessPanel(connector) {
        return root.brightness?.panels?.find(panel => panel.connector === connector) ?? null;
    }

    function outageOf(service) {
        return root.outages[service] ?? "";
    }

    function without(map, key) {
        const copy = Object.assign({}, map);
        delete copy[key];
        return copy;
    }

    function _handle(payload) {
        switch (payload.type) {
        case "hello":
            root.protocol = payload.protocol ?? 0;
            root.restartDelay = root.restartBase;
            const services = Object.keys(root.wanted);
            if (services.length > 0)
                root.send({
                    cmd: "subscribe",
                    services: services
                });
            break;
        case "state":
            if (root.outages[payload.service] !== undefined)
                root.outages = root.without(root.outages, payload.service);
            if (payload.service === "hyprland")
                root.hyprland = payload.state;
            else if (payload.service === "network")
                root.network = payload.state;
            else if (payload.service === "power")
                root.power = payload.state;
            else if (payload.service === "brightness")
                root.brightness = payload.state;
            else if (payload.service === "bluetooth")
                root.bluetooth = payload.state;
            else if (payload.service === "mpris")
                root.mpris = root.wanted.mpris ? payload.state : null;
            else if (payload.service === "lyrics")
                root.lyrics = root.wanted.lyrics ? payload.state : null;
            else if (payload.service === "usage")
                root.usage = payload.state;
            break;
        case "unavailable":
            // the daemon says this once per outage, and the log is where a missing wifi list is explained
            console.warn("[ShellServices]", payload.service, "unavailable:", payload.reason, "-", payload.message ?? "");
            root.outages = Object.assign({}, root.outages, {
                [payload.service]: payload.reason
            });
            break;
        case "reply":
            root.replyReceived(payload.id ?? 0, payload.ok === true, payload.error ?? "");
            break;
        }
    }

    Process {
        id: daemon
        command: ["bash", "-c", 'if [ -x "$1" ]; then exec "$1"; fi; exit 127', "bash", root.binary]
        running: true
        stdinEnabled: true

        stdout: SplitParser {
            onRead: line => {
                let payload;
                try {
                    payload = JSON.parse(line);
                } catch (e) {
                    return;
                }
                root._handle(payload);
            }
        }

        stderr: SplitParser {
            onRead: line => console.error("[ShellServices]", line)
        }

        onRunningChanged: {
            if (daemon.running)
                return;
            // The daemon owns the connection, so its state went with it. Clearing
            // rather than keeping the last snapshot is deliberate: a bar drawing a
            // network that is no longer being watched is worse than one drawing none.
            root.protocol = 0;
            root.hyprland = null;
            root.network = null;
            root.power = null;
            root.brightness = null;
            root.bluetooth = null;
            root.mpris = null;
            root.lyrics = null;
            root.usage = null;
        }

        onExited: (exitCode, exitStatus) => {
            // 127: none installed, which a retry cannot change; the next shell start looks again
            if (exitCode === 127) {
                console.warn("[ShellServices] no koompi-shelld at", root.binary, "- no windows, network, battery, bluetooth or brightness");
                return;
            }
            console.warn("[ShellServices] koompi-shelld exited with", exitCode, "- restarting in", root.restartDelay / 1000, "s");
            restartTimer.interval = root.restartDelay;
            root.restartDelay = Math.min(root.restartDelay * 2, root.restartCap);
            restartTimer.start();
        }
    }

    Timer {
        id: restartTimer
        onTriggered: daemon.running = true
    }
}
