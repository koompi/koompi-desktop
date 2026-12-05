pragma ComponentBehavior: Bound

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import Quickshell

// What the apps card holds, top to bottom: the search field, the grid, the page dots. Nothing else. The first page is
// the apps used most; typing filters; arrows, Enter, PageUp and PageDown work from the field, which keeps the keyboard.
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
    readonly property bool searching: searchInput.activeFocus

    // the card is the same size whatever the page holds, so filtering never moves its edge
    implicitWidth: root.columns * root.cellWidth + 2 * root.pad
    implicitHeight: root.pad + root.fieldHeight + root.rows * root.cellHeight + root.dotsHeight

    FontMetrics {
        id: nameMetrics
        font.family: Appearance.font.family.main
        font.pixelSize: Appearance.font.pixelSize.smaller
    }

    property string query: ""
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
    readonly property var allApps: AppSearch.list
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
    readonly property var apps: root.query.length === 0
        ? root.allApps
        : AppSearch.fuzzyQuery(root.query).filter(a => !a.noDisplay)

    function reset() {
        root.query = "";
        root.selectedIndex = 0;
        root.keyed = true;
        root.launchingId = "";
        launchCloseTimer.stop();
        pager.goTo(0, false);
        searchInput.text = "";
        // Claiming focus here alone is not enough: reset() runs the moment the state flips, before the layer surface
        // is mapped, so the grab lands on a window that does not exist yet and typing goes nowhere.
        focusTimer.restart();
    }

    Timer {
        id: focusTimer
        interval: 60
        repeat: false
        onTriggered: searchInput.forceActiveFocus()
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

    onQueryChanged: {
        root.selectedIndex = 0;
        root.keyed = true;
        pager.goTo(0, false);
    }

    // MouseArea, not WheelHandler: that filters on a single `orientation` and drops any event with no delta along
    // it, which is every straight-across two-finger swipe.
    MouseArea {
        anchors.fill: parent
        onWheel: event => pager.handleScroll(event)
    }

    Item {
        id: field
        x: root.pad
        y: root.pad
        width: root.width - 2 * root.pad
        height: root.fieldHeight

        MaterialSymbol {
            id: searchIcon
            anchors {
                left: parent.left
                leftMargin: Appearance.spacing.normal
                verticalCenter: parent.verticalCenter
            }
            text: "search"
            iconSize: Appearance.font.pixelSize.larger
            color: root.scheme.subtext
        }

        StyledTextInput {
            id: searchInput
            objectName: "launchpadSearch"
            anchors {
                left: searchIcon.right
                leftMargin: Appearance.spacing.normal
                right: parent.right
                rightMargin: Appearance.spacing.normal
                verticalCenter: parent.verticalCenter
            }
            focus: true
            clip: true
            selectByMouse: true
            color: root.scheme.fg
            font.pixelSize: Appearance.font.pixelSize.normal
            selectionColor: root.scheme.accent
            selectedTextColor: root.scheme.onAccent
            onTextChanged: root.query = text

            StyledText {
                anchors.fill: parent
                visible: searchInput.text.length === 0
                text: Translation.tr("Search apps")
                color: root.scheme.subtext
                font.pixelSize: Appearance.font.pixelSize.normal
                elide: Text.ElideRight
            }

            Keys.onPressed: event => {
                const steps = {
                    [Qt.Key_Left]: -1,
                    [Qt.Key_Right]: 1,
                    [Qt.Key_Up]: -root.columns,
                    [Qt.Key_Down]: root.columns,
                    [Qt.Key_PageUp]: -root.pageSize,
                    [Qt.Key_PageDown]: root.pageSize
                };
                if (event.key === Qt.Key_Escape) {
                    if (root.query.length > 0)
                        searchInput.text = "";
                    else
                        root.close();
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    root.launch(root.apps[root.selectedIndex]);
                } else if (event.key in steps) {
                    root.select(root.selectedIndex + steps[event.key]);
                } else if (event.key === Qt.Key_Home && root.query.length === 0) {
                    root.select(0);
                } else if (event.key === Qt.Key_End && root.query.length === 0) {
                    root.select(root.apps.length - 1);
                } else {
                    return;
                }
                event.accepted = true;
            }
        }
    }

    LaunchpadPager {
        id: pager
        x: root.pad
        y: field.y + field.height
        width: root.columns * root.cellWidth
        height: root.rows * root.cellHeight
        scheme: root.scheme
        apps: root.apps
        columns: root.columns
        rows: root.rows
        cellWidth: root.cellWidth
        cellHeight: root.cellHeight
        iconSize: root.iconSize
        selectedIndex: root.selectedIndex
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

    StyledText {
        anchors.centerIn: pager
        width: pager.width - 2 * root.pad
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        visible: root.apps.length === 0
        text: Translation.tr("No apps match “%1”").arg(root.query)
        color: root.scheme.subtext
        font.pixelSize: Appearance.font.pixelSize.normal
    }

    Row {
        id: pageDots
        anchors {
            horizontalCenter: pager.horizontalCenter
            verticalCenter: parent.bottom
            verticalCenterOffset: -root.dotsHeight / 2
        }
        spacing: Appearance.spacing.normal
        // the row keeps its place with one page, so the card does not change size as a search narrows
        visible: pager.pageCount > 1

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

    function mix(from: color, to: color, p: real): color {
        const at = (a, b) => a + (b - a) * p;
        return Qt.rgba(at(from.r, to.r), at(from.g, to.g), at(from.b, to.b), at(from.a, to.a));
    }
}
