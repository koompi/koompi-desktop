import qs.modules.common
import QtQuick
import QtQuick.Controls.Material
import QtQuick.Controls

/**
 * Material 3 styled TextField (filled style)
 * https://m3.material.io/components/text-fields/overview
 * Note: We don't use NativeRendering because it makes the small placeholder text look weird
 */
TextField {
    id: root
    // a BarScheme to paint with (the right panel); null keeps the theme's colours
    property var scheme: null
    Material.theme: Material.System
    Material.accent: root.scheme ? root.scheme.accent : Appearance.m3colors.m3primary
    Material.primary: root.scheme ? root.scheme.accent : Appearance.m3colors.m3primary
    Material.background: Appearance.m3colors.m3surface
    Material.foreground: root.scheme ? root.scheme.fg : Appearance.m3colors.m3onSurface
    Material.containerStyle: Material.Outlined
    renderType: Text.QtRendering

    selectedTextColor: root.scheme ? root.scheme.onAccent : Appearance.m3colors.m3onSecondaryContainer
    selectionColor: root.scheme ? root.scheme.accent : Appearance.colors.colSecondaryContainer
    placeholderTextColor: root.scheme ? root.scheme.subtext : Appearance.m3colors.m3outline
    clip: true

    font {
        family: Appearance.font.family.main
        pixelSize: Appearance?.font.pixelSize.small ?? 15
        hintingPreference: Font.PreferFullHinting
        variableAxes: Appearance.font.variableAxes.main
    }
    wrapMode: TextEdit.Wrap

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        hoverEnabled: true
        cursorShape: Qt.IBeamCursor
    }
}
