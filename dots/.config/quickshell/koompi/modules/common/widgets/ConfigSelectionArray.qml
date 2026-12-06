import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

// a radio group: Tab stops once, on the selected choice; the arrows move along the row (and between its lines) and select
Flow {
    id: root
    Layout.fillWidth: true
    spacing: 2
    property list<var> options: [
        {
            "displayName": "Option 1",
            "icon": "check",
            "value": 1
        },
        {
            "displayName": "Option 2",
            "icon": "close",
            "value": 2
        },
    ]
    property var currentValue: null
    readonly property int tabIndex: Math.max(0, Array.from(root.options).findIndex(option => option.value == root.currentValue))

    signal selected(var newValue)

    function step(event, from: Item): void {
        if ((event.modifiers & ~Qt.KeypadModifier) !== Qt.NoModifier)
            return;
        const back = event.key === Qt.Key_Left || event.key === Qt.Key_Up;
        let to = null;
        if (event.key === Qt.Key_Left || event.key === Qt.Key_Right)
            to = choices.itemAt(from.index + (back ? -1 : 1));
        else if (event.key === Qt.Key_Up || event.key === Qt.Key_Down)
            to = root.nearestOnLine(from, !back);
        if (!to)
            return;
        event.accepted = true;
        to.forceActiveFocus(back ? Qt.BacktabFocusReason : Qt.TabFocusReason);
        to.click();
    }

    // the choice on the next line down (or up) whose middle is nearest the middle of from
    function nearestOnLine(from: Item, down: bool): Item {
        const beyond = [];
        for (let i = 0; i < choices.count; i++) {
            const choice = choices.itemAt(i);
            if (choice && (down ? choice.y > from.y : choice.y < from.y))
                beyond.push(choice);
        }
        if (beyond.length === 0)
            return null;
        const line = down ? Math.min(...beyond.map(c => c.y)) : Math.max(...beyond.map(c => c.y));
        const off = c => Math.abs(c.x + c.width / 2 - from.x - from.width / 2);
        return beyond.filter(c => c.y === line).reduce((best, c) => off(c) < off(best) ? c : best);
    }

    Repeater {
        id: choices
        model: root.options
        delegate: SelectionGroupButton {
            id: paletteButton
            required property var modelData
            required property int index
            onYChanged: {
                if (index === 0) {
                    paletteButton.leftmost = true
                } else {
                    var prev = root.children[index - 1]
                    var thisIsOnNewLine = prev && prev.y !== paletteButton.y
                    paletteButton.leftmost = thisIsOnNewLine
                    prev.rightmost = thisIsOnNewLine
                }
            }
            leftmost: index === 0
            rightmost: index === root.options.length - 1
            buttonIcon: modelData.icon || ""
            buttonText: modelData.displayName
            toggled: root.currentValue == modelData.value
            activeFocusOnTab: paletteButton.index === root.tabIndex
            Keys.onPressed: event => root.step(event, paletteButton)
            onClicked: {
                root.selected(modelData.value);
            }
        }
    }
}
