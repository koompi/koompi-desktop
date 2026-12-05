import QtQuick

// Enter and keypad Enter press a focused button as Space does, and the key stops at the button, so the surface around
// it (a notification group, the wallpaper grid, the assistant) does not act on it too. It joins the button's Keys once
// everything is built, so it runs after any Keys handler a surface gave the button and leaves a key that one took.
QtObject {
    id: enter

    required property Item button

    function handle(event): void {
        if (event.accepted || (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter)
                || (event.modifiers & ~Qt.KeypadModifier) !== Qt.NoModifier)
            return;
        event.accepted = true;
        if (!event.isAutoRepeat && enter.button.enabled)
            enter.button.click();
    }

    Component.onCompleted: enter.button.Keys.pressed.connect(enter.handle)
}
