import QtQuick
import qs.services
import qs.modules.common
import Quickshell
import qs.modules.koompi.island
import "../../vim-keys.js" as Vim

// Left and Right are taken here, so with the focus they step the track instead of switching pages
Item {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    property real value: 0
    property bool seekable: false
    property real dragged: -1
    readonly property real shown: Math.max(0, Math.min(1, root.dragged >= 0 ? root.dragged : root.value))
    // a thin line, and a handle a pointer can find
    readonly property real line: 4
    readonly property real knob: root.activeFocus || mouse.containsMouse || root.dragged >= 0 ? 14 : 10

    signal seekTo(real fraction)
    signal step(int seconds)

    implicitHeight: Appearance.font.pixelSize.normal
    activeFocusOnTab: root.seekable
    Accessible.role: Accessible.Slider
    Accessible.name: Translation.tr("Seek")

    Keys.onPressed: event => {
        if (!root.seekable || event.modifiers !== Qt.NoModifier)
            return;
        const arrow = Vim.arrow(event);
        if (arrow === Qt.Key_Left)
            root.step(-5);
        else if (arrow === Qt.Key_Right)
            root.step(5);
        else
            return;
        event.accepted = true;
    }

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: root.line
        radius: Appearance.rounding.full
        color: root.scheme.elementActive

        Rectangle {
            width: Math.max(track.height, track.width * root.shown)
            height: track.height
            radius: Appearance.rounding.full
            color: root.scheme.accent
        }
    }

    Rectangle {
        visible: root.seekable
        anchors.verticalCenter: parent.verticalCenter
        x: track.width * root.shown - width / 2
        width: root.knob
        height: root.knob
        radius: Appearance.rounding.full
        color: root.scheme.accent
        border.width: root.activeFocus ? Appearance.spacing.hairline : 0
        border.color: root.scheme.fg
        Behavior on width {
            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
        }
        Behavior on height {
            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: root.seekable
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        function at(x: real): real {
            return Math.max(0, Math.min(1, x / Math.max(1, width)));
        }
        onPressed: event => root.dragged = mouse.at(event.x)
        onPositionChanged: event => {
            if (mouse.pressed)
                root.dragged = mouse.at(event.x);
        }
        onReleased: event => {
            root.seekTo(mouse.at(event.x));
            root.dragged = -1;
        }
        onCanceled: root.dragged = -1
    }
}
