import qs.services
import qs.modules.common
import qs.modules.common.functions
import QtQuick
import QtQuick.Layouts

RippleButton { // Expand button
    id: root
    required property int count
    required property bool expanded
    property real fontSize: Appearance?.font.pixelSize.small ?? 12
    property real iconSize: Appearance?.font.pixelSize.normal ?? 16
    // a BarScheme to paint with; null keeps the theme's colours
    property var scheme: null
    implicitHeight: fontSize + 4 * 2
    implicitWidth: Math.max(contentItem.implicitWidth + 5 * 2, 30)
    Layout.alignment: Qt.AlignVCenter
    Layout.fillHeight: false

    buttonRadius: Appearance.rounding.full
    colBackground: root.scheme ? root.scheme.target.element : ColorUtils.mix(Appearance?.colors.colLayer2, Appearance?.colors.colLayer2Hover, 0.5)
    colBackgroundHover: root.scheme ? root.scheme.target.elementActive : Appearance?.colors.colLayer2Hover ?? "#E5DFED"
    colRipple: root.scheme ? root.scheme.target.elementActive : Appearance?.colors.colLayer2Active ?? "#D6CEE2"

    Rectangle {
        anchors.fill: parent
        visible: !!root.scheme && root.activeFocus && root.Window.active
        radius: height / 2
        color: "transparent"
        border.width: 2
        border.color: root.scheme?.fg ?? "transparent"
    }

    contentItem: Item {
        anchors.centerIn: parent
        implicitWidth: contentRow.implicitWidth
        RowLayout {
            id: contentRow
            anchors.centerIn: parent
            spacing: 3
            StyledText {
                Layout.leftMargin: 4
                visible: root.count > 1
                text: root.count
                font.pixelSize: root.fontSize
                color: root.scheme ? root.scheme.fg : Appearance.m3colors.m3onBackground
            }
            MaterialSymbol {
                text: "keyboard_arrow_down"
                iconSize: root.iconSize
                color: root.scheme ? root.scheme.fg : Appearance.colors.colOnLayer2
                rotation: expanded ? 180 : 0
                Behavior on rotation {
                    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                }
            }
        }
    }
}
