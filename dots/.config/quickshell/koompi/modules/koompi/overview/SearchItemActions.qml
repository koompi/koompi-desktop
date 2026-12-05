import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

// A result's other actions, each by name (SearchItem): shown on the current row and on the row under the pointer.
// By key: Right from the row reaches the first; Right and Tab go on, Left and Shift+Tab go back, Left from the first
// comes back to the row; Up, Down and Escape come back to the row, Up and Down moving it as they would there. Enter
// or Space presses the focused one, which wears the shared ring in the row's text colour.
FocusScope {
    id: actions

    // the actions' names: the buttons are rebuilt only when these change, not each time the results arrive again with
    // the same row, so the keys stay on the action they are on
    property var model: []
    property int textSize: 12
    readonly property int count: repeater.count

    // the action at this place was pressed (SearchItem runs it)
    signal triggered(int index)
    signal backToRow
    // Up or Down from an action: the row the keys go back to moves by one
    signal stepRow(int by)

    implicitWidth: actionRow.implicitWidth
    implicitHeight: actionRow.implicitHeight

    function enter(): bool {
        const first = repeater.itemAt(0);
        if (!first)
            return false;
        first.forceActiveFocus(Qt.TabFocusReason);
        return true;
    }

    function focusedAt(): int {
        for (let i = 0; i < repeater.count; i++) {
            if (repeater.itemAt(i)?.activeFocus)
                return i;
        }
        return -1;
    }

    // for the tests (SearchWidget.keyState): the focused action's name and its ring
    function report(): var {
        const button = repeater.itemAt(actions.focusedAt());
        const ring = button ? Array.from(button.children).find(c => c.objectName === "focusRing") : null;
        return button ? { "action": button.modelData, "ring": ring?.visible ?? false, "colour": String(ring?.border.color ?? "") } : null;
    }

    // a key on an action button, before the focus chain or the row can take it
    function handle(event): void {
        const at = actions.focusedAt();
        const back = event.key === Qt.Key_Left || event.key === Qt.Key_Backtab;
        if (back || event.key === Qt.Key_Right || event.key === Qt.Key_Tab) {
            const next = at + (back ? -1 : 1);
            if (next < 0)
                actions.backToRow();
            else if (next < repeater.count)
                repeater.itemAt(next).forceActiveFocus(Qt.TabFocusReason);
        } else if (event.key === Qt.Key_Escape) {
            actions.backToRow();
        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
            actions.backToRow();
            actions.stepRow(event.key === Qt.Key_Up ? -1 : 1);
        } else {
            return;
        }
        event.accepted = true;
    }

    RowLayout {
        id: actionRow
        anchors.fill: parent
        spacing: 4

        Repeater {
            id: repeater
            model: actions.model
            delegate: RippleButton {
                id: actionButton
                required property var modelData
                required property int index
                implicitHeight: 30
                implicitWidth: actionLabel.implicitWidth + 20
                buttonRadius: Appearance.rounding.full
                colBackground: Appearance.colors.colSecondaryContainer
                colBackgroundHover: Appearance.colors.colSecondaryContainerHover
                colRipple: Appearance.colors.colSecondaryContainerActive
                // the ring in the row's text colour, on the plate it sits on
                focusScheme: ({ "fg": Appearance.colors.colOnPrimaryContainer })
                Keys.onPressed: event => actions.handle(event)

                contentItem: StyledText {
                    id: actionLabel
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    font.pixelSize: actions.textSize
                    color: Appearance.colors.colOnSecondaryContainer
                    text: actionButton.modelData
                }

                onClicked: actions.triggered(actionButton.index)
            }
        }
    }
}
