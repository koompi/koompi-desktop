import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.services
import QtQuick

GroupButton {
    id: button
    property string buttonIcon
    property bool activated: false
    property string accessibleName: ""
    Accessible.role: Accessible.Button
    Accessible.name: accessibleName
    toggled: activated
    // fits the 28 px break between exchanges that an answer's controls sit in
    baseHeight: 24
    baseWidth: height
    colBackgroundHover: Appearance.colors.colLayer2Hover
    colBackgroundActive: Appearance.colors.colLayer2Active
    colBackgroundToggled: Appearance.colors.colLayer2
    colBackgroundToggledHover: Appearance.colors.colLayer2Hover
    colBackgroundToggledActive: Appearance.colors.colLayer2Active

    // Tab reaches it, Space and Return fire it, and the focused one wears the
    // state layer so the keyboard can see where it is.
    focusPolicy: Qt.StrongFocus
    activeFocusOnTab: true
    colBackground: button.activeFocus
        ? Appearance.colors.colLayer2Active
        : ColorUtils.transparentize(Appearance.colors.colLayer2Hover, 1)
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            button.clicked()
            event.accepted = true
        }
    }

    contentItem: MaterialSymbol {
        horizontalAlignment: Text.AlignHCenter
        iconSize: Appearance.font.pixelSize.normal
        text: buttonIcon
        color: button.enabled ? Appearance.colors.colOnLayer1 : Appearance.colors.colOnLayer1Inactive

        Behavior on color {
            animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
        }
    }
}
