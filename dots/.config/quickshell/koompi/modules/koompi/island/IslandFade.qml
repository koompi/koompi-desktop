import QtQuick
import qs.modules.common

// A label that changes its words in place: `shown` holds the old value while `opacity` falls, takes the new one,
// and rises again, the two halves one elementMoveFast. What the label says is `value`'s; this only times it.
QtObject {
    id: fade

    property var value
    property var shown
    property real opacity: 1
    property bool _ready: false
    // out and in are one switch, so each takes half the role
    readonly property int _half: Appearance.animation.elementMoveFast.duration / 2

    readonly property Animation _swap: SequentialAnimation {
        NumberAnimation {
            target: fade
            property: "opacity"
            to: 0
            duration: fade._half
            easing.type: Appearance.animation.elementMoveFast.type
            easing.bezierCurve: Appearance.animation.elementMoveFast.bezierCurve
        }
        ScriptAction {
            script: fade.shown = fade.value
        }
        NumberAnimation {
            target: fade
            property: "opacity"
            to: 1
            duration: fade._half
            easing.type: Appearance.animation.elementMoveFast.type
            easing.bezierCurve: Appearance.animation.elementMoveFast.bezierCurve
        }
    }

    onValueChanged: {
        if (!fade._ready)
            return;
        if (!fade._swap.running && JSON.stringify(fade.value) === JSON.stringify(fade.shown))
            return;
        fade._swap.restart();
    }
    Component.onCompleted: {
        fade.shown = fade.value;
        fade._ready = true;
    }
}
