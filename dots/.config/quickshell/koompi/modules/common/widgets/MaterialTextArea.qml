import qs.modules.common
import QtQuick
import QtQuick.Controls.Material
import QtQuick.Controls

/**
 * Material 3 styled TextArea (filled style)
 * https://m3.material.io/components/text-fields/overview
 * Note: We don't use NativeRendering because it makes the small placeholder text look weird
 */
TextArea {
    id: root
    Material.theme: Material.System
    // focus wears no accent: the caret is in the text colour, and the keys' mark is the shared ring alone
    Material.accent: Appearance.m3colors.m3onSurface
    Material.primary: Appearance.m3colors.m3primary
    Material.background: Appearance.m3colors.m3surface
    Material.foreground: Appearance.m3colors.m3onSurface
    Material.containerStyle: Material.Filled
    renderType: Text.QtRendering

    selectedTextColor: Appearance.m3colors.m3onSecondaryContainer
    selectionColor: Appearance.colors.colSecondaryContainer
    placeholderTextColor: Appearance.m3colors.m3outline

    background: Rectangle {
        implicitHeight: 56
        color: Appearance.m3colors.m3surface
        topLeftRadius: 4
        topRightRadius: 4
        Rectangle {
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            height: 1
            // a field focused by the pointer shows its caret, not a coloured line; the keys' ring covers this one
            color: root.hovered ? Appearance.m3colors.m3outline : Appearance.m3colors.m3outlineVariant

            Behavior on color {
                animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
            }
        }

        FocusRing {
            control: root
            topLeftRadius: 4
            topRightRadius: 4
        }
    }

    // A value is one line unless it says otherwise (the system prompt): Enter commits it, as in a text field, and
    // types no newline into the config.
    property bool multiline: false

    // No value here is meant to hold a tab, the system prompt included: Tab and Shift+Tab leave the field, as they do
    // a text field, instead of typing a tab into the config and keeping the focus.
    Keys.onPressed: event => {
        if (!root.multiline && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
            root.editingFinished();
            event.accepted = true;
            return;
        }
        if ((event.key !== Qt.Key_Tab && event.key !== Qt.Key_Backtab) || (event.modifiers & ~Qt.ShiftModifier) !== Qt.NoModifier)
            return;
        const back = event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier) !== 0;
        root.nextItemInFocusChain(!back)?.forceActiveFocus(back ? Qt.BacktabFocusReason : Qt.TabFocusReason);
        event.accepted = true;
    }

    font {
        family: Appearance.font.family.main
        pixelSize: Appearance?.font.pixelSize.small ?? 15
        hintingPreference: Font.PreferFullHinting
        variableAxes: Appearance.font.variableAxes.main
    }
    wrapMode: TextEdit.Wrap
}
