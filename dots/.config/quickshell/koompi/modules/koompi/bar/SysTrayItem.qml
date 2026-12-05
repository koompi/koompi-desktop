pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import Qt5Compat.GraphicalEffects
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

MouseArea {
    id: root
    // the colours of the surface it is drawn on: the bar's glass may be the other tone (BarScheme)
    readonly property BarScheme barScheme: root.QsWindow.window?.barScheme ?? ownBarScheme
    BarScheme {
        id: ownBarScheme
    }
    required property SystemTrayItem item
    property bool targetMenuOpen: false

    // A glyph, one flat colour on clear, is drawn in the bar's ink. A picture (an app's mark on
    // a plate, several colours) is drawn grey, its own darkest to lightest spread from the ink to
    // a grey nearer the bar, so the plate stands off the bar and its mark off the plate in either tone.
    readonly property var reading: sampler.reading // what the sampler read of the icon; null until it has
    readonly property bool isGlyph: root.reading?.glyph ?? true
    readonly property color ink: root.barScheme.fg
    readonly property color ground: root.barScheme.worstCase
    readonly property bool inkIsLight: root.luminance(root.ink) > root.luminance(root.ground)
    // the contrast midpoint of the bar and its ink: a plate drawn there holds the same ratio to the
    // bar as its mark holds to it, about 3:1 on a dark bar and 4:1 on a light one
    readonly property color plateInk: {
        const g = root.luminance(root.ground), i = root.luminance(root.ink);
        const mid = Math.sqrt((g + 0.05) * (i + 0.05)) - 0.05;
        const y = v => Math.pow(v, 1 / 2.2); // near enough to sRGB for a grey
        return ColorUtils.mix(root.ink, root.ground, Math.abs(y(i) - y(g)) < 0.01 ? 0.5 : (y(mid) - y(g)) / (y(i) - y(g)));
    }
    readonly property color darkEnd: root.isGlyph || !root.inkIsLight ? root.ink : root.plateInk
    readonly property color lightEnd: root.isGlyph || root.inkIsLight ? root.ink : root.plateInk

    function luminance(c: color): real {
        const lin = v => v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
        return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b);
    }

    signal menuOpened(qsWindow: var)
    signal menuClosed()

    // The bar's keys (BarKeys): Enter does what a click does, or opens the menu of an app that is only a menu, as the
    // tray list's rows do; Down opens the menu with its first entry chosen.
    function activateByKey(): void {
        if (root.item?.onlyMenu && root.item?.hasMenu)
            root.openMenuByKey();
        else
            root.item?.activate();
    }
    function openMenuByKey(): void {
        if (!root.item?.hasMenu || menu.active)
            return;
        menu.keyed = true;
        menu.open();
    }

    BarKeyRing {
        inset: 6
    }

    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    implicitWidth: 20
    implicitHeight: 20
    onPressed: (event) => {
        switch (event.button) {
        case Qt.LeftButton:
            item.activate();
            break;
        case Qt.RightButton:
            if (item.hasMenu)
                if (menu.active && menu.item && typeof menu.item.close === "function")
                    menu.item.close();
                else 
                    menu.open();
            break;
        }
        event.accepted = true;
    }
    onEntered: {
        tooltip.text = root.item ? TrayService.getTooltipForItem(root.item) : "";
    }

    Loader {
        id: menu
        property bool keyed: false
        function open() {
            menu.active = true;
        }
        active: false
        sourceComponent: SysTrayMenu {
            Component.onCompleted: this.open();
            keyOpened: menu.keyed
            trayItemMenuHandle: root.item?.menu ?? null
            trayItemId: root.item?.id ?? ""
            scheme: root.barScheme
            fill: root.QsWindow.window?.barSurface ?? "transparent"
            anchor {
                window: root.QsWindow.window
                item: root
                gravity: Config.options.bar.vertical
                    ? (Config.options.bar.bottom ? Edges.Left : Edges.Right)
                    : (Config.options.bar.bottom ? Edges.Top : Edges.Bottom)
                edges: Config.options.bar.vertical
                    ? (Config.options.bar.bottom ? Edges.Left : Edges.Right)
                    : (Config.options.bar.bottom ? Edges.Top : Edges.Bottom)
            }
            onMenuOpened: (window) => root.menuOpened(window);
            onMenuClosed: {
                root.menuClosed();
                menu.active = false;
                menu.keyed = false;
            }
        }
    }

    IconImage {
        id: trayIcon
        visible: !Config.options.tray.monochromeIcons && trayIcon.status !== Image.Error
        source: root.item?.icon ?? ""
        anchors.centerIn: parent
        width: parent.width
        height: parent.height
    }

    // Qt caches a failed icon lookup for the life of the process, so an app
    // installed mid-session keeps missing until the shell restarts. Without
    // this it draws Qt's magenta checkerboard, which reads as a broken bar.
    MaterialSymbol {
        visible: trayIcon.status === Image.Error
        anchors.centerIn: parent
        text: "extension"
        iconSize: parent.height
        color: root.barScheme.fg
    }

    TrayIconSampler {
        id: sampler
        anchors.fill: trayIcon
        image: trayIcon
        source: String(root.item?.icon ?? "")
        active: Config.options.tray.monochromeIcons
    }

    Loader {
        active: Config.options.tray.monochromeIcons && trayIcon.status !== Image.Error
        anchors.fill: trayIcon
        sourceComponent: Item {
            visible: root.reading !== null
            Desaturate {
                id: desaturatedIcon
                visible: false
                anchors.fill: parent
                source: trayIcon
                desaturation: 1
            }
            // the picture's own grey span in, two ends out; alpha passes through, so clear stays clear
            LevelAdjust {
                anchors.fill: desaturatedIcon
                source: desaturatedIcon
                minimumInput: Qt.rgba(root.reading?.low ?? 0, root.reading?.low ?? 0, root.reading?.low ?? 0, 0)
                maximumInput: Qt.rgba(root.reading?.high ?? 1, root.reading?.high ?? 1, root.reading?.high ?? 1, 1)
                minimumOutput: Qt.rgba(root.darkEnd.r, root.darkEnd.g, root.darkEnd.b, 0)
                maximumOutput: Qt.rgba(root.lightEnd.r, root.lightEnd.g, root.lightEnd.b, 1)
            }
        }
    }

    PopupToolTip {
        id: tooltip
        extraVisibleCondition: root.containsMouse
        alternativeVisibleCondition: extraVisibleCondition
        anchorEdges: (!Config.options.bar.bottom && !Config.options.bar.vertical) ? Edges.Bottom : Edges.Top
    }

}
