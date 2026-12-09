import qs.services
import QtQuick

// The keys the field takes for the column (LaunchpadContent). Nothing typed: the arrows walk the grid, Page Up and
// Page Down turn its page, Enter opens. Something typed: Up and Down move the current row, Enter runs it, Right at the
// end of the text or Tab reaches its actions, Space previews a file once the keys have moved onto it, Shift+Enter and
// Shift+Delete copy and take out a clipboard entry. In the emoji scope the arrows walk its grid. Escape everywhere: a
// preview, then what is typed, then the column.
QtObject {
    id: keys

    required property var content
    required property var results
    required property var emoji
    required property TextInput input

    readonly property int listPage: 8

    function press(event): void {
        if (event.key === Qt.Key_Escape) {
            keys.content.back();
            event.accepted = true;
        } else if (!keys.content.listing) {
            keys.grid(event);
        } else if (keys.content.mode === "emoji") {
            keys.emojiKey(event);
        } else {
            keys.list(event);
        }
    }

    function grid(event): void {
        const c = keys.content;
        const steps = {
            [Qt.Key_Left]: -1,
            [Qt.Key_Right]: 1,
            [Qt.Key_Up]: -c.columns,
            [Qt.Key_Down]: c.columns,
            [Qt.Key_PageUp]: -c.pageSize,
            [Qt.Key_PageDown]: c.pageSize
        };
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
            c.launch(c.apps[c.selectedIndex]);
        else if (event.key in steps)
            c.select(c.selectedIndex + steps[event.key]);
        else if (event.key === Qt.Key_Home)
            c.select(0);
        else if (event.key === Qt.Key_End)
            c.select(c.apps.length - 1);
        else if (event.key !== Qt.Key_Tab && event.key !== Qt.Key_Backtab)
            return;
        event.accepted = true;
    }

    function list(event): void {
        const r = keys.results;
        const atEnd = keys.input.cursorPosition === keys.input.text.length && keys.input.selectedText === "";
        const plain = event.modifiers === Qt.NoModifier;
        let taken = true;
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (!(event.modifiers & Qt.ShiftModifier) || !r.copyCurrent())
                r.run(r.currentIndex);
        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Down)
            r.move(event.key === Qt.Key_Up ? -1 : 1);
        else if (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown)
            r.move(event.key === Qt.Key_PageUp ? -keys.listPage : keys.listPage);
        else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)
            r.enterActions();
        else if (event.key === Qt.Key_Right && plain && atEnd)
            taken = r.enterActions();
        else if (event.key === Qt.Key_Space && plain && r.browsing && (r.currentEntry?.previewPath ?? "") !== "")
            FileSearch.toggleQuicklook(r.currentEntry.previewPath);
        else if (event.key === Qt.Key_Delete && event.modifiers === Qt.ShiftModifier)
            taken = r.deleteCurrent();
        else
            taken = false;
        if (taken)
            event.accepted = true;
    }

    function emojiKey(event): void {
        const e = keys.emoji;
        const steps = {
            [Qt.Key_Left]: -1,
            [Qt.Key_Right]: 1,
            [Qt.Key_Up]: -e.columns,
            [Qt.Key_Down]: e.columns
        };
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
            e.run(e.currentIndex);
        else if (event.key in steps)
            e.move(steps[event.key]);
        else if (event.key !== Qt.Key_Tab && event.key !== Qt.Key_Backtab)
            return;
        event.accepted = true;
    }
}
