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
    property var reading: null // what the sampler read of the icon; null until it has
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

    // One pass over the icon's solid pixels. Flat when under 2% stray more than a fifth of the
    // range from the commonest colour; otherwise the grey span it covers, a stray 2% trimmed each end.
    function read(data: var): var {
        const counts = {};
        const solid = [];
        for (let i = 0; i < data.length; i += 4) {
            if (data[i + 3] < 128)
                continue;
            const key = (data[i] >> 4) << 8 | (data[i + 1] >> 4) << 4 | data[i + 2] >> 4;
            counts[key] = (counts[key] ?? 0) + 1;
            solid.push(i);
        }
        if (solid.length === 0)
            return { glyph: true, low: 0, high: 1 };
        const top = Number(Object.keys(counts).reduce((a, b) => counts[a] >= counts[b] ? a : b));
        const ref = [(top >> 8) * 16 + 8, (top >> 4 & 15) * 16 + 8, (top & 15) * 16 + 8];
        const strays = solid.filter(i => [0, 1, 2].some(c => Math.abs(data[i + c] - ref[c]) > 51));
        if (strays.length < solid.length * 0.02)
            return { glyph: true, low: 0, high: 1 };
        // Desaturate's grey is the plain mean of the channels
        const greys = solid.map(i => (data[i] + data[i + 1] + data[i + 2]) / 765).sort((a, b) => a - b);
        const low = greys[Math.floor(greys.length * 0.02)], high = greys[Math.ceil(greys.length * 0.98) - 1];
        return high - low < 0.1 ? { glyph: false, low: 0, high: 1 } : { glyph: false, low: low, high: high };
    }

    signal menuOpened(qsWindow: var)
    signal menuClosed()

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
        tooltip.text = TrayService.getTooltipForItem(root.item);
    }

    Loader {
        id: menu
        function open() {
            menu.active = true;
        }
        active: false
        sourceComponent: SysTrayMenu {
            Component.onCompleted: this.open();
            trayItemMenuHandle: root.item.menu
            trayItemId: root.item.id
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
            }
        }
    }

    IconImage {
        id: trayIcon
        visible: !Config.options.tray.monochromeIcons && trayIcon.status !== Image.Error
        source: root.item.icon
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

    // reads the icon's pixels once per picture the app sends and never per frame
    Canvas {
        id: sampler
        anchors.fill: trayIcon
        visible: false
        renderStrategy: Canvas.Immediate
        readonly property string key: sampler.available && Config.options.tray.monochromeIcons
            && trayIcon.status === Image.Ready && sampler.width > 0 ? String(root.item.icon) : ""
        onKeyChanged: {
            if (sampler.key === "")
                return;
            sampler.loadImage(sampler.key);
            if (!sampler.isImageLoading(sampler.key))
                sampler.requestPaint();
        }
        onImageLoaded: sampler.requestPaint()
        onPaint: {
            const url = sampler.key;
            if (url === "" || sampler.isImageLoading(url))
                return;
            // a picture the canvas cannot read is tinted, as every icon was before
            let reading = { glyph: true, low: 0, high: 1 };
            if (sampler.isImageLoaded(url)) {
                const ctx = sampler.getContext("2d");
                ctx.clearRect(0, 0, sampler.width, sampler.height);
                ctx.drawImage(url, 0, 0, sampler.width, sampler.height);
                reading = root.read(ctx.getImageData(0, 0, sampler.width, sampler.height).data);
            }
            sampler.unloadImage(url);
            root.reading = reading;
        }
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
