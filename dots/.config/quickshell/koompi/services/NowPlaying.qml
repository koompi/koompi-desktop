pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import qs
import qs.modules.common.functions

// What the island's Now Playing page and the bar's media chips show, and what has to outlive the page's window:
// the last player, to open again once nothing plays, and the peek on a new track. The chips read it, so it lives
// as long as a bar does, and there is one of it however many screens have a bar.
Singleton {
    id: root

    readonly property var players: root.withoutDuplicates(MprisController.players)
    // the active player, or the copy of it the duplicate filter kept
    readonly property MprisPlayer player: {
        const active = MprisController.activePlayer;
        if (!active || root.players.includes(active))
            return active ?? root.players[0] ?? null;
        return root.players.find(p => root.sameTrack(p, active)) ?? root.players[0] ?? null;
    }
    readonly property bool live: !!root.player && root.player.playbackState !== MprisPlaybackState.Stopped
        && (root.player.trackTitle ?? "").length > 0 && !(root.player === MprisController.activePlayer && MprisController.activePlayerStale)

    // mpris drops a player when it quits, so keep what it was as strings
    property var lastPlayer: null
    readonly property var lastEntry: {
        const scanned = DesktopEntries.applications.values.length > 0;
        const name = root.lastPlayer?.entry || root.lastPlayer?.name;
        return name && scanned ? DesktopEntries.heuristicLookup(name) : null;
    }
    property string _track: ""

    function remember(): void {
        const active = MprisController.activePlayer;
        if (active)
            root.lastPlayer = {
                name: active.identity,
                entry: active.desktopEntry
            };
    }

    function openLastPlayer(): void {
        const entry = root.lastEntry;
        if (!entry)
            return;
        const window = HyprlandData.windowList.find(win => win.class && DesktopEntries.heuristicLookup(win.class)?.id === entry.id);
        if (window)
            Hyprland.dispatch(`hl.dsp.focus({ window = "address:${window.address}" })`);
        else
            LauncherSearch.launch(entry);
        GlobalStates.islandOpen = false;
    }

    function select(player: MprisPlayer): void {
        if (player && player !== root.player)
            MprisController.setActivePlayer(player);
    }

    function sameTrack(a: var, b: var): bool {
        const titled = a.trackTitle && b.trackTitle && (a.trackTitle.includes(b.trackTitle) || b.trackTitle.includes(a.trackTitle));
        return titled || (Math.abs(a.position - b.position) <= 2 && Math.abs(a.length - b.length) <= 2);
    }

    // a browser can publish one track on two buses: keep one per track, the one with art
    function withoutDuplicates(players: var): var {
        const kept = [];
        const used = new Set();
        for (let i = 0; i < players.length; ++i) {
            if (used.has(i))
                continue;
            const group = [i];
            for (let j = i + 1; j < players.length; ++j) {
                if (!used.has(j) && root.sameTrack(players[i], players[j]))
                    group.push(j);
            }
            const chosen = group.find(k => (players[k].trackArtUrl ?? "").length > 0) ?? group[0];
            kept.push(players[chosen]);
            group.forEach(k => used.add(k));
        }
        return kept;
    }

    function trackKey(player: var): string {
        return player?.trackTitle ? `${player.trackTitle}\n${player.trackArtist ?? ""}` : "";
    }

    // heuristicLookup("") answers with an arbitrary entry, so an empty class or entry never matches
    function focused(player: var): bool {
        const cls = HyprlandData.activeWindow?.class ?? "";
        const own = player?.desktopEntry || player?.identity || "";
        if (!cls || !own)
            return false;
        if (cls.toLowerCase() === own.toLowerCase())
            return true;
        const want = DesktopEntries.heuristicLookup(own);
        return !!want && DesktopEntries.heuristicLookup(cls)?.id === want.id;
    }

    // a new track, not the first one a player shows and never the same one twice in a row
    function trackChanged(): void {
        const player = root.player;
        const key = root.trackKey(player);
        const previous = root._track;
        root._track = key;
        if (!key || !previous || key === previous)
            return;
        if (GlobalStates.islandOpen || GlobalStates.osdVolumeOpen || root.focused(player))
            return;
        const title = StringUtils.cleanMusicTitle(player.trackTitle) || player.trackTitle;
        const artist = player.trackArtist ?? "";
        GlobalStates.islandPeekRequested({
            "id": "track",
            "icon": "music_note",
            "text": artist ? Translation.tr("%1 · %2").arg(title).arg(artist) : title,
            "progress": -1,
            "duration": 0
        });
    }

    onPlayerChanged: {
        settle.stop();
        root._track = root.trackKey(root.player);
    }
    Component.onCompleted: {
        root.remember();
        root._track = root.trackKey(root.player);
    }

    Connections {
        target: MprisController
        function onActivePlayerChanged() {
            root.remember();
        }
    }

    Connections {
        target: root.player
        function onTrackTitleChanged() {
            settle.restart();
        }
        function onTrackArtistChanged() {
            settle.restart();
        }
    }

    Timer {
        id: settle
        // a player sends the title and the artist as two changes; read the track once both are in
        interval: 200
        onTriggered: root.trackChanged()
    }
}
