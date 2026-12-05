import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

// A bar button that opens one panel: its own hit area, drawn toggled while the panel is open.
RippleButton {
    id: root
    // the colours of the surface it is drawn on: the bar's glass may be the other tone (BarScheme)
    readonly property BarScheme barScheme: root.QsWindow.window?.barScheme ?? ownBarScheme
    BarScheme {
        id: ownBarScheme
    }

    property string tooltip: ""
    property bool vertical: false
    // open is the plate, not another colour: the text keeps the bar's in both states
    property color colText: root.barScheme.fg

    Layout.alignment: root.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
    implicitWidth: root.vertical ? Appearance.sizes.baseVerticalBarWidth - Appearance.spacing.small * 2 : contentItem.implicitWidth + Appearance.spacing.small * 2
    implicitHeight: root.vertical ? contentItem.implicitHeight + Appearance.spacing.small * 2 : Appearance.sizes.baseBarHeight - Appearance.spacing.small * 2
    padding: 0
    buttonRadius: Appearance.rounding.full
    // RippleButton eases its background itself: it takes where the scheme goes, not its fade;
    // opening fades the plate in from a clear one of its own ink, not from clear black
    colBackground: ColorUtils.transparentize(root.barScheme.target.elementActive, 1)
    colBackgroundHover: root.barScheme.target.hover
    colRipple: root.barScheme.pressed
    colBackgroundToggled: root.barScheme.target.elementActive
    colBackgroundToggledHover: root.barScheme.target.pressed
    colRippleToggled: root.barScheme.pressed

    // the bar's keys on it (BarKeys)
    BarKeyRing {
        z: 1
    }

    PopupToolTip {
        extraVisibleCondition: root.tooltip !== "" && root.hovered
        anchorEdges: (!Config.options.bar.bottom && !Config.options.bar.vertical) ? Edges.Bottom : Edges.Top
        text: root.tooltip
    }
}
