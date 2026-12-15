import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import qs.modules.koompi.island

// The to-do list, grouped by when it is due, as koompi-todo orders it (services/Todo.qml). One line adds a task, and
// what was read from it (date, repeat, priority) shows above the line before Enter. A task ticked here stays, struck through, until the page closes, so a slip can be
// unticked.
ColumnLayout {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    property alias field: addField
    property var ticked: []
    // the last delete or clear, so one press puts it back: [{ item, index }] in list order
    property var undoable: []
    // the id of the task whose line is in the field, "" when the field adds
    property string editing: ""
    readonly property int doneCount: Todo.list.filter(t => t.done).length
    // the day, not the minute: the rows are built again when it turns, not every time the clock ticks, which would
    // throw away the scroll and the keyboard's place
    readonly property string today: Qt.formatDate(DateTime.clock.date, "yyyy-MM-dd")
    readonly property date now: new Date(`${root.today}T12:00`)
    // what is still to do, and a tick from this page in place, struck through, so a slip is unticked where it was
    readonly property var open: Todo.list.filter(t => !t.done || root.ticked.includes(t.id))
    // and under them what was ticked today anywhere else, so a tick made by mistake is found again the same day
    readonly property var doneToday: Todo.list.filter(t => t.done && !root.ticked.includes(t.id) && (t.done_at ?? "").startsWith(root.today))
        .map(t => Object.assign({}, t, {
                "section": "done"
            }))
    readonly property var shown: root.open.concat(root.doneToday)
    readonly property var rows: {
        const headed = root.shown.some(t => t.section !== "none");
        return root.shown.map((t, i) => Object.assign({}, t, {
                    "late": t.section === "overdue",
                    "heading": headed && t.section !== root.shown[i - 1]?.section ? root.sectionName(t.section) : "",
                    "meta": t.section === "done" ? "" : root.meta(t)
                }));
    }
    // one line on where the day stands, when anything is dated
    readonly property string summary: {
        const open = root.open.filter(t => !t.done);
        if (!open.some(t => t.section !== "none"))
            return "";
        const late = open.filter(t => t.section === "overdue").length;
        const today = open.filter(t => t.section === "today").length;
        const parts = [];
        if (late > 0)
            parts.push(Translation.tr("%1 overdue").arg(late));
        parts.push(Translation.tr("%1 due today").arg(today));
        parts.push(Translation.tr("Next: %1").arg(open[0].content));
        return parts.join(" · ");
    }
    // what koompi-todo read from the line, asked a moment after the last key
    property string preview: ""

    function readLine(): void {
        const text = addField.text.trim();
        if (text.length === 0 || !Todo.smart) {
            root.preview = "";
            return;
        }
        Todo.parse(text, read => {
            if (read && addField.text.trim() === text)
                root.preview = root.meta(read);
        });
    }

    function sectionName(id: string): string {
        return {
            "overdue": Translation.tr("Overdue"),
            "today": Translation.tr("Today"),
            "tomorrow": Translation.tr("Tomorrow"),
            "week": Translation.tr("Next 7 days"),
            "later": Translation.tr("Later"),
            "none": Translation.tr("No date"),
            "done": Translation.tr("Done today")
        }[id];
    }

    function dayName(due: string): string {
        const at = new Date(`${due.slice(0, 10)}T12:00`);
        const tomorrow = new Date(root.now.getFullYear(), root.now.getMonth(), root.now.getDate() + 1);
        if (at.toDateString() === root.now.toDateString())
            return Translation.tr("Today");
        if (at.toDateString() === tomorrow.toDateString())
            return Translation.tr("Tomorrow");
        return at.toLocaleDateString(Qt.locale(), at.getFullYear() === root.now.getFullYear() ? "ddd d MMM" : "d MMM yyyy");
    }

    // "Fri 18 Dec 5:00 PM · Every week · High"
    function meta(task: var): string {
        const parts = [];
        if (task.due) {
            const time = Todo.when(task);
            parts.push(time.length > 0 ? `${root.dayName(task.due)} ${time}` : root.dayName(task.due));
        }
        if (task.repeat)
            parts.push({
                "daily": Translation.tr("Every day"),
                "weekly": Translation.tr("Every week"),
                "monthly": Translation.tr("Every month"),
                "weekdays": Translation.tr("Every weekday")
            }[task.repeat]);
        if (task.priority)
            parts.push([Translation.tr("High"), Translation.tr("Medium"), Translation.tr("Low")][task.priority - 1]);
        return parts.join(" · ");
    }

    // each time the page opens: sections as of now, should a change have been missed
    function reset(): void {
        Todo.refresh();
        root.ticked = [];
        root.undoable = [];
        root.editing = "";
        addField.text = "";
    }

    function toggle(row: var): void {
        if (row.done) {
            Todo.markUnfinished(row.id);
        } else {
            root.ticked = root.ticked.concat([row.id]);
            Todo.markDone(row.id);
        }
    }

    function edit(row: var): void {
        root.editing = row.id;
        addField.text = row.line;
        addField.forceActiveFocus();
    }

    function stopEditing(): void {
        root.editing = "";
        addField.text = "";
    }

    // the removed tasks come back from koompi-todo with their places, for undo
    function remove(ids: var): void {
        root.stopEditing();
        Todo.remove(ids, gone => root.undoable = gone);
    }

    function undo(): void {
        Todo.restore(root.undoable);
        root.undoable = [];
    }

    function add(): void {
        const task = addField.text.trim();
        if (task.length === 0)
            return;
        if (root.editing.length > 0)
            Todo.update(root.editing, task);
        else
            Todo.addTask(task);
        root.editing = "";
        root.undoable = [];
        addField.text = "";
    }

    // the row at i, or the field past the last one
    function focusRow(i: int): void {
        if (i >= root.rows.length) {
            addField.forceActiveFocus();
            return;
        }
        const at = Math.max(0, i);
        list.positionViewAtIndex(at, ListView.Contain);
        list.itemAtIndex(at)?.takeFocus();
    }

    // a change rebuilds the rows, so a keyboard on a row goes back to where it was once they are there; a click leaves
    // the keyboard where it was, in the field
    function act(at: int, change: var): void {
        const onRow = list.activeFocus;
        change();
        if (onRow)
            Qt.callLater(() => root.focusRow(Math.min(at, root.rows.length - 1)));
    }

    spacing: Appearance.spacing.small

    // a moment after the last key, so a fast typist sends one question, not one a letter
    Timer {
        id: reading
        interval: 120
        onTriggered: root.readLine()
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.minimumHeight: clearDone.implicitHeight
        spacing: Appearance.spacing.small

        StyledText {
            Layout.fillWidth: true
            elide: Text.ElideRight
            font.family: Appearance.font.family.title
            font.variableAxes: Appearance.font.variableAxes.title
            font.pixelSize: Appearance.font.pixelSize.large
            color: root.scheme.fg
            text: Translation.tr("To-do")
        }
        StyledText {
            objectName: "day-todo-count"
            visible: Todo.list.length > 0 && root.undoable.length === 0
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: root.scheme.subtext
            text: Translation.tr("%1 of %2 done").arg(root.doneCount).arg(Todo.list.length)
        }
        IslandIconButton {
            id: clearDone
            visible: root.doneCount > 0 && root.undoable.length === 0
            symbol: "playlist_remove"
            tip: Translation.tr("Remove done tasks")
            colIcon: root.scheme.subtext
            onClicked: root.remove(Todo.list.filter(t => t.done).map(t => t.id))
        }
        IslandPill {
            objectName: "day-todo-undo"
            visible: root.undoable.length > 0
            label: root.undoable.length === 1 ? Translation.tr("Deleted. Undo") : Translation.tr("%1 deleted. Undo").arg(root.undoable.length)
            onClicked: root.undo()
        }
    }

    StyledText {
        objectName: "day-todo-summary"
        Layout.fillWidth: true
        visible: root.summary.length > 0
        elide: Text.ElideRight
        font.pixelSize: Appearance.font.pixelSize.smaller
        color: root.scheme.subtext
        textFormat: Text.PlainText
        text: root.summary
    }

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        StyledListView {
            id: list
            objectName: "day-todo-list"
            anchors.fill: parent
            clip: true
            spacing: 0
            animateAppearance: false
            model: root.rows
            delegate: TodoRow {
                width: ListView.view.width
                onToggled: root.act(index, () => root.toggle(modelData))
                onDeleteRequested: root.act(index, () => root.remove([modelData.id]))
                onEditRequested: root.edit(modelData)
                onPostponeRequested: root.act(index, () => Todo.postpone(modelData.id))
                onPriorityRequested: priority => root.act(index, () => Todo.setPriority(modelData.id, priority))
                onStepRequested: step => root.focusRow(index + step)
                onEndRequested: last => root.focusRow(last ? root.rows.length - 1 : 0)
                onFieldRequested: addField.forceActiveFocus()
            }

            IslandScrollTint {
                view: list
                value: root.scheme.subtext
            }
        }
        StyledText {
            anchors.centerIn: parent
            width: parent.width
            visible: root.rows.length === 0
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            font.pixelSize: Appearance.font.pixelSize.small
            color: root.scheme.subtext
            text: Translation.tr("Nothing left to do")
        }
    }

    // what Enter will do with the line, said before it does it
    StyledText {
        objectName: "day-todo-preview"
        Layout.fillWidth: true
        visible: text.length > 0
        elide: Text.ElideRight
        leftPadding: Appearance.spacing.normal
        font.pixelSize: Appearance.font.pixelSize.smaller
        color: root.scheme.fg
        textFormat: Text.PlainText
        text: root.editing.length === 0 ? root.preview : [Translation.tr("Editing, Esc keeps it as it was"), root.preview].filter(s => s.length > 0).join(" · ")
    }

    ToolbarTextField {
        id: addField
        objectName: "day-todo-field"
        Layout.fillWidth: true
        Layout.fillHeight: false
        padding: Appearance.spacing.small
        leftPadding: Appearance.spacing.normal
        colBackground: root.scheme.element
        color: root.scheme.fg
        placeholderTextColor: root.scheme.subtext
        selectionColor: root.scheme.accent
        selectedTextColor: root.scheme.onAccent
        placeholderText: Translation.tr("Add a task: call Dara fri 5pm !!")
        onAccepted: root.add()
        onTextChanged: reading.restart()
        Keys.onUpPressed: root.focusRow(root.rows.length - 1)
        Keys.onEscapePressed: event => {
            if (root.editing.length > 0)
                root.stopEditing();
            else
                event.accepted = false;
        }
    }
}
