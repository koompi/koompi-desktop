import qs.modules.common
import qs.modules.common.widgets
import QtQuick

// A row's other actions, each by name (LaunchpadRow): shown on the current row and on the row under the pointer.
// By key: Right or Tab from the field reaches the first; Right and Tab go on, Left and Shift+Tab go back, Left from the
// first comes back to the field; Up, Down and Escape come back too, Up and Down moving the current row as they would
// there; a letter goes back to the field and is typed. Enter or Space presses the focused one, which wears the shared
// ring in the column's text colour.
FocusScope {
    id: actions

    required property var scheme
    // the actions' names: the buttons are rebuilt only when these change, not each time the results arrive again with
    // the same row, so the keys stay on the action they are on
    property var model: []
    property int textSize: 12
    readonly property int count: repeater.count

    // the action at this place was pressed (the row runs it)
    signal triggered(int index)
    // back to the field, with what was typed on an action if anything
    signal backToField(string typed)
    // Up or Down from an action: the current row moves by one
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

    // for the tests (LaunchpadResults.keyState): the focused action's name and its ring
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
                actions.backToField("");
            else if (next < repeater.count)
                repeater.itemAt(next).forceActiveFocus(Qt.TabFocusReason);
        } else if (event.key === Qt.Key_Escape) {
            actions.backToField("");
        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
            actions.backToField("");
            actions.stepRow(event.key === Qt.Key_Up ? -1 : 1);
        } else if (event.text.length === 1 && event.text.charCodeAt(0) > 0x20 && !(event.modifiers & Qt.ControlModifier)) {
            actions.backToField(event.text);
        } else {
            return;
        }
        event.accepted = true;
    }

    Row {
        id: actionRow
        spacing: Appearance.spacing.small

        Repeater {
            id: repeater
            model: actions.model
            delegate: RippleButton {
                id: actionButton
                required property var modelData
                required property int index
                implicitHeight: actionLabel.implicitHeight + 2 * Appearance.spacing.hairline
                implicitWidth: Math.min(actionLabel.implicitWidth + 2 * Appearance.spacing.normal, actions.width / Math.max(1, repeater.count) - actionRow.spacing)
                buttonRadius: Appearance.rounding.full
                colBackground: actions.scheme.element
                colBackgroundHover: actions.scheme.hover
                colRipple: actions.scheme.pressed
                focusScheme: actions.scheme
                Keys.onPressed: event => actions.handle(event)

                contentItem: StyledText {
                    id: actionLabel
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    font.pixelSize: actions.textSize
                    color: actions.scheme.fg
                    text: actionButton.modelData
                }

                onClicked: actions.triggered(actionButton.index)
            }
        }
    }
}
