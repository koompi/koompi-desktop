pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// One clock for what is playing. While something holds it (the island's Now Playing page, later the lyrics) shelld's
// mpris service runs and its anchor gives the position; with no anchor for a player, the Quickshell player's own
// reading does. Nothing here ticks: a reader that wants a moving number repaints on its own timer.
Singleton {
    id: root

    property var holders: ({})
    readonly property bool wanted: Object.keys(root.holders).length > 0
    readonly property var state: root.wanted && !ShellServices.outageOf("mpris") ? ShellServices.mpris : null

    onWantedChanged: {
        if (root.wanted)
            ShellServices.subscribe("mpris");
        else
            ShellServices.unsubscribe("mpris");
    }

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

    function entry(dbusName: string): var {
        return (root.state?.players ?? []).find(p => p.bus_name === dbusName) ?? null;
    }

    function player(dbusName: string): var {
        return Mpris.players.values.find(p => p.dbusName === dbusName) ?? null;
    }

    function anchored(dbusName: string): bool {
        return !!root.entry(dbusName)?.position;
    }

    // milliseconds into the track now, or -1 when no player has that bus name
    function positionMs(dbusName: string): real {
        const entry = root.entry(dbusName);
        const at = entry?.position;
        if (at) {
            const us = at.position_us + (at.advancing ? (Date.now() - at.at_ms) * 1000 * at.rate : 0);
            const clamped = entry.length_us ? Math.min(us, entry.length_us) : us;
            return Math.max(0, clamped) / 1000;
        }
        const player = root.player(dbusName);
        return player ? player.position * 1000 : -1;
    }

    function advancing(dbusName: string): bool {
        const at = root.entry(dbusName)?.position;
        return at ? at.advancing === true : (root.player(dbusName)?.isPlaying ?? false);
    }
}
