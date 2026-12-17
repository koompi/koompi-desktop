pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets

Scope {
    id: bar
    property bool showBarBackground: Config.options.bar.showBackground

    // The bar on the focused monitor, or the first one when Hyprland has no
    // answer (a nested test instance under cage).
    function focusedBarWindow() {
        const name = Hyprland.focusedMonitor?.name ?? "";
        let first = null;
        for (let i = 0; i < barVariants.instances.length; i++) {
            const win = barVariants.instances[i].item;
            if (!win) continue;
            if (win.screen?.name === name) return win;
            first = first ?? win;
        }
        return first;
    }

    Variants {
        id: barVariants
        // For each monitor
        model: {
            const screens = Quickshell.screens;
            const list = Config.options.bar.screenList;
            if (!list || list.length === 0)
                return screens;
            return screens.filter(screen => list.includes(screen.name));
        }
        LazyLoader {
            id: barLoader
            active: GlobalStates.barOpen && !GlobalStates.screenLocked
            required property ShellScreen modelData
            component: PanelWindow { // Bar window
                id: barRoot
                screen: barLoader.modelData

                Timer {
                    id: showBarTimer
                    interval: (Config?.options.bar.autoHide.showWhenPressingSuper.delay ?? 100)
                    repeat: false
                    onTriggered: {
                        barRoot.superShow = true
                    }
                }
                Connections {
                    target: GlobalStates
                    function onSuperDownChanged() {
                        if (!Config?.options.bar.autoHide.showWhenPressingSuper.enable) return;
                        if (GlobalStates.superDown) showBarTimer.restart();
                        else {
                            showBarTimer.stop();
                            barRoot.superShow = false;
                        }
                    }
                }
                property bool superShow: false
                // a hidden bar comes down while it has the keys
                property bool mustShow: hoverRegion.containsMouse || superShow || barContent.keys.on
                // the colours of the bar's surface, glass or solid, for the widgets drawn on it and for
                // other windows through BarSurface.bars: they fade, so a reader adds no Behavior
                readonly property BarScheme barScheme: barContent.scheme
                // what the menus hanging from it are cut from: the glass ({flipped, tint}, null when
                // solid), the colour drawn and where it is going, and the wallpaper under it
                readonly property var barGlass: barContent.glassChoice
                readonly property color barSurface: barContent.scheme.surface
                readonly property color barSurfaceTarget: barContent.surfaceColor
                readonly property string barWallpaper: barContent.wallpaper
                // what holds the glass's tint up while a surface hangs flush from the bar (BarHang)
                readonly property var barFloor: barContent.floor
                // the bar by keyboard (Super+Alt+B, BarKeys), for the rings on its items and its popups'
                readonly property var barKeys: barContent.keys
                function barMenus(): var {
                    return barContent.menuReport();
                }
                // the screen it registered under, kept for leaving after the screen is gone
                property string registeredScreen: ""

                // The bar arrives rather than appears. One frame off screen, then
                // the autohide slide brings it down - reusing that Behavior rather
                // than adding a second animation for the same movement. Latched, so
                // a hover reveal later in the session is not a fresh entrance.
                property bool entered: false
                Timer {
                    interval: 80
                    running: true
                    onTriggered: barRoot.entered = true
                }
                exclusionMode: ExclusionMode.Ignore
                exclusiveZone: (Config?.options.bar.autoHide.enable && (!mustShow || !Config?.options.bar.autoHide.pushWindows)) ? 0 :
                    Appearance.sizes.baseBarHeight + (Config.options.bar.cornerStyle === 1 ? Appearance.sizes.hyprlandGapsOut : 0)
                WlrLayershell.namespace: "quickshell:bar"
                WlrLayershell.keyboardFocus: barContent.menuOpen || barContent.keys.on
                    ? WlrKeyboardFocus.OnDemand
                    : WlrKeyboardFocus.None
                implicitHeight: Appearance.sizes.barHeight + Appearance.rounding.screenRounding
                mask: Region {
                    item: hoverMaskRegion
                }
                color: "transparent"

                // Positioning
                anchors {
                    top: !Config.options.bar.bottom
                    bottom: Config.options.bar.bottom
                    left: true
                    right: true
                }

                margins {
                    right: (Config.options.interactions.deadPixelWorkaround.enable && barRoot.anchors.right) * -1
                    bottom: (Config.options.interactions.deadPixelWorkaround.enable && barRoot.anchors.bottom) * -1
                }

                // Include in focus grab
                Component.onCompleted: {
                    GlobalFocusGrab.addPersistent(barRoot);
                    barRoot.registeredScreen = barLoader.modelData.name;
                    BarSurface.register(barRoot.registeredScreen, barRoot);
                    // Super+Alt+B opened the bar: the focused monitor's takes the keys once it is up
                    if (bar.keysWanted && barLoader.modelData.name === (Hyprland.focusedMonitor?.name ?? barLoader.modelData.name)) {
                        bar.keysWanted = false;
                        Qt.callLater(() => barContent.keys.enter());
                    }
                }
                Component.onDestruction: {
                    GlobalFocusGrab.removePersistent(barRoot);
                    BarSurface.unregister(barRoot.registeredScreen, barRoot);
                }

                MouseArea  {
                    id: hoverRegion
                    hoverEnabled: true
                    anchors {
                        fill: parent
                        rightMargin: (Config.options.interactions.deadPixelWorkaround.enable && barRoot.anchors.right) * 1
                        bottomMargin: (Config.options.interactions.deadPixelWorkaround.enable && barRoot.anchors.bottom) * 1
                    }

                    Item {
                        id: hoverMaskRegion
                        anchors {
                            fill: barContent
                            topMargin: -Config.options.bar.autoHide.hoverRegionWidth
                            bottomMargin: -Config.options.bar.autoHide.hoverRegionWidth
                        }
                    }

                    BarContent {
                        id: barContent
                        
                        implicitHeight: Appearance.sizes.barHeight
                        anchors {
                            right: parent.right
                            left: parent.left
                            top: parent.top
                            bottom: undefined
                            topMargin: (!barRoot.entered || (Config?.options.bar.autoHide.enable && !mustShow)) ? -Appearance.sizes.barHeight : 0
                            bottomMargin: (Config.options.interactions.deadPixelWorkaround.enable && barRoot.anchors.bottom) * -1
                            rightMargin: (Config.options.interactions.deadPixelWorkaround.enable && barRoot.anchors.right) * -1
                        }
                        Behavior on anchors.topMargin {
                            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                        }
                        Behavior on anchors.bottomMargin {
                            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                        }

                        states: State {
                            name: "bottom"
                            when: Config.options.bar.bottom
                            AnchorChanges {
                                target: barContent
                                anchors {
                                    right: parent.right
                                    left: parent.left
                                    top: undefined
                                    bottom: parent.bottom
                                }
                            }
                            PropertyChanges {
                                target: barContent
                                anchors.topMargin: 0
                                anchors.bottomMargin: (!barRoot.entered || (Config?.options.bar.autoHide.enable && !mustShow)) ? -Appearance.sizes.barHeight : 0
                            }
                        }
                    }

                    // Round decorators
                    Loader {
                        id: roundDecorators
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: barContent.bottom
                            bottom: undefined
                        }
                        height: Appearance.rounding.screenRounding
                        active: showBarBackground && Config.options.bar.cornerStyle === 0 // Hug

                        states: State {
                            name: "bottom"
                            when: Config.options.bar.bottom
                            AnchorChanges {
                                target: roundDecorators
                                anchors {
                                    right: parent.right
                                    left: parent.left
                                    top: undefined
                                    bottom: barContent.top
                                }
                            }
                        }

                        sourceComponent: Item {
                            implicitHeight: Appearance.rounding.screenRounding
                            RoundCorner {
                                id: leftCorner
                                anchors {
                                    top: parent.top
                                    bottom: parent.bottom
                                    left: parent.left
                                }

                                implicitSize: Appearance.rounding.screenRounding
                                color: barContent.scheme.surface

                                corner: RoundCorner.CornerEnum.TopLeft
                                states: State {
                                    name: "bottom"
                                    when: Config.options.bar.bottom
                                    PropertyChanges {
                                        leftCorner.corner: RoundCorner.CornerEnum.BottomLeft
                                    }
                                }
                            }
                            RoundCorner {
                                id: rightCorner
                                anchors {
                                    right: parent.right
                                    top: !Config.options.bar.bottom ? parent.top : undefined
                                    bottom: Config.options.bar.bottom ? parent.bottom : undefined
                                }
                                implicitSize: Appearance.rounding.screenRounding
                                color: barContent.scheme.surface

                                corner: RoundCorner.CornerEnum.TopRight
                                states: State {
                                    name: "bottom"
                                    when: Config.options.bar.bottom
                                    PropertyChanges {
                                        rightCorner.corner: RoundCorner.CornerEnum.BottomRight
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Super+Alt+B (keybinds_bar.lua): the focused monitor's bar takes the keys, or, when one has them, gives them back
    // to the window that had them. A bar turned off comes back on for it.
    property bool keysWanted: false
    function toggleKeys(): void {
        const holding = barVariants.instances.map(loader => loader.item).filter(win => win?.barKeys?.on);
        if (holding.length > 0)
            return holding.forEach(win => win.barKeys.leave());
        const win = bar.focusedBarWindow();
        if (win)
            win.barKeys.enter();
        else if (!GlobalStates.screenLocked) {
            bar.keysWanted = true;
            GlobalStates.barOpen = true;
        }
    }

    GlobalShortcut {
        name: "barFocus"
        description: "Gives the bar the keyboard, or gives it back"
        onPressed: bar.toggleKeys()
    }

    IpcHandler {
        target: "bar"

        function toggle(): void {
            GlobalStates.barOpen = !GlobalStates.barOpen
        }

        // where the bar's keys are, for the tests: {on, stop, stops} of the bar that has them, else the focused one's
        function keys(): string {
            const wins = barVariants.instances.map(loader => loader.item).filter(win => !!win);
            const win = wins.find(w => w.barKeys.on) ?? bar.focusedBarWindow();
            return JSON.stringify(win ? Object.assign(win.barKeys.report(), win.barMenus()) : {});
        }

        function close(): void {
            GlobalStates.barOpen = false
        }

        function open(): void {
            GlobalStates.barOpen = true
        }
    }

    GlobalShortcut {
        name: "barToggle"
        description: "Toggles bar on press"

        onPressed: {
            GlobalStates.barOpen = !GlobalStates.barOpen;
        }
    }

    GlobalShortcut {
        name: "barOpen"
        description: "Opens bar on press"

        onPressed: {
            GlobalStates.barOpen = true;
        }
    }

    GlobalShortcut {
        name: "barClose"
        description: "Closes bar on press"

        onPressed: {
            GlobalStates.barOpen = false;
        }
    }
}
