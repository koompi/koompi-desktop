import QtQuick
import Quickshell.Services.Mpris
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// on, the icon is filled on a tinted disc; off, an outline on nothing: the state is not told by colour alone
RippleButton {
    id: root

    required property MprisPlayer player
    readonly property bool on: !Lyrics.hidden

    objectName: "lyrics-toggle"
    visible: Lyrics.shown(root.player) !== ""
    toggled: root.on
    focusPolicy: Qt.TabFocus
    implicitWidth: implicitHeight
    implicitHeight: Appearance.font.pixelSize.larger + 2 * Appearance.spacing.small
    buttonRadius: Appearance.rounding.full
    colBackgroundHover: Appearance.colors.colBarElementBackground
    colBackgroundToggled: Appearance.colors.colBarElementBackgroundActive
    colBackgroundToggledHover: Appearance.colors.colBarElementBackgroundActive
    colRipple: Appearance.colors.colBarElementBackgroundActive
    colRippleToggled: Appearance.colors.colBarElementBackground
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
        color: Appearance.colors.colOnLayer0
        text: "lyrics"
    }

    StyledToolTip {
        text: root.on ? Translation.tr("Hide lyrics") : Translation.tr("Show lyrics")
    }
}
