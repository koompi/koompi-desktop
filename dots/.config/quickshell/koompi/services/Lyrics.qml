pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.modules.common

// The lyrics of shelld's active player while something holds it (the island's Now Playing page) and island.lyrics.enable
// is on. shelld starts each subscription with online off and keeps no setting, so the user's choice goes out again after
// every subscribe, outage and daemon restart: consent fails closed. Nothing here fetches; lookup() is one track's consent.
Singleton {
    id: root

    property var holders: ({})
    readonly property bool enabled: Config.options.island.lyrics.enable
    readonly property bool online: Config.options.island.lyrics.online
    readonly property bool wanted: root.enabled && Object.keys(root.holders).length > 0
    readonly property var state: root.wanted && !ShellServices.outageOf("lyrics") ? ShellServices.lyrics : null
    readonly property string status: root.state?.status ?? "none"
    readonly property bool synced: root.state?.synced ?? false
    // every line change re-sends the lines; the list keeps its delegates until their text really changes
    readonly property string _linesKey: JSON.stringify(root.state?.lines ?? [])
    readonly property var lines: JSON.parse(root._linesKey)
    readonly property int index: root.state?.index ?? -1
    readonly property string source: root.state?.source ?? ""
    // what the page shows: "lines" beside or under the player, "ask" as one compact row, "" nothing
    readonly property string face: ["local", "cached", "online"].includes(root.status) ? "lines" : ["needs_consent", "searching", "not_found", "offline"].includes(root.status) ? "ask" : ""
    // the toggle's choice, for as long as the shell runs; the config is not touched
    property bool hidden: false
    // the daemon's online is back at false and has not been told the user's choice yet
    property bool _stale: true

    function hold(who: string, on: bool): void {
        if (!!root.holders[who] === on)
            return;
        const next = Object.assign({}, root.holders);
        if (on)
            next[who] = true;
        else
            delete next[who];
        root.holders = next;
    }

    // shelld follows its own active player, which need not be the one the page shows
    function matches(player: var): bool {
        const track = root.state?.track;
        return !!track && !!player && track.bus_name === player.dbusName;
    }

    function shown(player: var): string {
        return root.matches(player) ? root.face : "";
    }

    function lookup(): void {
        ShellServices.command("lyrics", "lookup");
    }

    function forget(): void {
        ShellServices.command("lyrics", "forget");
    }

    function configure(): void {
        root._stale = false;
        ShellServices.command("lyrics", "configure", {
            online: root.online
        });
    }

    onWantedChanged: {
        if (!root.wanted) {
            ShellServices.unsubscribe("lyrics");
            return;
        }
        ShellServices.subscribe("lyrics");
        if (ShellServices.ready)
            root.configure();
        else
            root._stale = true;
    }

    onOnlineChanged: {
        if (root.wanted && ShellServices.ready)
            root.configure();
    }

    Connections {
        target: ShellServices
        function onLyricsChanged() {
            if (root.wanted && root._stale && ShellServices.lyrics)
                root.configure();
        }
        function onOutagesChanged() {
            if (ShellServices.outageOf("lyrics"))
                root._stale = true;
        }
        function onReadyChanged() {
            if (!ShellServices.ready)
                root._stale = true;
        }
    }
}
