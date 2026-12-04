import qs.modules.common
import qs.modules.common.functions
import qs.services
import QtQuick
import Quickshell
import Quickshell.Wayland

// a card cut from the bar; the scheme sits on the loader so a control that eases its colour opens in the bar's
LazyLoader {
    id: root

    property Item hoverTarget
    default property Item contentItem

    // Hover (default): popup follows the cursor over the bar item.
    // Click: clicking the bar item pins the popup open; clicking the item
    // again or anywhere outside closes it.
    property bool clickToShow: Config.options.bar.tooltips.clickToShow
    property bool pinned: false

    // Keyboard: `qs ipc call bar popup N` (Bar.qml) sets keyboardPopup on the
    // bar window of the focused monitor; the popup whose keyIndex matches opens.
    // A widget that is not on the bar right now has no place to hang from.
    property int keyIndex: 0
    readonly property var barWindow: root.QsWindow?.window ?? null
    readonly property bool keyboardOpen: root.keyIndex > 0 && (root.barWindow?.keyboardPopup ?? 0) === root.keyIndex
        && (root.hoverTarget?.visible ?? false)

    // the bar's on this screen, or the theme's under the same names where the screen has none (a vertical bar)
    readonly property BarScheme scheme: BarSurface.bars[root.barWindow?.screen?.name ?? ""]?.barScheme ?? ownScheme
    property BarScheme _ownScheme: BarScheme {
        id: ownScheme
    }
    // a card's action is an elementActive plate; under the pointer one step denser, as elementActive is past element
    readonly property color actionHover: ColorUtils.transparentize(root.scheme.target.fg, 0.76)

    active: keyboardOpen || (clickToShow ? pinned : (hoverTarget && hoverTarget.containsMouse))

    function toggle() { root.pinned = !root.pinned; }
    function close() {
        root.pinned = false;
        if (root.keyboardOpen) root.barWindow.keyboardPopup = 0;
    }

    // Named property so it isn't captured by the `contentItem` default property.
    property Connections clickWatcher: Connections {
        target: root.hoverTarget
        enabled: root.clickToShow && root.hoverTarget !== null
        function onClicked(mouse) { root.toggle(); }
    }

    component: PanelWindow {
        id: popupWindow
        color: "transparent"
        screen: root.barWindow?.screen ?? null
        // the name the bar window gives it, so a row in the card reads QsWindow.window.barScheme as on the bar
        readonly property BarScheme barScheme: root.scheme

        anchors.left: !Config.options.bar.vertical || (Config.options.bar.vertical && !Config.options.bar.bottom)
        anchors.right: Config.options.bar.vertical && Config.options.bar.bottom
        anchors.top: Config.options.bar.vertical || (!Config.options.bar.vertical && !Config.options.bar.bottom)
        anchors.bottom: !Config.options.bar.vertical && Config.options.bar.bottom

        implicitWidth: popupBackground.implicitWidth + Appearance.sizes.elevationMargin * 2
        implicitHeight: popupBackground.implicitHeight + Appearance.sizes.elevationMargin * 2

        mask: Region {
            item: popupBackground
        }

        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0

        /// A popup should clear the bar by exactly as much as a tiled window
        /// does, so the two read as one system: Hyprland's gaps_out plus its
        /// 1px border. The elevation margin is held inside this window, so the
        /// card keeps that much clear of the screen's edges; it comes out of the
        /// offset instead of adding to it.
        readonly property real barEdgeGap: Appearance.sizes.hyprlandGapsOut + 1
        function barEdgeOffset(barExtent) {
            return barExtent - Appearance.sizes.elevationMargin + barEdgeGap;
        }
        // the whole window, its margin included, stays on the bar's screen
        function clampToScreen(wanted, extent, screenExtent) {
            if (wanted === undefined || !(screenExtent > 0)) return wanted;
            return Math.max(0, Math.min(wanted, screenExtent - extent));
        }
        margins {
            left: {
                if (!Config.options.bar.vertical) return popupWindow.clampToScreen(
                    root.QsWindow?.mapFromItem(
                        root.hoverTarget,
                        root.hoverTarget.width / 2 - Appearance.sizes.elevationMargin - popupBackground.implicitWidth / 2, 0
                    ).x,
                    popupWindow.implicitWidth, root.barWindow?.screen?.width);
                return popupWindow.barEdgeOffset(Appearance.sizes.verticalBarWidth);
            }
            top: {
                if (!Config.options.bar.vertical) return popupWindow.barEdgeOffset(Appearance.sizes.barHeight);
                return popupWindow.clampToScreen(
                    root.QsWindow?.mapFromItem(
                        root.hoverTarget,
                        0, root.hoverTarget.height / 2 - Appearance.sizes.elevationMargin - popupBackground.implicitHeight / 2
                    ).y,
                    popupWindow.implicitHeight, root.barWindow?.screen?.height);
            }
            right: popupWindow.barEdgeOffset(Appearance.sizes.verticalBarWidth)
            bottom: popupWindow.barEdgeOffset(Appearance.sizes.barHeight)
        }
        // the bar's menus' layer: blurred from the wallpaper from 0.2 alpha, as the bar is, and no layer animation
        WlrLayershell.namespace: "quickshell:barMenu"
        WlrLayershell.layer: WlrLayer.Overlay
        // Only a keyboard-opened popup takes the keyboard, and only OnDemand:
        // Exclusive breaks click-outside-to-close (docs/navigation.md).
        WlrLayershell.keyboardFocus: root.keyboardOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        // Click and keyboard modes: register with the shared focus grab so a
        // click anywhere outside the popup dismisses it. A hover popup that is
        // then keyboard-opened joins the grab late, through the Connections.
        readonly property bool dismissable: root.clickToShow || root.keyboardOpen
        Component.onCompleted: {
            if (popupWindow.dismissable) GlobalFocusGrab.addDismissable(popupWindow);
        }
        Component.onDestruction: {
            GlobalFocusGrab.removeDismissable(popupWindow);
        }
        onDismissableChanged: {
            if (popupWindow.dismissable) GlobalFocusGrab.addDismissable(popupWindow);
            else GlobalFocusGrab.removeDismissable(popupWindow);
        }
        Connections {
            target: GlobalFocusGrab
            enabled: popupWindow.dismissable
            function onDismissed() { root.close(); }
        }

        // the card's band on the screen, px from its top, for the tint the wallpaper under it needs
        readonly property real cardTop: Config.options.bar.vertical ? popupWindow.margins.top + Appearance.sizes.elevationMargin
            : Config.options.bar.bottom ? (popupWindow.screen?.height ?? 0) - Appearance.sizes.barHeight - popupWindow.barEdgeGap - popupBackground.implicitHeight
            : Appearance.sizes.barHeight + popupWindow.barEdgeGap
        BarCutFill {
            id: cut
            screen: popupWindow.screen
            top: popupWindow.cardTop
            bottom: popupWindow.cardTop + popupBackground.implicitHeight
        }

        // as the tray list comes in: the glass at once (hyprland blurs nothing under 0.2 alpha), only the rows fade
        property real shown: 0
        NumberAnimation on shown {
            from: 0
            to: 1
            duration: Appearance.animation.elementMoveFast.duration
            easing.type: Appearance.animation.elementMoveFast.type
            easing.bezierCurve: Appearance.animation.elementMoveFast.bezierCurve
        }

        Rectangle {
            id: popupBackground
            readonly property real padding: Appearance.spacing.normal
            anchors {
                fill: parent
                margins: Appearance.sizes.elevationMargin
            }
            implicitWidth: root.contentItem.implicitWidth + padding * 2
            implicitHeight: root.contentItem.implicitHeight + padding * 2
            color: cut.color
            radius: Appearance.rounding.small
            border.width: 1
            border.color: root.scheme.separator
            scale: Appearance.reduceMotion ? 1 : 0.975 + 0.025 * popupWindow.shown
            transformOrigin: Config.options.bar.vertical ? (Config.options.bar.bottom ? Item.Right : Item.Left)
                : (Config.options.bar.bottom ? Item.Bottom : Item.Top)

            focus: root.keyboardOpen
            Keys.onEscapePressed: root.close()

            Item {
                id: rows
                objectName: "popupRows"
                anchors.fill: parent
                opacity: popupWindow.shown
                children: [root.contentItem]
            }
        }
    }
}
