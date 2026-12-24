pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.modules.common
import "dock-apps.js" as Rules

// What the dock shows and does: the kept apps (Config.options.island.dock.kept, desktop ids in the user's order), then
// the running apps that are not kept, and what a click on one does.
Singleton {
    id: root

    readonly property var options: Config.options.island.dock
    // byId is a call: reading the count reruns what asks it as apps come and go
    readonly property int entryCount: DesktopEntries.applications.values.length
    readonly property bool loaded: root.entryCount > 0
    readonly property string focusedAddress: HyprlandData.activeWindow?.address ?? ""
    readonly property var windows: HyprlandData.windowList.filter(w => w.mapped !== false && (w.class ?? "").length > 0)
    readonly property var rows: {
        const kept = Array.from(root.options.kept);
        return Rules.rows(kept, id => root.entryCount > 0 && root.installed(id), root.windows, w => Rules.key(TaskbarApps.appKey(w.class))).map(row => Object.assign(row, {
                "entry": row.kept ? root.entryOf(row.id) : DesktopEntries.heuristicLookup(row.windows[0].class),
                "focused": row.windows.some(w => w.address === root.focusedAddress)
            }));
    }
    readonly property int keptCount: root.rows.filter(r => r.kept).length
    // read from the start, so the launch counts are loaded before the first open seeds from them
    readonly property var usage: LaunchpadUsage.counts

    function entryOf(id: string): var {
        return DesktopEntries.byId(id) ?? DesktopEntries.byId(id.replace(/\.desktop$/, ""));
    }

    function installed(id: string): bool {
        const entry = root.entryOf(id);
        return !!entry && !entry.noDisplay;
    }

    // most used first, as desktop ids: time in front (AppUsage) leads, launch counts fill in behind it, so a machine
    // with no focus history yet still seeds from what was launched
    function rankedIds(): var {
        const focused = Array.from(AppUsage.ranking).map(cls => DesktopEntries.heuristicLookup(cls)?.id).filter(id => !!id);
        const launched = AppSearch.list.filter(e => LaunchpadUsage.score(e.id) > 0).sort((a, b) => LaunchpadUsage.score(b.id) - LaunchpadUsage.score(a.id)).map(e => e.id);
        return focused.concat(launched).filter((id, i, all) => all.indexOf(id) === i);
    }

    // with nothing ranked yet: files, a browser, a terminal and settings, the first of each that is installed, in the
    // order the desktop's own keys pick them (hypr/hyprland/variables.lua)
    function defaults(): var {
        const groups = [["lunar", "org.kde.dolphin", "org.gnome.Nautilus", "nemo", "thunar"], ["google-chrome", "zen", "firefox", "brave-browser", "chromium", "microsoft-edge", "opera", "librewolf"], ["org.wezfurlong.wezterm", "foot", "kitty", "Alacritty", "org.kde.konsole", "org.gnome.Console"], ["koompi-settings", "systemsettings", "org.gnome.Settings"]];
        return groups.map(ids => ids.find(id => root.installed(id))).filter(id => !!id);
    }

    // the one fill, the first time the dock opens: the ranking's top 8 that are installed, else the defaults. `ranked`
    // is desktop ids, most used first
    function seedKept(ranked: var): void {
        root.options.kept = Rules.seed(ranked, id => root.installed(id), root.defaults());
        root.options.removed = [];
        root.options.seeded = true;
    }

    // as the dock opens: the seed once, after that only a newly heavy app at the end
    function prepare(): void {
        if (!root.loaded)
            return;
        if (!root.options.seeded) {
            root.seedKept(root.rankedIds());
            return;
        }
        const kept = Array.from(root.options.kept);
        const grown = Rules.grow(kept, Array.from(root.options.removed), root.rankedIds(), id => root.installed(id));
        if (grown.length !== kept.length)
            root.options.kept = grown;
    }

    function keep(id: string): void {
        const next = Rules.keep(Array.from(root.options.kept), Array.from(root.options.removed), id);
        root.options.kept = next.kept;
        root.options.removed = next.removed;
    }

    function remove(id: string): void {
        const next = Rules.remove(Array.from(root.options.kept), Array.from(root.options.removed), id);
        root.options.kept = next.kept;
        root.options.removed = next.removed;
    }

    // `from` and `to` are places among the kept apps the dock shows; an uninstalled one keeps its place in the list
    function move(from: int, to: int): void {
        const shown = root.rows.filter(r => r.kept).map(r => r.id);
        if (from === to || from < 0 || to < 0 || from >= shown.length)
            return;
        const order = Rules.move(shown, from, to);
        const all = Array.from(root.options.kept);
        let i = 0;
        root.options.kept = all.map(id => shown.includes(id) ? order[i++] : id);
    }

    function launch(entry: var): void {
        if (!entry)
            return;
        LaunchpadUsage.record(entry.id);
        LauncherSearch.launch(entry);
    }

    // not running: start it; running: its most recent window, on its desk; focused already: its next window
    function activate(row: var): void {
        if (row.windows.length === 0) {
            root.launch(row.entry);
            return;
        }
        const win = Rules.target(row.windows, root.focusedAddress);
        if (win)
            Hyprland.dispatch(`hl.dsp.focus({ window = "address:${win.address}" })`);
    }
}
