pragma ComponentBehavior: Bound

import "../../../services/launcherSearch/ranking.js" as Ranking
import Qt.labs.synchronizer
import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Layouts
import Quickshell

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

Item { // Wrapper
    id: root

    readonly property string xdgConfigHome: Directories.config
    readonly property int typingDebounceInterval: 200
    readonly property int typingResultLimit: 15 // Should be enough to cover the whole view

    property string searchingText: LauncherSearch.query
    property bool showResults: searchingText != ""
    // An empty query is no longer an empty panel: it answers with recents. The
    // list, the separator and the footer follow what is actually there.
    readonly property bool hasResults: appResults.count > 0

    // Shown once results are being navigated, where the query is already typed
    // and the keys are what is left to learn.
    readonly property var keyHints: [
        ({
                key: "↵",
                label: Translation.tr("Open")
            }),
        ({
                key: "↑↓",
                label: Translation.tr("Move")
            }),
        ({
                key: "⇥",
                label: Translation.tr("Complete")
            }),
        ({
                key: "Esc",
                label: Translation.tr("Close")
            })
    ].concat((appResults.currentItem?.actionCount ?? 0) > 0 ? [({
                    key: "→",
                    label: Translation.tr("Actions")
                })] : [])
    implicitWidth: searchWidgetContent.implicitWidth + Appearance.sizes.elevationMargin * 2
    implicitHeight: searchWidgetContent.implicitHeight + searchBar.verticalPadding * 2 + Appearance.sizes.elevationMargin * 2

    function focusFirstItem() {
        appResults.currentIndex = 0;
    }

    // The query the list on screen answers. While it is the same query, rows that
    // arrive late (files, a translation) slot in without moving the cursor.
    property string settledQuery: ""
    readonly property int smallText: Math.max(12, Appearance.font.pixelSize.smaller)

    function applyResults(rows) {
        const heldKey = appResults.currentItem?.entry?.key ?? "";
        const holdCursor = appResults.activeFocus && root.settledQuery === LauncherSearch.query;
        resultModel.values = rows;
        root.settledQuery = LauncherSearch.query;
        if (appResults.count === 0)
            return;
        if (holdCursor)
            appResults.currentIndex = Ranking.stableIndex(heldKey, rows.map(row => row.key), appResults.currentIndex);
        else
            root.focusFirstItem();
    }

    function focusSearchInput() {
        searchBar.forceFocus();
    }

    // where the keys are, for the tests (IPC search keys): the current row, the field, and every row's marks
    function keyState(): var {
        const rows = [];
        for (let i = 0; i < appResults.count; i++)
            rows.push(appResults.itemAtIndex(i)?.keyReport() ?? null);
        return { "current": appResults.currentIndex, "field": searchBar.searchInput.activeFocus, "focusItem": String(root.Window.activeFocusItem), "rows": rows, "hints": root.keyHints.map(h => h.key + " " + h.label) };
    }

    function disableExpandAnimation() {
        searchBar.animateWidth = false;
    }

    function cancelSearch() {
        searchBar.searchInput.selectAll();
        LauncherSearch.query = "";
        searchBar.animateWidth = true;
    }

    function setSearchingText(text) {
        searchBar.searchInput.text = text;
        LauncherSearch.query = text;
    }

    Keys.onPressed: event => {
        // Prevent Esc and Backspace from registering
        if (event.key === Qt.Key_Escape)
            return;

        // Handle Backspace: focus and delete character if not focused
        if (event.key === Qt.Key_Backspace) {
            if (!searchBar.searchInput.activeFocus) {
                root.focusSearchInput();
                if (event.modifiers & Qt.ControlModifier) {
                    // Delete word before cursor
                    let text = searchBar.searchInput.text;
                    let pos = searchBar.searchInput.cursorPosition;
                    if (pos > 0) {
                        // Find the start of the previous word
                        let left = text.slice(0, pos);
                        let match = left.match(/(\s*\S+)\s*$/);
                        let deleteLen = match ? match[0].length : 1;
                        searchBar.searchInput.text = text.slice(0, pos - deleteLen) + text.slice(pos);
                        searchBar.searchInput.cursorPosition = pos - deleteLen;
                    }
                } else {
                    // Delete character before cursor if any
                    if (searchBar.searchInput.cursorPosition > 0) {
                        searchBar.searchInput.text = searchBar.searchInput.text.slice(0, searchBar.searchInput.cursorPosition - 1) + searchBar.searchInput.text.slice(searchBar.searchInput.cursorPosition);
                        searchBar.searchInput.cursorPosition -= 1;
                    }
                }
                // Always move cursor to end after programmatic edit
                searchBar.searchInput.cursorPosition = searchBar.searchInput.text.length;
                event.accepted = true;
            }
            // If already focused, let TextField handle it
            return;
        }

        // Only handle visible printable characters (ignore control chars, arrows, etc.)
        if (event.text && event.text.length === 1 && event.key !== Qt.Key_Enter && event.key !== Qt.Key_Return && event.key !== Qt.Key_Delete && event.text.charCodeAt(0) >= 0x20) // ignore control chars like Backspace, Tab, etc.
        {
            if (!searchBar.searchInput.activeFocus) {
                root.focusSearchInput();
                // Insert the character at the cursor position
                searchBar.searchInput.text = searchBar.searchInput.text.slice(0, searchBar.searchInput.cursorPosition) + event.text + searchBar.searchInput.text.slice(searchBar.searchInput.cursorPosition);
                searchBar.searchInput.cursorPosition += 1;
                event.accepted = true;
                root.focusFirstItem();
            }
        }
    }

    StyledRectangularShadow {
        target: searchWidgetContent
    }
    Rectangle { // Background
        id: searchWidgetContent
        anchors {
            top: parent.top
            horizontalCenter: parent.horizontalCenter
            topMargin: Appearance.sizes.elevationMargin
        }
        clip: true
        implicitWidth: columnLayout.implicitWidth
        implicitHeight: columnLayout.implicitHeight
        radius: searchBar.height / 2 + searchBar.verticalPadding
        color: Appearance.colors.colBackgroundSurfaceContainer
        border.width: 1
        // The outline carries the keyboard, matching the sidebar and cheatsheet.
        // `Window.active` is this surface's own focus, not `searchOpen`: the
        // sidebar can be open underneath and only one of them gets the keys.
        border.color: Window.active ? Appearance.colors.colPrimary : Appearance.colors.colLayer0Border

        Behavior on implicitHeight {
            id: searchHeightBehavior
            enabled: GlobalStates.searchOpen && root.showResults
            animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
        }

        ColumnLayout {
            id: columnLayout
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
            }
            spacing: 0

            // clip: true
            layer.enabled: true
            layer.effect: OpacityMask {
                maskSource: Rectangle {
                    width: searchWidgetContent.width
                    height: searchWidgetContent.width
                    radius: searchWidgetContent.radius
                }
            }

            SearchBar {
                id: searchBar
                property real verticalPadding: 4
                expanded: root.hasResults
                Layout.fillWidth: true
                Layout.leftMargin: 10
                Layout.rightMargin: 4
                Layout.topMargin: verticalPadding
                Layout.bottomMargin: verticalPadding
                Synchronizer on searchingText {
                    property alias source: root.searchingText
                }
            }

            Rectangle {
                // Separator
                visible: root.hasResults
                Layout.fillWidth: true
                height: 1
                color: Appearance.colors.colOutlineVariant
            }

            ListView { // App results
                id: appResults
                visible: root.hasResults
                Layout.fillWidth: true
                implicitHeight: Math.min(600, appResults.contentHeight + topMargin + bottomMargin)
                clip: true
                topMargin: 10
                bottomMargin: 10
                spacing: 2
                KeyNavigation.up: searchBar
                highlightMoveDuration: Appearance.animation.elementMoveSmall.duration

                onFocusChanged: {
                    if (focus)
                        appResults.currentIndex = 1;
                }

                Connections {
                    target: root
                    function onSearchingTextChanged() {
                        if (appResults.count > 0)
                            appResults.currentIndex = 0;
                    }
                }

                Timer {
                    id: debounceTimer
                    interval: root.typingDebounceInterval
                    onTriggered: root.applyResults(LauncherSearch.results ?? [])
                }

                Connections {
                    target: LauncherSearch
                    function onResultsChanged() {
                        root.applyResults(LauncherSearch.results.slice(0, root.typingResultLimit));
                        debounceTimer.restart();
                    }
                    function onScopeSwitched() {
                        root.focusSearchInput();
                        searchBar.searchInput.cursorPosition = searchBar.searchInput.text.length;
                    }
                }

                model: ScriptModel {
                    id: resultModel
                    objectProp: "key"
                }

                delegate: SearchItem {
                    id: searchItem
                    // The selectable item for each search result
                    required property var modelData
                    anchors.left: parent?.left
                    anchors.right: parent?.right
                    entry: modelData
                    query: StringUtils.cleanOnePrefix(root.searchingText, LauncherSearch.allPrefixes)

                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Tab) {
                            if (LauncherSearch.results.length === 0)
                                return;
                            const tabbedText = searchItem.modelData.name;
                            LauncherSearch.query = tabbedText;
                            searchBar.searchInput.text = tabbedText;
                            event.accepted = true;
                            root.focusSearchInput();
                        }
                    }
                }
            }

            Rectangle {
                // Footer separator
                visible: root.hasResults
                Layout.fillWidth: true
                height: 1
                color: Appearance.colors.colOutlineVariant
            }

            // Two things to say and only one row to say them in, so they take
            // turns: what else can be typed while the query is empty, and what
            // the keys do once there is a query to navigate.
            Flow {
                id: footer
                visible: root.hasResults
                Layout.fillWidth: true
                Layout.leftMargin: 16
                Layout.rightMargin: 16
                Layout.topMargin: 6
                Layout.bottomMargin: 6
                spacing: 10

                Repeater {
                    model: root.searchingText === "" ? LauncherSearch.scopeHints : root.keyHints
                    delegate: Row {
                        required property var modelData
                        spacing: 4
                        StyledText {
                            text: modelData.prefix ?? modelData.key
                            font.pixelSize: root.smallText
                            font.family: Appearance.font.family.monospace
                            color: Appearance.colors.colPrimary
                        }
                        StyledText {
                            text: modelData.label
                            font.pixelSize: root.smallText
                            color: Appearance.colors.colSubtext
                        }
                    }
                }
            }
        }
    }
}
