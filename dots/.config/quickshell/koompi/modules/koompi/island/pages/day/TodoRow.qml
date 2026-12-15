import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import qs.modules.koompi.island
import "../../vim-keys.js" as Vim

// One task: its box, its words, and under them when, how often and how much it matters. The first row of a section
// carries the section's name. Focused: Space ticks (and unticks), Up Down or j k walk, g G go to the first and last,
// i or o go to the add field, E edits, T puts it off a day, 1 2 3 set the priority (0 none), Delete deletes; the letters
// go by the key's place too, so they work under a Khmer layout.
Item {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    required property var modelData
    required property int index
    readonly property string content: root.modelData.content
    // with no koompi-todo the list is a plain one: nothing to put off, edit or rank
    readonly property bool smart: Todo.smart
    readonly property bool done: root.modelData.done
    readonly property int priority: root.modelData.priority
    readonly property bool late: root.modelData.late && !root.done
    readonly property bool hot: tick.hovered || actions.hovered || tick.activeFocus || actions.focused

    signal toggled
    signal deleteRequested
    signal editRequested
    signal postponeRequested
    signal priorityRequested(int priority)
    signal stepRequested(int step)
    signal endRequested(bool last)
    signal fieldRequested

    function takeFocus(): void {
        tick.forceActiveFocus(Qt.TabFocusReason);
    }

    objectName: "day-todo-row"
    implicitHeight: heading.height + Math.max(words.implicitHeight, Appearance.font.pixelSize.larger + 2 * Appearance.spacing.small) + Appearance.spacing.hairline

    // first: the probe in tests/test_island_day.sh ticks children[0]
    RippleButton {
        id: tick
        anchors.fill: parent
        anchors.topMargin: heading.height
        buttonRadius: Appearance.rounding.small
        colBackground: tick.activeFocus ? root.scheme.target.element : "transparent"
        colBackgroundHover: root.scheme.target.element
        colRipple: root.scheme.target.elementActive
        Accessible.role: Accessible.CheckBox
        Accessible.checkable: true
        Accessible.checked: root.done
        Accessible.name: meta.text.length > 0 ? `${root.content}, ${meta.text}` : root.content
        onClicked: root.toggled()

        Keys.onPressed: event => {
            if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
                return;
            const is = (key, scan) => event.key === key || Vim.place(event) === scan;
            const arrow = Vim.arrow(event);
            if (arrow === Qt.Key_Up)
                root.stepRequested(-1);
            else if (arrow === Qt.Key_Down)
                root.stepRequested(1);
            else if (event.key === Qt.Key_Home || (is(Qt.Key_G, 42) && !(event.modifiers & Qt.ShiftModifier)))
                root.endRequested(false);
            else if (event.key === Qt.Key_End || (is(Qt.Key_G, 42) && (event.modifiers & Qt.ShiftModifier)))
                root.endRequested(true);
            else if (is(Qt.Key_I, 31) || is(Qt.Key_O, 32))
                root.fieldRequested();
            else if (event.key === Qt.Key_Delete)
                root.deleteRequested();
            else if (!root.smart)
                return;
            else if (is(Qt.Key_E, 26) || event.key === Qt.Key_F2)
                root.editRequested();
            else if (is(Qt.Key_T, 28))
                root.postponeRequested();
            else if (is(Qt.Key_1, 10))
                root.priorityRequested(1);
            else if (is(Qt.Key_2, 11))
                root.priorityRequested(2);
            else if (is(Qt.Key_3, 12))
                root.priorityRequested(3);
            else if (is(Qt.Key_0, 19))
                root.priorityRequested(0);
            else
                return;
            event.accepted = true;
        }

        contentItem: RowLayout {
            spacing: Appearance.spacing.small

            Rectangle {
                Layout.alignment: Qt.AlignTop
                // centred on the first line, so a wrapped task keeps its box beside its start
                Layout.topMargin: (label.contentHeight / Math.max(1, label.lineCount) - implicitHeight) / 2 + Appearance.spacing.hairline
                Layout.leftMargin: Appearance.spacing.small
                implicitWidth: Appearance.font.pixelSize.normal
                implicitHeight: implicitWidth
                radius: Appearance.rounding.unsharpen
                color: root.done ? root.scheme.accent : "transparent"
                border.width: root.done ? 0 : 2
                border.color: root.priority === 1 ? root.scheme.error : root.priority === 2 ? root.scheme.accent : root.scheme.subtext

                MaterialSymbol {
                    anchors.centerIn: parent
                    visible: root.done
                    text: "check"
                    iconSize: Appearance.font.pixelSize.small
                    color: root.scheme.onAccent
                }
            }
            ColumnLayout {
                id: words
                Layout.fillWidth: true
                Layout.rightMargin: root.hot ? actions.width : 0
                spacing: 0

                StyledText {
                    id: label
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.font.pixelSize.small
                    font.strikeout: root.done
                    color: root.done ? root.scheme.subtext : root.scheme.fg
                    textFormat: Text.PlainText // a task's words as written, never markup
                    text: root.content
                }
                StyledText {
                    id: meta
                    objectName: "day-todo-meta"
                    Layout.fillWidth: true
                    visible: text.length > 0
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.font.pixelSize.smallest
                    color: root.late ? root.scheme.error : root.scheme.subtext
                    text: root.modelData.meta
                }
            }
        }
    }

    StyledText {
        id: heading
        objectName: "day-todo-heading"
        visible: root.modelData.heading.length > 0
        // its own padding above it, so the height never reads back through the text's layout
        height: visible ? implicitHeight : 0
        width: parent.width
        topPadding: Appearance.spacing.small
        leftPadding: Appearance.spacing.small
        wrapMode: Text.NoWrap
        elide: Text.ElideRight
        font.pixelSize: Appearance.font.pixelSize.smallest
        font.weight: Font.DemiBold
        color: root.modelData.section === "overdue" ? root.scheme.error : root.scheme.subtext
        text: root.modelData.heading
    }

    Row {
        id: actions
        readonly property bool hovered: postpone.hovered || edit.hovered || remove.hovered
        readonly property bool focused: postpone.activeFocus || edit.activeFocus || remove.activeFocus

        anchors.right: parent.right
        anchors.verticalCenter: tick.verticalCenter
        opacity: root.hot ? 1 : 0

        IslandIconButton {
            id: postpone
            visible: !root.done && root.smart
            symbol: "event_upcoming"
            tip: Translation.tr("Put off a day (T)")
            colIcon: root.scheme.subtext
            onClicked: root.postponeRequested()
        }
        IslandIconButton {
            id: edit
            visible: !root.done && root.smart
            symbol: "edit"
            name: Translation.tr("Edit")
            colIcon: root.scheme.subtext
            onClicked: root.editRequested()
        }
        IslandIconButton {
            id: remove
            symbol: "delete"
            name: Translation.tr("Delete")
            colIcon: root.scheme.subtext
            onClicked: root.deleteRequested()
        }
    }
}
