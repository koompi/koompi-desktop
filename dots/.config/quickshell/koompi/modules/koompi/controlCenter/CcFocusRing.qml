import QtQuick

// where the keys are: a ring in the panel's text colour on the focused control, while the panel has the keyboard
Rectangle {
    id: ring

    property Item target: ring.parent
    required property var scheme

    anchors.fill: ring.target
    visible: ring.target.activeFocus && ring.target.Window.active
    color: "transparent"
    border.width: 2
    border.color: ring.scheme.fg
}
