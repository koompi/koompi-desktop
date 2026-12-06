import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.koompi.sidebarRight
import qs.modules.settings
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// tests/keyboard-foundation-session.sh drives this with real keys: a theme surface with the shared buttons, a text
// value and a dialog, under a parent that acts on Enter, Space and Delete as a notification group or the wallpaper grid
// does; the real Settings content in a window as SettingsWindow makes it; the real right panel with its notification
// groups. It reads back where the keys went.
ShellRoot {
    id: probe

    property int rippleClicks: 0
    property int afterClicks: 0
    property int okClicks: 0
    property int cancelClicks: 0
    property int parentKeys: 0

    SidebarRight {
        id: sr
    }
    Component.onCompleted: void Notifications.silent

    FloatingWindow {
        id: theme
        title: "kf-theme"
        visible: true
        implicitWidth: 900
        implicitHeight: 520
        color: Appearance.m3colors.m3background

        Item {
            id: host
            objectName: "kf-host"
            anchors.fill: parent
            focus: true
            Keys.onPressed: event => {
                if ([Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space, Qt.Key_Delete].includes(event.key)) {
                    probe.parentKeys++;
                    event.accepted = true;
                }
            }

            Rectangle { // a Settings card
                x: 20
                y: 20
                width: 400
                height: 480
                radius: Appearance.rounding.normal
                color: Appearance.colors.colLayer1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 12
                    RippleButton {
                        objectName: "kf-ripple"
                        implicitWidth: 160
                        implicitHeight: 36
                        buttonRadius: Appearance.rounding.full
                        colBackground: Appearance.colors.colLayer2
                        colBackgroundHover: Appearance.colors.colLayer2Hover
                        buttonText: "Ripple"
                        onClicked: probe.rippleClicks++
                    }
                    MaterialTextArea {
                        objectName: "kf-text"
                        Layout.fillWidth: true
                        placeholderText: "Font family name"
                        text: "Sans"
                        wrapMode: TextEdit.NoWrap
                    }
                    RippleButton {
                        objectName: "kf-after"
                        implicitWidth: 160
                        implicitHeight: 36
                        buttonRadius: Appearance.rounding.full
                        colBackground: Appearance.colors.colLayer2
                        buttonText: "After"
                        onClicked: probe.afterClicks++
                    }
                    Item {
                        Layout.fillHeight: true
                    }
                }
            }

            Item { // a dialog, made as polkit's is
                x: 440
                y: 20
                width: 440
                height: 480
                WindowDialog {
                    id: dialog
                    anchors.fill: parent
                    backgroundWidth: 380
                    // shown once built, as PolkitContent does, so the card takes its content's height
                    show: false
                    Component.onCompleted: dialog.show = true
                    WindowDialogTitle {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: "Authentication"
                    }
                    WindowDialogParagraph {
                        Layout.fillWidth: true
                        text: "A probe asks for nothing."
                    }
                    WindowDialogButtonRow {
                        Layout.bottomMargin: 10
                        Item {
                            Layout.fillWidth: true
                        }
                        DialogButton {
                            objectName: "kf-cancel"
                            buttonText: "Cancel"
                            onClicked: probe.cancelClicks++
                        }
                        DialogButton {
                            objectName: "kf-ok"
                            buttonText: "OK"
                            onClicked: probe.okClicks++
                        }
                    }
                }
            }
        }
    }

    // the Settings window as modules/koompi/settings/SettingsWindow.qml makes it, opened on the Interface page
    FloatingWindow {
        id: settingsWindow
        title: "KOOMPI Settings"
        visible: false
        implicitWidth: 1100
        implicitHeight: 750
        color: Appearance.m3colors.m3background
        SettingsContent {
            id: settingsContent
            anchors.fill: parent
            initialPage: "interface"
        }
    }

    // the item with the keys, in whichever of the probe's windows has them (a FloatingWindow is a proxy: its QQuickWindow
    // is the one an item inside it is attached to)
    function focusItem(): Item {
        for (const i of [settingsContent, host, sr.content]) {
            const item = i?.Window.window?.activeFocusItem ?? null;
            if (item && item.Window.active)
                return item;
        }
        return null;
    }
    function walk(item, test, out): var {
        if (!item)
            return out;
        if (test(item))
            out.push(item);
        for (const k of item.children ?? [])
            probe.walk(k, test, out);
        return out;
    }
    function named(root, name): Item {
        return probe.walk(root, i => i.objectName === name && i.visible, [])[0] ?? null;
    }
    function notice(item): var {
        for (let i = item; i; i = i.parent)
            if (i.notificationObject !== undefined)
                return i.notificationObject;
        return null;
    }
    // a name for an item: its objectName, its notice's summary and its label, or its field's placeholder
    function describe(item): string {
        if (!item)
            return "none";
        if (item.objectName)
            return item.objectName;
        const n = probe.notice(item);
        if (n)
            return n.summary + "/" + (item.buttonText || item.contentItem?.text || "");
        if (item.placeholderText !== undefined)
            return "field:" + item.placeholderText;
        return String(item).replace(/_QMLTYPE.*|\(0x.*/, "");
    }
    // every shared ring drawn for an item, once each: a control's background is in its children too, unless it was
    // given a parent of its own
    function ringsOf(item): var {
        const test = i => String(i).startsWith("FocusRing") && i.control === item;
        return [...new Set(probe.walk(item.background ?? null, test, probe.walk(item, test, [])))];
    }
    function lum(c): real {
        const f = v => v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
        return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
    }
    function contrast(a, b): real {
        const x = probe.lum(a), y = probe.lum(b);
        return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05);
    }
    function over(top, under): color {
        const a = top.a;
        return Qt.rgba(top.r * a + under.r * (1 - a), top.g * a + under.g * (1 - a), top.b * a + under.b * (1 - a), 1);
    }
    // what is drawn under an item: every coloured ancestor from the window down, laid over the window's colour, or over
    // the fill a window names where a shape draws its card (the right panel's, SidebarRightWindow.fill)
    function surfaceUnder(item): color {
        const chain = [];
        for (let i = item.parent; i; i = i.parent)
            if (i.color !== undefined && i.color !== null && i.color.a !== undefined && i.visible && i.color.a > 0)
                chain.unshift(i.color);
        const win = item.QsWindow.window;
        let c = win?.fill ?? item.Window.window?.color ?? Qt.rgba(0, 0, 0, 1);
        if (c.a < 1)
            c = probe.over(c, Qt.rgba(0, 0, 0, 1));
        for (const k of chain)
            c = probe.over(k, c);
        return c;
    }
    function hex(c): string {
        const h = v => Math.round(v * 255).toString(16).padStart(2, "0");
        return "#" + h(c.r) + h(c.g) + h(c.b);
    }
    function fontField(prefix): Item {
        return probe.walk(settingsContent, i => String(i).startsWith("MaterialTextArea") && i.visible
            && i.placeholderText.startsWith(prefix), [])[0] ?? null;
    }

    IpcHandler {
        target: "probe"

        function focused(): string {
            return probe.describe(probe.focusItem());
        }
        // the focused item's ring: shown or hidden, its colour and the colour it should be (the surface's text), and
        // its contrast with the item's plate and with the surface under the item
        function ring(): string {
            const item = probe.focusItem();
            if (!item)
                return "none";
            const rings = probe.ringsOf(item);
            if (rings.length === 0)
                return "rings=0";
            const r = rings[0];
            const want = (r.scheme ?? r.QsWindow.window?.scheme)?.fg ?? Appearance.colors.colOnLayer0;
            const ink = r.visible ? r.border.color : want;
            const surface = probe.surfaceUnder(item);
            const plate = probe.over(item.background?.color ?? item.color ?? Qt.rgba(0, 0, 0, 0), surface);
            return `rings=${rings.length} shown=${r.visible} colour=${probe.hex(ink)} want=${probe.hex(want)} plate=${probe.contrast(ink, plate).toFixed(2)} surface=${probe.contrast(ink, surface).toFixed(2)}`;
        }
        // the theme's light palette (scripts/colors/palette.json's light set), applied as the shell applies its colours
        function light(json: string): void {
            MaterialThemeLoader.applyColors(json);
        }
        function counts(): string {
            return `ripple=${probe.rippleClicks} after=${probe.afterClicks} ok=${probe.okClicks} cancel=${probe.cancelClicks} parent=${probe.parentKeys}`;
        }
        function focusHost(): void {
            host.forceActiveFocus();
        }
        // an item's centre in its window, for a pointer click
        function centre(name: string): string {
            const item = probe.named(theme.contentItem, name);
            const p = item?.mapToItem(null, item.width / 2, item.height / 2);
            return p ? `${Math.round(p.x)} ${Math.round(p.y)}` : "none";
        }
        function text(name: string): string {
            return JSON.stringify(probe.named(theme.contentItem, name)?.text ?? null);
        }

        function openSettings(): void {
            settingsWindow.visible = true;
        }
        function closeSettings(): void {
            settingsWindow.visible = false;
        }
        // the Interface page's Main font value, focused as a click would leave it
        function focusMainFont(): string {
            const field = probe.fontField("Font family name (e.g., Google Sans");
            field?.forceActiveFocus();
            return field ? "field:" + field.placeholderText : "none";
        }
        function fonts(): string {
            const main = probe.fontField("Font family name (e.g., Google Sans"), numbers = probe.fontField("Font family name");
            const f = Config.options.appearance.fonts;
            return JSON.stringify({ "mainField": main?.text ?? null, "main": f.main, "numbers": f.numbers });
        }

        // the right panel's group for an app: expanded, how many notices, their summaries
        function group(app: string): string {
            const g = probe.named(sr.content, "nc-group-" + app);
            if (!g)
                return "none";
            return `expanded=${g.expanded} count=${g.notificationCount} ${g.notifications.map(n => n.summary).join("|")}`;
        }
    }
}
