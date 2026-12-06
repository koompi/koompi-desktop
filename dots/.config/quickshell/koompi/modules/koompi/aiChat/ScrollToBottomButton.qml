import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick

// Back to the newest message: a small round arrow, there only while the reader is scrolled up.
RippleButton {
    id: root
    required property ListView target
    readonly property bool wanted: !root.target.atYEnd && root.target.count > 0

    // one progress: the fade and the grow land together
    property real shown: root.wanted ? 1 : 0
    Behavior on shown {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }
    opacity: root.shown
    scale: Appearance.reduceMotion ? 1 : 0.7 + 0.3 * root.shown
    visible: root.shown > 0

    implicitWidth: 32
    implicitHeight: 32
    buttonRadius: Appearance.rounding.full
    colBackground: Appearance.colors.colLayer2
    colBackgroundHover: Appearance.colors.colLayer2Hover
    colRipple: Appearance.colors.colLayer2Active
    Accessible.name: Translation.tr("Scroll to Bottom")

    // on the click, not the press: Enter and Space press it too. Pressed by key, the keys go to the newest message,
    // since the button goes away under them.
    onClicked: {
        if (root.activeFocus && root.target.takeMessageFocus)
            root.target.takeMessageFocus(root.target.count - 1);
        root.target.positionViewAtEnd();
    }

    contentItem: MaterialSymbol {
        anchors.centerIn: parent
        horizontalAlignment: Text.AlignHCenter
        text: "arrow_downward"
        iconSize: Appearance.font.pixelSize.larger
        color: Appearance.colors.colOnLayer2
    }
}
