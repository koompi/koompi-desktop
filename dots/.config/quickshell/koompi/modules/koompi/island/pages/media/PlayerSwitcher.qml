import QtQuick
import Quickshell.Services.Mpris
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import qs.modules.koompi.island

// NowPlaying.players has the duplicates out, so an app that shows up twice on the bus is one tab
Flow {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    spacing: Appearance.spacing.hairline

    Repeater {
        model: NowPlaying.players

        delegate: RippleButton {
            id: tab
            required property MprisPlayer modelData
            readonly property bool current: tab.modelData === NowPlaying.player

            objectName: "media-switch"
            implicitHeight: name.implicitHeight + 2 * Appearance.spacing.small
            implicitWidth: Math.min(name.implicitWidth, root.width / 2) + 2 * Appearance.spacing.normal
            buttonRadius: Appearance.rounding.full
            focusPolicy: Qt.TabFocus
            colBackground: tab.current ? root.scheme.target.elementActive : "transparent"
            colBackgroundHover: tab.current ? root.scheme.target.elementActive : root.scheme.target.element
            colRipple: root.scheme.target.elementActive
            Accessible.role: Accessible.PageTab
            Accessible.name: tab.modelData.identity
            onClicked: NowPlaying.select(tab.modelData)

            contentItem: StyledText {
                id: name
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.pixelSize.smaller
                font.weight: tab.current ? Font.DemiBold : Font.Normal
                color: tab.current ? root.scheme.fg : root.scheme.subtext
                text: tab.modelData.identity
            }
        }
    }
}
