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
    // focus wears no accent: the caret is in the text colour, and the keys' mark is the shared ring alone
    Material.accent: root.scheme ? root.scheme.fg : Appearance.m3colors.m3onSurface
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

    // clicked into, the outline keeps its resting colour (outlineColor cannot be bound to); for the keys it gives way to the ring
    Binding {
        target: root.background
        property: "focusedOutlineColor"
        // a colour, not the name "transparent": Binding writes a string into this property as nothing
        value: ring.visible ? Qt.rgba(0, 0, 0, 0) : (root.enabled && root.hovered) ? root.Material.primaryTextColor : root.Material.hintTextColor
    }

    FocusRing {
        id: ring
        scheme: root.scheme
        // the corner of the Material outline it stands in for
        radius: 4
    }
}
