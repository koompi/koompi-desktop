pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// About <App> (AppWindowMenus): the app's icon, name, version and line of description, hung flush under its name in
// the bar's own glass, as the App menu it came from. A click away or Escape closes it.
PanelWindow {
    id: card

    required property Item anchorItem
    required property var info // {name, icon, comment, version}
    signal dismissed(bool byKey)

    readonly property var bar: card.anchorItem.QsWindow.window
    readonly property bool growsUp: Config.options.bar.bottom
    readonly property int placedX: {
        const at = card.anchorItem.mapToItem(null, 0, 0);
        return Math.round(Math.max(0, Math.min(at.x - 4, (card.bar?.width ?? 0) - card.implicitWidth)));
    }
    readonly property int placedY: {
        const at = card.anchorItem.mapToItem(null, 0, 0);
        const top = card.growsUp ? (card.screen?.height ?? 0) - (card.bar?.height ?? 0) : 0;
        return Math.round(card.growsUp ? top + at.y - card.implicitHeight : top + at.y + card.anchorItem.height);
    }

    BarCutFill {
        id: cut
        screen: card.screen
        flush: true
        top: card.placedY
        bottom: card.placedY + card.implicitHeight
    }

    screen: card.bar?.screen ?? null
    anchors {
        left: true
        top: true
    }
    margins {
        left: card.placedX
        top: card.placedY
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:barMenu"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: card.info ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "transparent"
    implicitWidth: 280
    implicitHeight: body.implicitHeight - 1

    HyprlandFocusGrab {
        active: true
        windows: [card, card.bar]
        onCleared: card.dismissed(false)
    }

    Rectangle {
        id: body
        y: card.growsUp ? 0 : -1
        width: card.implicitWidth
        implicitHeight: Math.ceil(content.implicitHeight + 40)
        color: "transparent"

        BarGlassCard {
            anchors.fill: parent
            readonly property real r: Appearance.rounding.small
            topLeftRadius: card.growsUp ? r : 0
            topRightRadius: card.growsUp ? r : 0
            bottomLeftRadius: card.growsUp ? 0 : r
            bottomRightRadius: card.growsUp ? 0 : r
            color: cut.color
            border.color: cut.scheme.lightText ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.16)
            at: Qt.point(card.placedX, card.placedY + body.y)
        }

        Item {
            id: keys
            anchors.fill: parent
            focus: true
            Component.onCompleted: keys.forceActiveFocus()
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape || event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                    card.dismissed(true);
                    event.accepted = true;
                }
            }
        }

        ColumnLayout {
            id: content
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: 20
            }
            spacing: 4

            AppIconPlate {
                Layout.alignment: Qt.AlignHCenter
                Layout.bottomMargin: 8
                size: 64
                iconName: card.info?.icon ?? ""
                label: card.info?.name ?? ""
            }
            StyledText {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                font.pixelSize: Appearance.font.pixelSize.normal
                font.weight: Font.Bold
                color: cut.scheme.fg
                text: card.info?.name ?? ""
            }
            StyledText {
                Layout.fillWidth: true
                visible: text.length > 0
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: cut.scheme.subtext
                text: (card.info?.version ?? "") ? Translation.tr("Version %1").arg(card.info.version) : ""
            }
            StyledText {
                Layout.fillWidth: true
                Layout.topMargin: 6
                visible: text.length > 0
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: cut.scheme.subtext
                text: card.info?.comment ?? ""
            }
        }
    }
}
