import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets

Item { // Faux global menu: bold app name + window title
    id: root
    // the colours of the surface it is drawn on: the bar's glass may be the other tone (BarScheme)
    readonly property BarScheme barScheme: root.QsWindow.window?.barScheme ?? ownBarScheme
    BarScheme {
        id: ownBarScheme
    }
    /// Whether either menu over this window is up. The bar takes keyboard focus
    /// on this, so both menus have to be in it or one of them gets no keys.
    readonly property bool menuOpen: globalMenu.menuOpen || actionsMenu.menuOpen
    readonly property HyprlandMonitor monitor: Hyprland.monitorFor(root.QsWindow.window?.screen)
    readonly property var activeWindow: HyprlandData.activeWindow
    // Asked of Hyprland, not inferred from the focused window: that monitor arrives
    // through polled hyprctl, lags, and keeps naming the old output when focus moves
    // to a monitor with no windows on it.
    readonly property bool focusingThisMonitor: Hyprland.focusedMonitor?.id === root.monitor?.id
    property var biggestWindow: HyprlandData.biggestWindowForWorkspace(HyprlandData.monitors[root.monitor?.id]?.activeWorkspace.id)

    readonly property bool hasWindow: root.focusingThisMonitor && (root.activeWindow?.mapped ?? false)
    readonly property var launch: root.focusingThisMonitor ? LaunchFeedback.current : null
    readonly property bool launching: root.launch !== null
    /// Whether clicking the app identity opens the window's own actions. Only a
    /// real focused window has actions to offer; the fallback identity of the
    /// biggest window on an unfocused monitor is a label, not a target.
    readonly property bool actionsAvailable: root.hasWindow && !root.launching && Config.options.windows.actionsMenu
    readonly property string appClass: root.hasWindow ? (root.activeWindow?.class ?? "") : ((root.biggestWindow?.class) ?? "")
    readonly property string windowTitle: root.hasWindow ? (root.activeWindow?.title ?? "") : ((root.biggestWindow?.title) ?? "")
    readonly property string nameText: root.launching ? root.launch.name : root.prettyName(root.appClass)
    readonly property string titleText: root.launching ? Translation.tr("Opening…") : root.cleanTitle(root.windowTitle)
    // the icon and the name dim, never the Opening line: it is the text that says what is happening
    readonly property real dim: root.launching ? (Appearance.reduceMotion ? 0.7 : root.pulseLevel) : 1
    // which tab of how many, from the window's own group, which Hyprland reports with every event
    readonly property var groupMembers: root.hasWindow && !root.launching ? (root.activeWindow?.grouped ?? []) : []
    readonly property string groupTag: root.groupMembers.length > 1 ? (root.groupMembers.indexOf(root.activeAddress) + 1) + "/" + root.groupMembers.length : ""
    readonly property string groupLabel: groupLine.text
    readonly property real nameOpacity: appName.opacity
    readonly property real titleOpacity: titleLine.opacity
    readonly property bool pulsing: pulse.running
    readonly property bool menuShown: globalMenu.visible
    readonly property bool nameElided: appName.truncated
    property real pulseLevel: 1

    function prettyName(s) {
        if (!s || s.length === 0)
            return Translation.tr("Desktop");
        var n = String(s).split('.').pop().replace(/[-_]/g, ' ');
        return n.replace(/\b\w/g, function (c) {
            return c.toUpperCase();
        });
    }

    function cleanTitle(s) {
        if (!s)
            return "";
        // Strip leading whitespace + symbol/icon code points (Braille, arrows, BMP PUA,
        // variation selectors) and astral-plane glyphs (emoji / supplementary-PUA Nerd Font
        // icons, which arrive as UTF-16 surrogate pairs). \u escapes only - Qt's QML JS
        // engine has no \p{L} unicode-property support.
        var t = String(s).replace(/^[\s -⯿⸀-⹿-︀-️\uD800-\uDFFF]+/, "").trim();
        // Strip " - AppName" suffix (e.g. "Page - Google Chrome") case-insensitively.
        var name = root.prettyName(root.appClass).toLowerCase();
        if (name.length > 0 && name !== Translation.tr("Desktop").toLowerCase()) {
            var lower = t.toLowerCase();
            var seps = [" - ", " — ", " – "];
            for (var i = 0; i < seps.length; i++) {
                if (lower.endsWith(seps[i] + name)) {
                    t = t.slice(0, t.length - (seps[i] + name).length).trim();
                    break;
                }
            }
            // Hide row entirely if what remains is just the app name.
            if (t.toLowerCase() === name)
                return "";
        }
        return t;
    }

    /// Cap on the app-identity block, so a very long window title elides instead
    /// of growing the left region under the centered workspaces. Derived from the
    /// screen rather than from this item's own width, which would bind back into
    /// the layout that sizes it.
    readonly property real identityMaxWidth: Math.max(160, Math.round((root.QsWindow.window?.screen?.width ?? 1920) * 0.18))

    // the name's width, not the title's, which moves the menubar; whole pixels, or a fractional scale cuts the name short
    readonly property real identityWidth: Math.min(Math.ceil(Math.max(appName.implicitWidth, root.launching ? titleLine.implicitWidth : 0)), root.identityMaxWidth)

    implicitWidth: rowLayout.implicitWidth

    RowLayout {
        id: rowLayout

        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 6

        Item { // The identity block, and the window actions menu's pointer target
            id: identityBlock

            Layout.fillHeight: true
            // Full bar height whether or not the app menu beside it is showing,
            // because the popup below anchors to this item's bottom edge and
            // expects that edge to be the bar's.
            implicitHeight: Appearance.sizes.baseBarHeight
            implicitWidth: identityRow.implicitWidth

            Rectangle { // Same treatment the app menu titles get, so it reads as clickable
                anchors.centerIn: parent
                width: parent.width + 8
                height: Math.min(parent.height, 30)
                radius: Appearance.rounding.small
                // hover is eased as opacity; the scheme's colour already fades
                color: root.barScheme.hover
                opacity: root.actionsAvailable && (actionsMenu.menuOpen || identityHover.hovered) ? 1 : 0

                Behavior on opacity {
                    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                }
            }

            BarKeyRing { // the bar's keys on the window's name: the ring on the plate hover lights
                anchors.fill: undefined
                anchors.centerIn: parent
                width: parent.width + 8
                height: Math.min(parent.height, 30)
                radius: Appearance.rounding.small
            }

            HoverHandler {
                id: identityHover
                enabled: root.actionsAvailable
            }

            TapHandler {
                enabled: root.actionsAvailable
                onTapped: {
                    // Two menus over one window, one grab each: whichever is
                    // asked for wins and the other goes away.
                    globalMenu.closeMenu();
                    actionsMenu.toggleFor(root.activeWindow);
                }
            }

            RowLayout {
                id: identityRow
                anchors.fill: parent
                spacing: 6

                AppIconPlate { // the app being started, until its window maps
                    visible: root.launching
                    Layout.alignment: Qt.AlignVCenter
                    opacity: root.dim
                    size: 24
                    bare: true // on the bar's glass, as the workspace strip
                    iconName: root.launching ? root.launch.icon : ""
                    label: root.launching ? root.launch.name : ""
                }

                ColumnLayout { // App name stacked over window title, as one bounded block
                    id: identityColumn
                    // A nested layout stretches by default and took the whole cap however short the app
                    // name was. Opting out is what makes the preferred width below the width it gets.
                    Layout.fillWidth: false
                    // Wide enough for the text, never wider than the cap. Without an
                    // explicit floor the column inherits a minimum width from its text
                    // children, which outranks the cap and is why the title used to run
                    // on instead of eliding.
                    Layout.minimumWidth: 0
                    Layout.maximumWidth: root.identityMaxWidth
                    Layout.preferredWidth: root.identityWidth
                    spacing: -4

                    StyledText { // App name, menubar-style
                        id: appName
                        Layout.fillWidth: true
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        font.weight: Font.Bold
                        opacity: root.dim
                        // An unfocused monitor still shows its window, dimmed, so the
                        // focused one is tellable apart at a glance.
                        color: root.focusingThisMonitor ? root.barScheme.fg : root.barScheme.inactive
                        elide: Text.ElideRight
                        text: root.nameText
                    }

                    RowLayout { // Window title, dimmed, and the tab it is in a group
                        Layout.fillWidth: true
                        spacing: 4
                        visible: titleLine.text.length > 0 || groupLine.text.length > 0

                        StyledText {
                            id: titleLine
                            Layout.fillWidth: true
                            visible: text.length > 0
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: root.focusingThisMonitor ? root.barScheme.subtext : root.barScheme.inactive
                            elide: Text.ElideRight
                            text: root.titleText
                        }

                        StyledText {
                            id: groupLine
                            visible: text.length > 0
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: titleLine.color
                            text: root.groupTag.length === 0 ? "" : (titleLine.text.length > 0 ? "· " : "") + root.groupTag
                        }
                    }
                }
            }
        }

        GlobalMenu { // Inline File/Edit/View menu buttons, full bar height
            id: globalMenu
            Layout.fillHeight: true
            visible: root.focusingThisMonitor && menuItems.length > 0 && !root.launching
            // The titles read as a menubar continuing the app name, so they sit on
            // the app-name row with the window title running under both. Only the
            // labels move: the item still spans the bar, so each title keeps the
            // bar-height pointer target it is clicked by.
            labelYOffset: identityBlock.y + identityColumn.y + appName.y + appName.height / 2 - (globalMenu.y + globalMenu.height / 2)
            // On a narrow bar the menu yields to the app name; whatever is left
            // over goes into its overflow button. Measured from the column's
            // implicit width, which does not depend on the layout.
            maxWidth: root.width - root.identityWidth - 24
            neighbour: root.toActions
        }

        Item { // Absorbs the leftover width, which a row of stretch-free items
            // would otherwise share out and open a gap between name and menu.
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
    }

    WindowActionsMenu { // Close, float, fullscreen, pin, move to workspace
        id: actionsMenu
        anchorItem: identityBlock
        neighbour: root.toTitles
    }

    SequentialAnimation {
        id: pulse
        running: root.launching && !Appearance.reduceMotion
        loops: Animation.Infinite
        NumberAnimation {
            target: root
            property: "pulseLevel"
            to: 0.7
            duration: Appearance.animationDuration.slowest
            easing.type: Easing.InOutSine
        }
        NumberAnimation {
            target: root
            property: "pulseLevel"
            to: 1
            duration: Appearance.animationDuration.slowest
            easing.type: Easing.InOutSine
        }
    }

    // both menus belong to the window being left
    onLaunchingChanged: {
        if (root.launching) {
            root.pulseLevel = 1;
            globalMenu.closeMenu();
            actionsMenu.closeMenu();
        }
    }

    // The two menus sit side by side over the same window and each holds its
    // own focus grab, so opening one has to put the other away.
    Connections {
        target: globalMenu
        function onMenuOpenChanged() {
            if (globalMenu.menuOpen)
                actionsMenu.closeMenu();
        }
        function onBackedOut(title) {
            root.QsWindow.window?.barKeys?.backTo(title);
        }
    }
    Connections {
        target: actionsMenu
        function onBackedOut(title) {
            root.QsWindow.window?.barKeys?.backTo(title);
        }
    }

    // The bar's keys (BarKeys): the window's name, while it has actions, then the app's menu titles. The two menus
    // read as one menubar: Left and Right past an end of either go on to the other, the new one opened before the old
    // one closes, so a menu is up throughout and the keys stay.
    function keyStops(): var {
        const own = root.actionsAvailable ? [{
                "name": "window",
                "item": identityBlock,
                "press": root.openActionsByKey,
                "drop": root.openActionsByKey
            }] : [];
        return globalMenu.visible ? own.concat(globalMenu.keyStops()) : own;
    }
    // for the tests (BarContent.menuReport): which of the two menus is up, and the entry chosen down its chain
    function menuReport(): var {
        return {
            "title": globalMenu.menuOpen ? (globalMenu.currentAnchor?.label ?? "") : "",
            "actions": actionsMenu.menuOpen,
            "chosen": (globalMenu.chain ?? actionsMenu.chain)?.highlightedPath() ?? []
        };
    }
    function closeMenus(): void {
        globalMenu.closeMenu();
        actionsMenu.closeMenu();
    }
    function openActionsByKey(): void {
        actionsMenu.keyOpened = true;
        actionsMenu.openFor(root.activeWindow);
        globalMenu.closeMenu();
    }
    function toTitles(by: int): bool {
        const titles = globalMenu.visible ? globalMenu.topLevelPositions() : [];
        if (titles.length === 0)
            return false;
        globalMenu.openByKey(titles[by > 0 ? 0 : titles.length - 1]);
        return true;
    }
    function toActions(by: int): bool {
        if (!root.actionsAvailable)
            return false;
        root.openActionsByKey();
        return true;
    }

    // The identity follows focus, so a menu left open would end up describing
    // one window and acting on another. Watching the address rather than the
    // window object, because HyprlandData hands out a fresh object on every
    // Hyprland event, a title change included.
    readonly property string activeAddress: root.activeWindow?.address ?? ""
    onActiveAddressChanged: {
        // Our own popup is a layer surface, and a grab can read as no active
        // window at all. That is not another window taking over.
        if (root.activeAddress.length > 0 && root.activeAddress !== actionsMenu.target?.address)
            actionsMenu.closeMenu();
    }
}
