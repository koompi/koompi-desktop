pragma ComponentBehavior: Bound

import "../../../services/launcherSearch/ranking.js" as Ranking
import qs
import qs.services
import qs.modules.common
import QtQuick
import Quickshell

// The ranked list that stands where the grid was while something is typed: LauncherSearch's rows, each section's
// heading on its first row. The field keeps the keyboard: Up and Down move the current row, Enter runs it, Right and
// Tab reach its actions. A row that arrives late for the same query (files, a translation) never moves the current row.
ListView {
    id: list

    required property var scheme
    // takes LauncherSearch's results while true; off, it keeps the rows it has, so a fade out shows them to the end
    property bool live: false
    // what is typed, less its sigil, for the heavier letters
    property string marks: ""
    // the keys moved the current row since the last thing typed: Space previews a file then, and is a space otherwise
    property bool browsing: false
    readonly property var currentEntry: rowModel.values[list.currentIndex] ?? null
    readonly property int rowCount: rowModel.values.length

    // a row or one of its actions ran; the column closes unless it says to stay
    signal ran(bool keepOpen)
    signal backToField(string typed)

    clip: true
    boundsBehavior: Flickable.StopAtBounds
    keyNavigationEnabled: false
    highlightFollowsCurrentItem: false

    // the query the rows answer; while it is the same, new rows keep the current one
    property string settledQuery: ""
    // the first rows go in at once, the whole set once typing pauses: enough to fill the column
    readonly property int quickRows: 15

    function apply(rows: var): void {
        const held = list.currentEntry?.key ?? "";
        const hold = list.settledQuery === LauncherSearch.query;
        rowModel.values = rows;
        list.settledQuery = LauncherSearch.query;
        if (rows.length === 0)
            return;
        list.currentIndex = hold ? Ranking.stableIndex(held, rows.map(row => row.key), list.currentIndex) : 0;
        if (!hold)
            list.positionViewAtBeginning();
    }

    function take(): void {
        list.apply((LauncherSearch.results ?? []).slice(0, list.quickRows));
        whole.restart();
    }

    onLiveChanged: if (list.live) list.take()

    Timer {
        id: whole
        interval: 200 // a typing pause, not a motion
        onTriggered: if (list.live) list.apply(LauncherSearch.results ?? [])
    }
    Connections {
        target: LauncherSearch
        enabled: list.live
        function onResultsChanged() {
            list.take();
        }
    }

    function move(by: int): void {
        if (list.rowCount === 0)
            return;
        list.browsing = true;
        list.currentIndex = Math.max(0, Math.min(list.rowCount - 1, list.currentIndex + by));
        list.positionViewAtIndex(list.currentIndex, ListView.Contain);
    }

    function run(index: int): void {
        const row = rowModel.values[index];
        if (!row)
            return;
        list.ran(row.keepOpen);
        row.execute();
    }

    function runAction(entry: var, at: int): void {
        const action = (entry?.actions ?? [])[at];
        if (!action)
            return;
        list.ran(action.keepOpen);
        action.execute();
        if (action.keepOpen)
            list.backToField("");
    }

    // Shift+Enter and Shift+Delete: the current row's Copy and Delete, a clipboard entry's
    function copyCurrent(): bool {
        return list.runNamed(Translation.tr("Copy"));
    }
    function deleteCurrent(): bool {
        return list.runNamed(Translation.tr("Delete"));
    }
    function runNamed(name: string): bool {
        const at = (list.currentEntry?.actions ?? []).findIndex(action => action.name === name);
        if (at < 0)
            return false;
        list.runAction(list.currentEntry, at);
        return true;
    }

    function enterActions(): bool {
        return list.currentItem?.enterActions() ?? false;
    }

    // for the tests: the current row, and every row on screen with its marks (null for one that is not)
    function keyState(): var {
        const rows = [];
        for (let i = 0; i < list.count; i++) {
            // only a row whose middle shows: the view keeps a few made past its foot
            const item = list.itemAtIndex(i);
            const middle = item ? item.y + item.height - item.bodyHeight / 2 - list.contentY : -1;
            rows.push(middle >= 0 && middle <= list.height ? item.keyReport() : null);
        }
        return { "current": list.currentIndex, "rows": rows };
    }

    model: ScriptModel {
        id: rowModel
        objectProp: "key"
    }

    delegate: LaunchpadRow {
        required property var modelData
        required property int index
        width: list.width
        entry: modelData
        scheme: list.scheme
        query: list.marks
        current: index === list.currentIndex
        onActivated: list.run(index)
        onActionTriggered: at => list.runAction(modelData, at)
        onBackToField: typed => list.backToField(typed)
        onStepRow: by => list.move(by)
    }
}
