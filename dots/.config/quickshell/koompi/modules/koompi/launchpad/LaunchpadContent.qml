pragma ComponentBehavior: Bound

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import Quickshell

// What the apps column holds: the field, then the grid and its page dots, the apps used most on the first page. Once
// something is typed the ranked list of everything (LauncherSearch) stands in the grid's place, on one fade, the
// column and the field holding still; the emoji scope's grid for ":". The field keeps the keyboard throughout.
FocusScope {
    id: root

    property bool active: false
    required property var scheme

    readonly property int columns: LaunchpadState.columns
    readonly property int rows: LaunchpadState.rows
    readonly property int pageSize: root.columns * root.rows

    readonly property real pad: Appearance.spacing.normal
    readonly property real iconSize: 56
    // the name's two lines, with room for Khmer's taller line
    readonly property real nameHeight: 2 * Math.ceil(nameMetrics.height * 1.3)
    readonly property real cellWidth: 104
    readonly property real cellHeight: Appearance.spacing.normal + root.iconSize + Appearance.spacing.small + root.nameHeight + Appearance.spacing.small
    readonly property real fieldHeight: 40
    readonly property real dotsHeight: 6 + 2 * Appearance.spacing.normal
    readonly property TextInput searchInput: field.input
    readonly property bool searching: field.input.activeFocus
    readonly property alias frames: frameLog.text

    // the column is the same size whatever it shows, so typing never moves its edge
    implicitWidth: root.columns * root.cellWidth + 2 * root.pad
    implicitHeight: root.pad + root.fieldHeight + root.rows * root.cellHeight + root.dotsHeight

    FontMetrics {
        id: nameMetrics
        font.family: Appearance.font.family.main
        font.pixelSize: Appearance.font.pixelSize.smaller
    }

    property string query: ""
    readonly property var prefix: Config.options.search.prefix
    // something typed: the list stands where the grid was
    readonly property bool listing: root.query.trim().length > 0
    readonly property bool emojiScope: root.listing && root.query.startsWith(root.prefix.emojis)
    readonly property string mode: !root.listing ? "grid" : root.emojiScope ? "emoji" : "list"
    // 0 the grid, 1 the list: the one value both fade on
    property real listed: root.listing ? 1 : 0
    Behavior on listed {
        id: listedMotion
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }

    property int selectedIndex: 0
    // the selection was last moved by a key or by typing: it wears the ring; the pointer moves only the plate
    property bool keyed: true

    // What counts as an app someone actually opens, versus a tool that only exists because something else installed
    // it. Front is checked before tools so an IDE stays an IDE and is not demoted for also being tagged Development.
    readonly property var frontCategories: ["WebBrowser", "IDE", "TextEditor", "TerminalEmulator", "Office", "FileManager", "AudioVideo", "Audio", "Video", "Graphics", "Photography", "InstantMessaging", "Chat", "Email", "Player", "Game", "Spreadsheet", "WordProcessor", "Presentation"]
    readonly property var toolCategories: ["Settings", "System", "HardwareSettings", "Monitor", "Development", "Building", "Debugger", "Profiling", "RevisionControl", "Translation", "Documentation", "ConsoleOnly"]
    // AI apps rarely carry a category that says so - most ship Utility or nothing - so they are named outright.
    readonly property var frontNames: ["claude", "chatgpt", "lm studio", "lmstudio", "ollama", "openwork", "cursor", "windsurf", "jan", "msty", "obsidian", "zed"]

    function tier(entry) {
        const name = (entry.name ?? "").toLowerCase();
        if (root.frontNames.some(n => name.indexOf(n) !== -1))
            return 0;
        const cats = entry.categories ?? [];
        if (cats.some(c => root.frontCategories.indexOf(c) !== -1))
            return 0;
        if (cats.some(c => root.toolCategories.indexOf(c) !== -1))
            return 2;
        return 1;
    }

    // Anything actually launched leads, whatever it is - a tool you reach for daily should not be buried on page two.
    // Past that, user-facing apps come before tools, and ties fall back to alphabetical so the grid is stable.
    readonly property var apps: AppSearch.list
        .filter(a => !a.noDisplay)
        .slice()
        .sort((a, b) => {
            const scoreA = LaunchpadUsage.score(a.id);
            const scoreB = LaunchpadUsage.score(b.id);
            if (scoreA !== scoreB)
                return scoreB - scoreA;
            const tierA = root.tier(a);
            const tierB = root.tier(b);
            if (tierA !== tierB)
                return tierA - tierB;
            return a.name.localeCompare(b.name);
        })

    // as the column comes out: the grid's first page, or the scope a door asked for (LaunchpadState.query)
    function reset() {
        root.selectedIndex = 0;
        root.keyed = true;
        root.launchingId = "";
        launchCloseTimer.stop();
        pager.goTo(0, false);
        root.setQuery(LaunchpadState.query);
        frameLog.start();
        // Claiming focus here alone is not enough: reset() runs the moment the state flips, before the layer surface
        // is mapped, so the grab lands on a window that does not exist yet and typing goes nowhere.
        focusTimer.restart();
    }

    // gone from the screen: nothing typed, so the engine stops answering a query no one sees
    function clear() {
        root.setQuery("");
    }

    // the field and the engine to this text at once, with no fade: the column is coming out or has gone
    function setQuery(text: string): void {
        listedMotion.enabled = false;
        searchInput.text = text;
        root.query = text;
        LauncherSearch.query = text;
        listedMotion.enabled = true;
    }

    Timer {
        id: focusTimer
        interval: 60
        repeat: false
        onTriggered: root.focusField("")
    }

    function focusField(typed: string): void {
        searchInput.forceActiveFocus();
        if (typed.length > 0)
            searchInput.insert(searchInput.cursorPosition, typed);
        else
            searchInput.cursorPosition = searchInput.text.length;
    }

    function close() {
        LaunchpadState.close();
    }

    // The app is started immediately and the card lingers a beat, rather than the other way round: delaying execute()
    // to play an animation would make the app genuinely slower to appear. The pause only exists so the click is
    // acknowledged before the card goes.
    property string launchingId: ""

    Timer {
        id: launchCloseTimer
        interval: 430
        repeat: false
        onTriggered: root.close()
    }

    function launch(entry) {
        if (!entry || root.launchingId.length > 0)
            return;
        root.launchingId = entry.id;
        LaunchpadUsage.record(entry.id);
        LauncherSearch.launch(entry);
        launchCloseTimer.restart();
    }

    // Selection drives the page, not the other way round: arrowing off the edge of a page carries the view with it.
    function select(index) {
        root.keyed = true;
        if (root.apps.length === 0)
            return;
        root.selectedIndex = Math.max(0, Math.min(root.apps.length - 1, index));
        pager.goTo(Math.floor(root.selectedIndex / root.pageSize), true);
    }

    // Escape puts a Quick Look away first, then what is typed, then the column
    function back(): void {
        if (FileSearch.closeQuicklook())
            return;
        if (searchInput.text.length > 0)
            searchInput.text = "";
        else
            root.close();
    }

    // where the keys are, for the tests (IPC launchpad keys)
    function keyState(): var {
        const state = root.mode === "list" ? results.keyState() : { "current": root.mode === "emoji" ? emoji.currentIndex : root.selectedIndex, "rows": [] };
        state.mode = root.mode;
        state.field = searchInput.activeFocus;
        state.query = root.query;
        state.fg = String(root.scheme.fg);
        state.subtext = String(root.scheme.subtext);
        state.focusItem = String(root.Window.activeFocusItem);
        state.hint = pasteHint.visible ? pasteHint.said : "";
        return state;
    }

    Timer {
        id: answering
        interval: 500 // a typing pause and fd's debounce, not a motion
    }

    LaunchpadFrames {
        id: frameLog
        listing: root.listing
        rows: results.rowCount
    }

    LaunchpadKeys {
        id: keys
        content: root
        results: results
        emoji: emoji
        input: field.input
    }

    // MouseArea, not WheelHandler: that filters on a single `orientation` and drops any event with no delta along
    // it, which is every straight-across two-finger swipe. The list scrolls itself, above this.
    MouseArea {
        anchors.fill: parent
        onWheel: event => {
            if (!root.listing)
                pager.handleScroll(event);
        }
    }

    LaunchpadField {
        id: field
        x: root.pad
        y: root.pad
        width: root.width - 2 * root.pad
        height: root.fieldHeight
        scheme: root.scheme
        active: root.active
        onEdited: text => {
            root.query = text;
            answering.restart();
            results.browsing = false;
            if (LauncherSearch.query !== text)
                LauncherSearch.query = text;
        }
        onPressed: event => keys.press(event)
    }

    // "Show all" writes the query: the field follows
    Connections {
        target: LauncherSearch
        enabled: root.active
        function onQueryChanged() {
            if (searchInput.text !== LauncherSearch.query)
                searchInput.text = LauncherSearch.query;
        }
        function onScopeSwitched() {
            root.focusField("");
        }
    }

    LaunchpadPager {
        id: pager
        objectName: "launchpadGrid"
        x: root.pad
        y: field.y + field.height
        width: root.columns * root.cellWidth
        height: root.rows * root.cellHeight
        visible: root.listed < 1
        opacity: 1 - root.listed
        scheme: root.scheme
        apps: root.apps
        columns: root.columns
        rows: root.rows
        cellWidth: root.cellWidth
        cellHeight: root.cellHeight
        iconSize: root.iconSize
        // no cell is chosen while the list stands in the grid's place
        selectedIndex: root.listing ? -1 : root.selectedIndex
        keyed: root.keyed
        launchingId: root.launchingId
        onActivated: entry => root.launch(entry)
        onHovered: index => {
            root.keyed = false;
            root.selectedIndex = index;
        }
        // Carry the keyboard selection along, or arrowing after a swipe jumps back to a page no longer on screen.
        onPageTurned: page => root.selectedIndex = Math.min(root.apps.length - 1, page * root.pageSize)
    }

    Row {
        id: pageDots
        anchors {
            horizontalCenter: pager.horizontalCenter
            verticalCenter: parent.bottom
            verticalCenterOffset: -root.dotsHeight / 2
        }
        spacing: Appearance.spacing.normal
        // the row keeps its place with one page, so the card does not change size
        visible: pager.pageCount > 1 && root.listed < 1
        opacity: 1 - root.listed

        Repeater {
            model: pager.pageCount

            delegate: Rectangle {
                required property int index
                // Read off the live position rather than the settled page, so the dots hand over as the grid is dragged.
                readonly property real near: Math.max(0, 1 - Math.abs(pager.position - index))
                width: 6
                height: 6
                radius: 3
                color: root.mix(root.scheme.inactive, root.scheme.fg, near)

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    cursorShape: Qt.PointingHandCursor
                    onClicked: pager.goTo(parent.index, true)
                }
            }
        }
    }

    // where the grid and its dots were, to the column's foot
    Item {
        id: answers
        objectName: "launchpadAnswers"
        x: root.pad
        y: field.y + field.height + Appearance.spacing.small
        width: root.width - 2 * root.pad
        height: root.height - y - root.pad
        visible: root.listed > 0
        opacity: root.listed

        LaunchpadResults {
            id: results
            width: parent.width
            height: parent.height - (pasteHint.visible ? pasteHint.height : 0)
            visible: root.mode !== "emoji"
            scheme: root.scheme
            live: root.active && root.mode === "list"
            marks: StringUtils.cleanOnePrefix(root.query, LauncherSearch.allPrefixes)
            onRan: keepOpen => {
                if (!keepOpen)
                    root.close();
            }
            onBackToField: typed => root.focusField(typed)
        }

        LaunchpadPasteHint {
            id: pasteHint
            width: parent.width
            anchors.bottom: parent.bottom
            visible: root.mode === "list" && root.query.startsWith(root.prefix.clipboard) && results.rowCount > 0
            scheme: root.scheme
        }

        LaunchpadEmoji {
            id: emoji
            anchors.fill: parent
            visible: root.mode === "emoji"
            scheme: root.scheme
            live: root.active && root.mode === "emoji"
            onRan: keepOpen => {
                if (!keepOpen)
                    root.close();
            }
        }

        StyledText {
            anchors.centerIn: parent
            width: parent.width - 2 * root.pad
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            // not while the answer may still be on its way (files come after fd's debounce)
            visible: root.listing && (root.mode === "emoji" ? emoji.rowCount : results.rowCount) === 0 && !answering.running
            // what was typed, less its sigil; a scope with nothing in it and nothing typed (no clipboard history yet) says so
            readonly property string typed: StringUtils.cleanOnePrefix(root.query, LauncherSearch.allPrefixes).trim()
            text: typed === "" ? Translation.tr("Nothing here yet") : Translation.tr("Nothing matches “%1”").arg(typed)
            color: root.scheme.subtext
            font.pixelSize: Appearance.font.pixelSize.normal
        }
    }

    function mix(from: color, to: color, p: real): color {
        const at = (a, b) => a + (b - a) * p;
        return Qt.rgba(at(from.r, to.r), at(from.g, to.g), at(from.b, to.b), at(from.a, to.a));
    }
}
