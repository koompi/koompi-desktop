import QtQuick
import Quickshell.Services.Mpris
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import qs.modules.koompi.island

// on, the icon is filled on a tinted disc; off, an outline on nothing: the state is not told by colour alone
RippleButton {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    required property MprisPlayer player
    readonly property bool on: !Lyrics.hidden

    objectName: "lyrics-toggle"
    visible: Lyrics.shown(root.player) !== ""
    toggled: root.on
    focusPolicy: Qt.TabFocus
    // its tip and plate follow the pointer whatever the platform theme says about hover
    hoverEnabled: true
    implicitWidth: implicitHeight
    implicitHeight: Appearance.font.pixelSize.larger + 2 * Appearance.spacing.small
    buttonRadius: Appearance.rounding.full
    colBackgroundHover: root.scheme.target.element
    colBackgroundToggled: root.scheme.target.elementActive
    colBackgroundToggledHover: root.scheme.target.elementActive
    colRipple: root.scheme.target.elementActive
    colRippleToggled: root.scheme.target.element
    Accessible.role: Accessible.Button
    Accessible.checkable: true
    Accessible.checked: root.on
    Accessible.name: Translation.tr("Lyrics")
    onClicked: Lyrics.hidden = !Lyrics.hidden

    contentItem: MaterialSymbol {
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        fill: root.on ? 1 : 0
        iconSize: Appearance.font.pixelSize.larger
        color: root.scheme.fg
        text: "lyrics"
    }

    IslandTip {
        text: root.on ? Translation.tr("Hide lyrics") : Translation.tr("Show lyrics")
    }
}
