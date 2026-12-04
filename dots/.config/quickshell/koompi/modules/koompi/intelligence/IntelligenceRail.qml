pragma ComponentBehavior: Bound

import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts

// The panes as icons, their names in a tooltip beside each; Ctrl+B or the top button spells them out.
// The pane you are on has a neutral plate and the accent's one mark at the rail's edge.
Item {
    id: root
    property var panes: []
    property int currentIndex: 0
    property bool expanded: false
    signal picked(int index)
    signal toggleRequested()

    readonly property real buttonSize: 40
    readonly property real collapsedWidth: 56
    readonly property real expandedWidth: 190
    readonly property real inset: (root.collapsedWidth - root.buttonSize) / 2

    implicitWidth: root.expanded ? root.expandedWidth : root.collapsedWidth
    Behavior on implicitWidth {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }

    component RailButton: RippleButton {
        id: railButton
        property string glyph
        property string label
        property string tip: railButton.label
        property bool current: false
        Layout.alignment: Qt.AlignLeft
        Layout.leftMargin: root.inset
        implicitWidth: root.expanded ? root.width - root.inset * 2 : root.buttonSize
        implicitHeight: root.buttonSize
        buttonRadius: Appearance.rounding.small
        colBackground: railButton.current ? Appearance.colors.colLayer2 : "transparent"
        colBackgroundHover: railButton.current ? Appearance.colors.colLayer2Hover : Appearance.colors.colLayer1Hover
        colRipple: Appearance.colors.colLayer2Active
        Accessible.name: railButton.label

        contentItem: Item {
            MaterialSymbol {
                id: symbol
                x: (root.buttonSize - width) / 2
                anchors.verticalCenter: parent.verticalCenter
                iconSize: Appearance.font.pixelSize.huge
                fill: railButton.current ? 1 : 0
                text: railButton.glyph
                color: railButton.current ? Appearance.colors.colOnLayer0 : Appearance.colors.colOnLayer1
            }
            StyledText {
                anchors.left: symbol.right
                anchors.leftMargin: Appearance.spacing.normal
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: root.expanded
                text: railButton.label
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.pixelSize.small
                color: Appearance.colors.colOnLayer0
            }
        }

        StyledToolTip {
            // beside the icon, so it covers neither the icon nor the one above or below
            extraVisibleCondition: !root.expanded
            x: railButton.width + Appearance.spacing.small
            y: (railButton.height - implicitHeight) / 2
            text: railButton.tip
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Appearance.spacing.small

        RailButton {
            objectName: "railToggle"
            Layout.bottomMargin: Appearance.spacing.large
            glyph: root.expanded ? "menu_open" : "menu"
            label: Translation.tr("Toggle the navigation rail")
            tip: Translation.tr("Collapse or expand the rail (Ctrl+B)")
            onClicked: root.toggleRequested()
        }

        Repeater {
            model: root.panes

            RailButton {
                id: paneButton
                required property int index
                required property var modelData
                objectName: "railPane"
                glyph: paneButton.modelData.icon
                label: paneButton.modelData.name
                current: root.currentIndex === paneButton.index
                onClicked: root.picked(paneButton.index)

                Rectangle { // the accent's mark, at the rail's edge
                    visible: paneButton.current
                    x: -root.inset
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: 3
                    implicitHeight: Appearance.font.pixelSize.huge
                    radius: Appearance.rounding.full
                    color: Appearance.colors.colPrimary
                }
            }
        }

        Item {
            Layout.fillHeight: true
        }
    }
}
