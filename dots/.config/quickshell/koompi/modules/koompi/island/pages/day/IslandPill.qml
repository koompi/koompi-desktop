import QtQuick
import qs.modules.common
import qs.modules.common.widgets

// kept with the day parts; the timer page imports it too
RippleButton {
    id: root

    property string label
    property bool primary: false

    implicitHeight: verb.implicitHeight + 2 * Appearance.spacing.small
    implicitWidth: verb.implicitWidth + 2 * Appearance.spacing.normal
    buttonRadius: Appearance.rounding.full
    colBackground: root.primary ? Appearance.colors.colPrimary : Appearance.colors.colBarElementBackground
    colBackgroundHover: root.primary ? Appearance.colors.colPrimaryHover : Appearance.colors.colBarElementBackgroundActive
    colRipple: root.primary ? Appearance.colors.colPrimaryActive : Appearance.colors.colBarElementBackgroundActive
    Accessible.name: root.label

    contentItem: StyledText {
        id: verb
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: Appearance.font.pixelSize.smaller
        color: root.primary ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer0
        text: root.label
    }
}
