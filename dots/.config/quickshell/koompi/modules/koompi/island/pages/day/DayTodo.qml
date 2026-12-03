import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import qs.modules.koompi.island

// a task ticked here stays, struck through, until the page closes, so a slip can be unticked
ColumnLayout {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    property alias field: addField
    property var ticked: []
    // the last delete or clear, so one press puts it back: [{ item, index }] in list order
    property var undoable: []
    readonly property int doneCount: Todo.list.filter(t => t.done).length
    readonly property var rows: Todo.list.map((t, i) => ({
                "content": t.content,
                "done": t.done,
                "index": i
            })).filter(r => !r.done || root.ticked.includes(r.content))

    function reset(): void {
        root.ticked = [];
        root.undoable = [];
        addField.text = "";
    }

    function toggle(row: var): void {
        if (row.done) {
            Todo.markUnfinished(row.index);
        } else {
            Todo.markDone(row.index);
            root.ticked = root.ticked.concat([row.content]);
        }
    }

    function remove(indexes: var): void {
        root.undoable = indexes.map(i => ({
                    "item": Todo.list[i],
                    "index": i
                }));
        indexes.slice().sort((a, b) => b - a).forEach(i => Todo.deleteItem(i));
    }

    function undo(): void {
        root.undoable.forEach(u => {
            Todo.addItem(u.item);
            Todo.moveItem(Todo.list.length - 1, u.index);
        });
        root.undoable = [];
    }

    function add(): void {
        const task = addField.text.trim();
        if (task.length === 0)
            return;
        Todo.addTask(task);
        root.undoable = [];
        addField.text = "";
    }

    spacing: Appearance.spacing.small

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
            onClicked: root.remove(Todo.list.map((t, i) => t.done ? i : -1).filter(i => i >= 0))
        }
        IslandPill {
            objectName: "day-todo-undo"
            visible: root.undoable.length > 0
            label: root.undoable.length === 1 ? Translation.tr("Deleted. Undo") : Translation.tr("%1 deleted. Undo").arg(root.undoable.length)
            onClicked: root.undo()
        }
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
                onToggled: root.toggle(modelData)
                onDeleteRequested: root.remove([modelData.index])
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
        placeholderText: Translation.tr("Add a task")
        onAccepted: root.add()
    }
}
