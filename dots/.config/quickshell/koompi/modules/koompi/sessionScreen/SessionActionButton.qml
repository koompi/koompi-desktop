import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

RippleButton {
    id: button

    property string buttonIcon
    property string buttonText
    property bool keyboardDown: false
    property bool compact: false
    property real size: 120
    readonly property bool labelVisible: label.visible && label.text.length > 0 && label.width > 0

    buttonRadius: (button.focus || button.down) ? size / 2 : Appearance.rounding.verylarge
    // the focused action is raised one step, its icon green and its shape round; never a green plate
    readonly property bool picked: button.down || button.keyboardDown || button.focus || button.hovered
    colBackground: button.keyboardDown ? Appearance.colors.colSelectedActive : 
        button.focus ? Appearance.colors.colSelected : 
        Appearance.colors.colLayer2
    colBackgroundHover: Appearance.colors.colSelectedHover
    colRipple: Appearance.colors.colSelectedActive
    property color colText: button.picked ? Appearance.colors.colOnSelected : Appearance.colors.colOnLayer0
    // raised and round is this menu's focus mark; the shared ring would be a second one
    focusRing: false

    Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
    background.implicitHeight: compact ? 56 : size
    background.implicitWidth: compact ? Math.max(size, contentRow.implicitWidth + 40) : size

    Behavior on buttonRadius {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }

    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            keyboardDown = true
            button.clicked()
            event.accepted = true;
        }
    }
    Keys.onReleased: (event) => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            keyboardDown = false
            event.accepted = true;
        }
    }

    contentItem: Item {
        GridLayout {
            id: contentRow
            anchors.centerIn: parent
            columns: button.compact ? 2 : 1
            columnSpacing: 10
            rowSpacing: 6

            MaterialSymbol {
                Layout.alignment: Qt.AlignHCenter
                color: button.picked ? Appearance.colors.colSelectedAccent : button.colText
                iconSize: button.compact ? 26 : 40
                text: button.buttonIcon
            }
            StyledText {
                id: label
                Layout.alignment: Qt.AlignHCenter
                Layout.maximumWidth: button.compact ? implicitWidth : button.size - 12
                color: button.colText
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.pixelSize.normal
                horizontalAlignment: Text.AlignHCenter
                text: button.buttonText
            }
        }
    }
}
