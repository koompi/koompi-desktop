import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import Quickshell

RippleButton {
    id: root

    property string glyph
    property string label
    readonly property var scheme: root.QsWindow.window?.scheme ?? CcMetrics.theme

    implicitWidth: 34
    implicitHeight: 34
    buttonRadius: width / 2
    Accessible.name: root.label
    colBackgroundHover: root.scheme.target.element
    colRipple: root.scheme.target.elementActive

    CcFocusRing {
        scheme: root.scheme
        radius: root.buttonRadius
    }

    contentItem: MaterialSymbol {
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        iconSize: 22
        color: root.scheme.fg
        text: root.glyph
    }
}
