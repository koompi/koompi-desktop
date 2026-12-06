import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.modules.koompi.island

Item { // Bar content region
    id: root

    // a menu hanging from the bar is up: the window's, the app's, the tray's list or an app's own
    readonly property bool menuOpen: activeWindow.menuOpen || sysTray.listOpen || sysTray.activeMenu !== null
    // the bar by keyboard (Super+B)
    readonly property alias keys: barKeys
    property var screen: root.QsWindow.window?.screen
    property var brightnessMonitor: Brightness.getMonitorForScreen(screen)
    property real useShortenedForm: (Appearance.sizes.barHellaShortenScreenWidthThreshold >= screen?.width) ? 2 : (Appearance.sizes.barShortenScreenWidthThreshold >= screen?.width) ? 1 : 0
    readonly property int centerSideModuleWidth: (useShortenedForm == 2) ? Appearance.sizes.barCenterSideModuleWidthHellaShortened : (useShortenedForm == 1) ? Appearance.sizes.barCenterSideModuleWidthShortened : Appearance.sizes.barCenterSideModuleWidth

    component VerticalBarSeparator: Rectangle {
        Layout.topMargin: Appearance.sizes.baseBarHeight / 3
        Layout.bottomMargin: Appearance.sizes.baseBarHeight / 3
        Layout.fillHeight: true
        implicitWidth: 1
        // an inline component cannot see root: the window carries the scheme
        color: QsWindow.window?.barScheme?.separator ?? Appearance.colors.colOutlineVariant
    }

    // Glass, after the macOS menu bar. Over the wallpaper the bar is blurred glass with a flat
    // tint (Hyprland blurs the quickshell:bar layer from 0.2 alpha), keeping the hug shape and
    // its corners. The tint is as light as legibility allows: the bar measures the wallpaper
    // under it (BarTone) and takes the least tint that keeps its text at 4.5:1. When glass of
    // the other tone needs clearly less - a bright wallpaper in dark mode - the text turns dark
    // over light glass (BarScheme.flipped). It goes solid when a window is under it, when the
    // wallpaper cannot be read, and with no Hyprland data (a nested test instance, the state
    // test_bar_contrast.sh measures).
    readonly property real glassFloor: 0.3
    // the geometry from the daemon's monitor; the workspace from Quickshell's, which follows a
    // switch at once where the daemon's monitor list can lag one
    readonly property var monitorData: HyprlandData.monitors.find(mon => mon.name === root.screen?.name) ?? null
    readonly property int workspaceId: Hyprland.monitorFor(root.screen)?.activeWorkspace?.id ?? 0
    readonly property string wallpaper: root.monitorData ? Wallpapers.forWorkspace(root.workspaceId) : ""
    onWallpaperChanged: BarTone.measure(root.wallpaper)
    Component.onCompleted: BarTone.measure(root.wallpaper)
    readonly property bool windowUnderBar: {
        const mon = root.monitorData;
        if (!mon)
            return true;
        const shown = [root.workspaceId, mon.specialWorkspace?.id].filter(id => id !== undefined && id !== 0);
        const height = mon.height / (mon.scale || 1);
        const bar = Appearance.sizes.barHeight;
        return HyprlandData.windowList.some(win => {
            if (!shown.includes(win.workspace?.id) || win.hidden || win.mapped === false)
                return false;
            const top = (win.at?.[1] ?? 0) - mon.y;
            const bottom = top + (win.size?.[1] ?? 0);
            return Config.options.bar.bottom ? bottom > height - bar : top < bar;
        });
    }
    BarScheme { id: themeProbe }
    BarScheme { id: flippedProbe; flipped: true }
    readonly property var glassChoice: {
        const columns = BarTone.tones[root.wallpaper];
        if (!columns || root.windowUnderBar || !Config.options.bar.showBackground || !Config.options.bar.smartTransparency)
            return null;
        const own = themeProbe.tintOver(columns, root.glassFloor);
        const other = flippedProbe.tintOver(columns, root.glassFloor);
        const flip = other + 0.2 <= own;
        const tint = flip ? other : own;
        return tint < Appearance.colors.colBarBackground.a ? { "flipped": flip, "tint": tint } : null;
    }
    readonly property bool glass: root.glassChoice !== null
    // the colours and the surface fade as one: the background, the hug corners and every widget
    readonly property BarScheme scheme: BarScheme {
        flipped: root.glassChoice?.flipped ?? false
        animated: true
        surfaceTarget: root.surfaceColor
    }
    // while a surface hangs flush from the bar (BarHang), the glass's tint has a floor at what that surface's text asks
    readonly property BarFloor floor: BarFloor {
        scheme: root.scheme
        wallpaper: root.wallpaper
        screenHeight: root.screen?.height ?? 0
        own: root.glassChoice?.tint ?? 0
    }
    // where the bar's surface is going; scheme.surface is what is drawn
    readonly property color surfaceColor: !Config.options.bar.showBackground ? "transparent"
        : root.glassChoice ? ColorUtils.applyAlpha(root.scheme.glass, root.floor.tint) : Appearance.colors.colBarBackground

    // the items the bar's keys walk, in the order they are drawn (BarKeys)
    function keyStops(): var {
        const stop = (name, item, press, drop) => ({ "name": name, "item": item, "press": press, "drop": drop });
        let out = [stop("logo", launchpadButton, launchpadButton.activate, launchpadButton.activate)];
        out = out.concat(activeWindow.keyStops());
        out.push(stop("media", mediaGroup, mediaWidget.openPage));
        // each drawn desk: Enter goes there, Down opens the overview, as a right click on the strip does
        const desks = workspacesWidget.deskButtons;
        for (let i = 0; i < desks.count; i++) {
            const desk = desks.itemAt(i);
            if (desk?.shown)
                out.push(stop("desk:" + desk.workspaceValue, desk, () => Hyprland.dispatch(`hl.dsp.focus({ workspace = ${desk.workspaceValue}})`),
                    () => GlobalStates.overviewOpen = true));
        }
        if (workspaceHelp.active)
            out.push(stop("help", workspaceHelp.gotIt, workspaceHelp.dismiss));
        out.push(stop("timer", timerGroup, pomodoro.activate));
        out = out.concat(sysTray.keyStops(), modeIndicators.keyStops());
        out.push(stop("updates", updateBadge.keyButton, updateBadge.toggle), stop("layout", layoutIndicator, layoutIndicator.next),
            stop("network", networkIndicator, networkIndicator.open), stop("battery", batteryIndicator, batteryIndicator.open),
            stop("clock", clockButton, () => clockButton.clicked()));
        return out;
    }

    // the menus up and the entry chosen in each, and whether the updates card is open, for the tests (IPC bar keys)
    function menuReport(): var {
        return Object.assign(activeWindow.menuReport(), sysTray.menuReport(), {
            "updates": updateBadge.keyButton.toggled
        });
    }

    BarKeys {
        id: barKeys
        scheme: root.scheme
        source: root.keyStops
        menuUp: root.menuOpen
        forward: key => sysTray.handleMenuKey(key)
        onGaveBack: {
            activeWindow.closeMenus();
            sysTray.closeAll();
        }
    }
    // a click on the empty bar, which no item takes, closes a tray icon's menu opened by key (SysTray)
    TapHandler {
        acceptedButtons: Qt.AllButtons
        onTapped: sysTray.closeKeyedMenu()
    }

    // Background shadow
    Loader {
        active: Config.options.bar.showBackground && Config.options.bar.cornerStyle === 1 && Config.options.bar.floatStyleShadow
        anchors.fill: barBackground
        sourceComponent: StyledRectangularShadow {
            anchors.fill: undefined // The loader's anchors act on this, and this should not have any anchor
            target: barBackground
        }
    }
    // Background
    Rectangle {
        id: barBackground
        anchors {
            fill: parent
            margins: Config.options.bar.cornerStyle === 1 ? (Appearance.sizes.hyprlandGapsOut) : 0 // idk why but +1 is needed
        }
        color: root.scheme.surface
        radius: Config.options.bar.cornerStyle === 1 ? Appearance.rounding.windowRounding : 0
        border.width: Config.options.bar.cornerStyle === 1 ? 1 : 0
        border.color: Appearance.colors.colLayer0Border
    }

    FocusedScrollMouseArea { // Left side | scroll to change brightness
        id: barLeftSideMouseArea
        // Clicks belong to the logo and the global-menu
        // controls below. This parent exists only for hover and wheel input.
        acceptedButtons: Qt.NoButton

        anchors {
            top: parent.top
            bottom: parent.bottom
            left: parent.left
            right: mediaChip.left
        }
        implicitWidth: leftSectionRowLayout.implicitWidth
        implicitHeight: Appearance.sizes.baseBarHeight

        onScrollDown: Brightness.decreaseBrightness()
        onScrollUp: Brightness.increaseBrightness()
        onMovedAway: GlobalStates.osdBrightnessOpen = false
        // Visual content
        ScrollHint {
            reveal: barLeftSideMouseArea.hovered
            icon: Hyprsunset.gamma === 100 ? "light_mode" : "wb_twilight"
            tooltipText: Translation.tr("Scroll to change brightness")
            side: "left"
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
        }

        RowLayout {
            id: leftSectionRowLayout
            anchors.fill: parent
            spacing: 0

            LaunchpadButton {
                id: launchpadButton
                Layout.alignment: Qt.AlignVCenter
                // Same visual gap as the clock has on the right. The clock is
                // bare text, so screenRounding lands on its glyphs; the star is
                // centred in a button, so its box has to start that much sooner.
                Layout.leftMargin: Appearance.rounding.screenRounding - launchpadButton.iconInset
                // Resting veil, not transparent: the star's blades are separated
                // by hairline gaps that vanish against the bar without a field
                // behind them. Thinner than colBarElementBackground - this one
                // only has to separate the star, not carry a label.
                // the target, not the fade: RippleButton eases its background itself
                colBackground: barLeftSideMouseArea.hovered ? root.scheme.target.element : ColorUtils.transparentize(root.scheme.target.fg, 0.965)
            }

            ActiveWindow {
                id: activeWindow
                Layout.leftMargin: Appearance.spacing.normal
                Layout.rightMargin: Appearance.rounding.screenRounding
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: root.useShortenedForm === 0
            }
        }
    }

    Row { // Middle section
        id: middleSection
        anchors {
            top: parent.top
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
        }
        spacing: Appearance.spacing.small

        BarGroup {
            id: middleCenterGroup
            anchors.verticalCenter: parent.verticalCenter
            padding: workspacesWidget.widgetPadding

            Workspaces {
                id: workspacesWidget
                Layout.fillHeight: true
                MouseArea {
                    // Right-click to toggle overview
                    anchors.fill: parent
                    acceptedButtons: Qt.RightButton

                    onPressed: event => {
                        if (event.button === Qt.RightButton) {
                            GlobalStates.overviewOpen = !GlobalStates.overviewOpen;
                        }
                    }
                }

                WorkspaceHelp {
                    id: workspaceHelp
                    target: workspacesWidget
                }
            }
        }

    }

    // island chips hang beside the workspaces, not in them: inside, they pushed the workspaces off centre
    IslandChip {
        id: mediaChip
        page: "media"
        visible: root.useShortenedForm === 0 && MprisController.hasActiveMedia
        anchors {
            right: middleSection.left
            rightMargin: mediaChip.visible ? Appearance.spacing.small : 0
            verticalCenter: parent.verticalCenter
        }

        BarGroup {
            id: mediaGroup
            Media {
                id: mediaWidget
                Layout.fillHeight: true
            }
        }
    }

    IslandChip {
        id: timerChip
        page: "timer"
        visible: root.useShortenedForm === 0 && pomodoro.inSession
        anchors {
            left: middleSection.right
            leftMargin: timerChip.visible ? Appearance.spacing.small : 0
            verticalCenter: parent.verticalCenter
        }

        BarGroup {
            id: timerGroup
            Pomodoro {
                id: pomodoro
                Layout.fillHeight: true
            }
        }
    }

    FocusedScrollMouseArea { // Right side | scroll to change volume
        id: barRightSideMouseArea
        // Hover and wheel only. The clock owns its click; a strip-wide toggle would open the
        // panel, which marks every notification read.
        acceptedButtons: Qt.NoButton

        anchors {
            top: parent.top
            bottom: parent.bottom
            left: timerChip.right
            right: parent.right
        }
        implicitWidth: rightSectionRowLayout.implicitWidth
        implicitHeight: Appearance.sizes.baseBarHeight

        onScrollDown: Audio.decrementVolume();
        onScrollUp: Audio.incrementVolume();
        onMovedAway: GlobalStates.osdVolumeOpen = false;

        // Visual content
        ScrollHint {
            reveal: barRightSideMouseArea.hovered
            icon: "volume_up"
            tooltipText: Translation.tr("Scroll to change volume")
            side: "right"
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
        }

        RowLayout {
            id: rightSectionRowLayout
            anchors.fill: parent
            spacing: Appearance.spacing.normal

            Item { // absorbs slack so the cluster pins to the right edge
                Layout.fillWidth: true
                Layout.fillHeight: true
            }

            SysTray {
                id: sysTray
                visible: root.useShortenedForm === 0
                Layout.fillWidth: false
                Layout.fillHeight: true
                invertSide: Config?.options.bar.bottom
            }

            ModeIndicators { // each only while on, each its own hit area
                id: modeIndicators
                Layout.alignment: Qt.AlignVCenter
            }

            UpdateBadge {
                id: updateBadge
            }

            HyprlandXkbIndicator {
                id: layoutIndicator
                Layout.alignment: Qt.AlignVCenter
                color: root.scheme.fg
            }

            NetworkIndicator {
                id: networkIndicator
                Layout.alignment: Qt.AlignVCenter
            }

            BatteryIndicator {
                id: batteryIndicator
                visible: (root.useShortenedForm < 2 && Battery.available)
                Layout.alignment: Qt.AlignVCenter
            }

            BarPanelButton { // the clock, with the date and the unread dot: the right panel's one door
                id: clockButton
                objectName: "clockButton"
                Layout.rightMargin: Appearance.rounding.screenRounding - Appearance.spacing.small
                toggled: GlobalStates.sidebarRightOpen
                onClicked: GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen

                contentItem: Item {
                    implicitWidth: clockSlot.implicitWidth
                    implicitHeight: clockSlot.implicitHeight

                    PluginSlot {
                        id: clockSlot
                        anchors.centerIn: parent
                        pluginId: "koompi.clock"
                        builtin: ClockWidget {
                            color: root.scheme.fg
                        }
                    }
                }
            }
        }
    }
}
