import QtQuick
import Quickshell
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

// One title of the global menu (GlobalMenu): full bar height, its label on the app name's row.
Item {
    id: button
    // the colours of the surface it is drawn on: the bar's glass may be the other tone (BarScheme)
    readonly property BarScheme barScheme: button.QsWindow.window?.barScheme ?? ownScheme
    BarScheme {
        id: ownScheme
    }
    property string label: ""
    property bool opened: false
    // the focused app's title on another output's bar
    property bool dimmed: false
    // where the label sits from the centre of the bar-height target, and that target's height (GlobalMenu)
    property real labelYOffset: 0
    property real rowHeight: 0

    signal toggle
    signal hoverSwitch

    // Sized off the bold open state at all times: measuring the live label widens the
    // title the moment its menu opens and shoves the rest sideways under the pointer.
    implicitWidth: Math.max(Appearance.sizes.baseBarHeight, boldLabel.implicitWidth + 20)
    implicitHeight: Math.max(Appearance.sizes.baseBarHeight, button.rowHeight)

    StyledText {
        id: boldLabel
        visible: false
        text: button.label
        font.pixelSize: Appearance.font.pixelSize.smaller
        font.weight: Font.Bold
    }

    Rectangle {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: button.labelYOffset
        width: parent.width
        height: Math.min(parent.height, 26)
        radius: Appearance.rounding.small
        // open is a denser veil than hover: 0 none, 1 hover, 2 open, eased as one number
        property real veil: button.opened ? 2 : hoverHandler.hovered ? 1 : 0
        color: ColorUtils.mix(button.barScheme.elementActive, button.barScheme.element, Math.max(0, veil - 1))
        opacity: Math.min(1, veil)

        Behavior on veil {
            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
        }
    }

    // the bar's keys on this title (BarKeys): the ring on the plate the veil fills
    BarKeyRing {
        anchors.fill: undefined
        anchors.centerIn: parent
        anchors.verticalCenterOffset: button.labelYOffset
        width: parent.width
        height: Math.min(parent.height, 26)
        radius: Appearance.rounding.small
    }

    StyledText {
        id: buttonLabel
        anchors.centerIn: parent
        anchors.verticalCenterOffset: button.labelYOffset
        text: button.label
        font.pixelSize: Appearance.font.pixelSize.smaller
        // Hover and open share a highlight, so weight is what says which
        // title the open menu belongs to.
        font.weight: button.opened ? Font.Bold : Font.Normal
        color: button.dimmed && !button.opened ? button.barScheme.inactive : button.barScheme.fg
    }

    HoverHandler {
        id: hoverHandler
        onHoveredChanged: if (hovered)
            button.hoverSwitch()
    }

    TapHandler {
        onTapped: button.toggle()
    }
}
