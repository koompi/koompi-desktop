import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

// its own item beside the status cluster: a click meant for a panel glyph must not reach updates
Revealer {
    id: root
    // the colours of the surface it is drawn on: the bar's glass may be the other tone (BarScheme)
    readonly property BarScheme barScheme: root.QsWindow.window?.barScheme ?? ownBarScheme
    BarScheme {
        id: ownBarScheme
    }

    readonly property var tooltipEdges: (!Config.options.bar.bottom && !Config.options.bar.vertical) ? Edges.Bottom : Edges.Top

    reveal: Updates.available && Updates.count > 0
    Layout.alignment: Qt.AlignVCenter

    onRevealChanged: {
        if (!reveal) popup.close();
    }

    // the bar's keys (BarKeys): the stop is the button; Enter opens the card with the keys in it, its first button chosen
    readonly property Item keyButton: button
    function toggle(): void {
        if (popup.pinned)
            popup.close();
        else
            popup.openByKey();
    }

    RippleButton {
        id: button
        objectName: "updateBadge"

        implicitWidth: Appearance.font.pixelSize.larger + Appearance.spacing.small * 2
        implicitHeight: implicitWidth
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
        toggled: popup.active
        middleClickAction: () => Updates.refresh()

        contentItem: MaterialSymbol {
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: "system_update"
            iconSize: Appearance.font.pixelSize.larger
            color: root.barScheme.fg
        }

        BarKeyRing {
            z: 1
        }

        PopupToolTip {
            extraVisibleCondition: !popup.active
            anchorEdges: root.tooltipEdges
            text: Translation.tr("Updates available")
        }
    }

    UpdatesPopup {
        id: popup
        objectName: "updatesPopup"
        hoverTarget: button
    }
}
