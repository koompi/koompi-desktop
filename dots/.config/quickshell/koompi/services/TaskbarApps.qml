pragma Singleton

import QtQuick
import Quickshell

// one app across the classes its windows report; session restore matches a saved window to a new one by it
Singleton {
    id: root

    // heuristicLookup is a call: reading this reruns the model once the entries load
    readonly property bool entriesLoaded: DesktopEntries.applications.values.length > 0

    // one app, a class per platform (dolphin, org.kde.dolphin): the entry names it; no-entry kde classes differ by the org.kde. prefix
    function appKey(appClass) {
        const entry = root.entriesLoaded && appClass ? DesktopEntries.heuristicLookup(appClass) : null;
        return (entry?.id ?? appClass ?? "").toLowerCase().replace(/^org\.kde\./, "");
    }
}
