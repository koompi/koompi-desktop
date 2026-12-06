//@ pragma UseQApplication
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.settings

// tests/test_keyboard_settings.sh drives Settings with real keys and asks this where they went: the item with the keys
// and its ring, the page shown, the page's Tab stops in the order Qt walks them, and the controls a pointer can use
// that Tab never reaches. The window is built as modules/koompi/settings/SettingsWindow.qml builds it: on first open,
// then shown and hidden.
ShellRoot {
    id: probe

    property string requestedPage: ""
    // every item the keys landed on since the last reset, in order
    property var trail: []

    LazySurface {
        id: surface
        open: GlobalStates.settingsOpen

        component: FloatingWindow {
            id: window
            title: "KOOMPI Settings"
            visible: GlobalStates.settingsOpen
            implicitWidth: 1100
            implicitHeight: 750
            minimumSize: Qt.size(750, 500)
            color: Appearance.m3colors.m3background
            property alias contentItem: content
            // the item with the keys, read the same way on the base, where SettingsContent keeps no such property
            readonly property Item focusNow: content.Window.activeFocusItem
            onFocusNowChanged: {
                const item = window.focusNow;
                if (item && item !== probe.trail[probe.trail.length - 1])
                    probe.trail = probe.trail.concat([item]);
            }

            onVisibleChanged: {
                if (!visible)
                    GlobalStates.settingsOpen = false;
            }

            SettingsContent {
                id: content
                anchors.fill: parent
                initialPage: probe.requestedPage
                onCloseRequested: GlobalStates.settingsOpen = false
            }
        }
    }

    function content(): Item {
        return surface.item?.contentItem ?? null;
    }
    function focusItem(): Item {
        return surface.item?.focusNow ?? null;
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
    function typeOf(item): string {
        return String(item).split(/_QML|\(/)[0];
    }
    function inside(item, ancestor): bool {
        for (let at = item; at && ancestor; at = at.parent)
            if (at === ancestor)
                return true;
        return false;
    }
    function within(item, type): bool {
        for (let at = item; at; at = at.parent)
            if (probe.typeOf(at) === type)
                return true;
        return false;
    }
    // the loaded page
    function page(): Item {
        const loader = probe.walk(probe.content(), i => probe.typeOf(i) === "QQuickLoader" && i.item && String(i.source).includes("/modules/settings/"), [])[0];
        return loader?.item ?? null;
    }
    function label(item): string {
        for (let at = item, depth = 0; at && depth < 4; at = at.parent, depth++) {
            for (const v of [at.buttonText, at.mainText, at.placeholderText, typeof at.text === "string" ? at.text : "", at.accessibleName, at.title])
                if (typeof v === "string" && v.length > 0)
                    return v.replace(/\s+/g, " ").slice(0, 60);
        }
        return "";
    }
    // a name that reads the same on the base and on the branch
    function describe(item): string {
        if (!item)
            return "none";
        const type = probe.typeOf(item);
        if (type === "NavigationRailButton")
            return "list:" + item.buttonText;
        const glyph = item.contentItem?.text ?? "";
        if (!probe.inside(item, probe.page())) {
            if (glyph === "menu" || glyph === "menu_open")
                return "railToggle";
            if (glyph === "close")
                return "close";
        }
        // a link in a page's words
        if (item.url !== undefined && item.hoveredLink !== undefined)
            return "link:" + item.url;
        if (type === "StyledSwitch" && probe.within(item, "ConfigSwitch"))
            return "inner-switch:" + probe.label(item.parent);
        if (item.placeholderText !== undefined && item.cursorPosition !== undefined)
            return "field:" + item.placeholderText;
        const kind = type === "ConfigSwitch" ? "switch" : type === "StyledSpinBox" ? "spin" : type === "StyledSlider" ? "slider"
            : type === "StyledComboBox" ? "combo" : "";
        let name = probe.label(item);
        // an icon font's glyph reads as its code point
        if (name.length > 0 && !/[A-Za-z0-9]/.test(name)) {
            const points = [];
            for (let k = 0; k < name.length; k++) {
                const point = name.codePointAt(k);
                points.push("U+" + point.toString(16).toUpperCase());
                if (point > 0xffff)
                    k++;
            }
            name = "glyph " + points.join(" ");
        }
        return (kind ? kind + ":" : "") + (name || item.objectName || type);
    }
    // the page's Tab stops in the order Qt walks them
    function stops(): var {
        const page = probe.page();
        const out = [];
        for (let at = page?.nextItemInFocusChain(true) ?? null; at && probe.inside(at, page) && !out.includes(at) && out.length < 500; at = at.nextItemInFocusChain(true))
            out.push(at);
        return out;
    }
    function hex(c): string {
        const h = v => Math.round(v * 255).toString(16).padStart(2, "0");
        return "#" + h(c.r) + h(c.g) + h(c.b);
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
    function surfaceUnder(item): color {
        const chain = [];
        for (let i = item.parent; i; i = i.parent)
            if (i.color !== undefined && i.color !== null && i.color.a !== undefined && i.visible && i.color.a > 0)
                chain.unshift(i.color);
        let c = item.Window.window?.color ?? Qt.rgba(0, 0, 0, 1);
        if (c.a < 1)
            c = probe.over(c, Qt.rgba(0, 0, 0, 1));
        for (const k of chain)
            c = probe.over(k, c);
        return c;
    }
    // the shared rings drawn for an item, once each, or for the control it edits for (a spin box's text)
    function ringsOf(item): var {
        for (let at = item, depth = 0; at && depth < 3; at = at.parent, depth++) {
            const test = i => String(i).startsWith("FocusRing") && i.control === at;
            const found = [...new Set(probe.walk(at.background ?? null, test, probe.walk(at, test, [])))];
            if (found.length > 0)
                return found;
        }
        return [];
    }
    // whether a control is drawn inside the window and not scrolled out of its page
    function onScreen(item): bool {
        const p = item.mapToItem(null, 0, 0);
        const w = item.Window.window;
        if (!w || p.y + item.height <= 0 || p.y >= w.height)
            return false;
        for (let at = item.parent; at; at = at.parent) {
            if (at.contentY === undefined || at.contentItem === undefined || !at.clip)
                continue;
            const q = item.mapToItem(at, 0, 0);
            if (q.y + item.height <= 0 || q.y >= at.height)
                return false;
        }
        return true;
    }
    // the controls a pointer can use: buttons, switches, fields, sliders, spin boxes, combo boxes, and mouse areas that
    // show a hand
    function pointerControls(root): var {
        return probe.walk(root, i => {
            if (!i.visible || i.width <= 0 || i.height <= 0 || i.opacity === 0)
                return false;
            // a control in a disabled row or button is out of reach for the pointer too
            for (let at = i; at; at = at.parent)
                if (at.enabled === false)
                    return false;
            const type = probe.typeOf(i);
            if (type === "QQuickMouseArea")
                return i.cursorShape === Qt.PointingHandCursor && i.acceptedButtons !== Qt.NoButton;
            if (i.cursorPosition !== undefined)
                return i.readOnly !== true;
            return i.focusPolicy !== undefined && (i.clicked !== undefined || i.moved !== undefined || i.valueModified !== undefined || i.activated !== undefined);
        }, []);
    }

    IpcHandler {
        target: "probe"

        function ready(): string {
            return String(Config.ready);
        }
        function open(page: string): void {
            probe.requestedPage = page;
            GlobalStates.settingsOpen = true;
            if (page.length > 0)
                probe.content()?.showPage(page);
        }
        function close(): void {
            GlobalStates.settingsOpen = false;
        }
        // the window, the page shown, the rail
        function state(): string {
            const c = probe.content();
            return `${GlobalStates.settingsOpen} ${c?.currentPage ?? -1} ${c ? c.pages[c.currentPage].name : "none"}`;
        }
        function focused(): string {
            return probe.describe(probe.focusItem());
        }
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
            return `rings=${rings.length} shown=${r.visible} colour=${probe.hex(ink)} want=${probe.hex(want)} surface=${probe.contrast(ink, probe.surfaceUnder(item)).toFixed(2)} seen=${probe.onScreen(item)}`;
        }
        // where the item with the keys is in the window: x y width height
        function rect(): string {
            const item = probe.focusItem();
            if (!item)
                return "none";
            const p = item.mapToItem(null, 0, 0);
            return `${Math.round(p.x)} ${Math.round(p.y)} ${Math.round(item.width)} ${Math.round(item.height)}`;
        }
        function resetTrail(): void {
            probe.trail = [];
        }
        function trail(): string {
            return probe.trail.map(i => probe.describe(i)).join(" | ");
        }
        // the page's Tab stops in the order Qt walks them
        function stops(): string {
            return probe.stops().map(i => probe.describe(i)).join(" | ");
        }
        function stopCount(): int {
            return probe.stops().length;
        }
        // "ok" when each stop starts below the one before it or on its row to its right; else the first pair that does not
        function order(): string {
            const s = probe.stops();
            for (let k = 1; k < s.length; k++) {
                const a = s[k - 1].mapToItem(null, 0, 0), b = s[k].mapToItem(null, 0, 0);
                const sameRow = b.y < a.y + s[k - 1].height && a.y < b.y + s[k].height;
                if (sameRow ? b.x <= a.x : b.y < a.y)
                    return `${probe.describe(s[k - 1])} @${Math.round(a.x)},${Math.round(a.y)} before ${probe.describe(s[k])} @${Math.round(b.x)},${Math.round(b.y)}`;
            }
            return "ok";
        }
        // the page's stops that wear no ring of their own
        function ringless(): string {
            return probe.stops().filter(i => probe.ringsOf(i).length === 0).map(i => probe.describe(i)).join(" | ");
        }
        // each stop given the keys as Tab gives them: the ones whose ring stays hidden
        function unringed(): string {
            const out = [];
            for (const stop of probe.stops()) {
                stop.forceActiveFocus(Qt.TabFocusReason);
                const rings = probe.ringsOf(stop);
                if (rings.length > 0 && !rings[0].visible)
                    out.push(probe.describe(stop));
            }
            return out.join(" | ");
        }
        // the pointer controls on the page that Tab never reaches: neither a stop, nor inside one, nor holding one
        function unreachable(): string {
            const s = probe.stops();
            const reached = i => s.some(stop => probe.inside(i, stop) || probe.inside(stop, i));
            return probe.pointerControls(probe.page()).filter(i => !reached(i)).map(i => probe.typeOf(i) + ":" + (probe.label(i) || i.objectName || "?")).join(" | ");
        }
        // a switch inside a ConfigSwitch that Tab may stop on
        function innerSwitchStops(): int {
            return probe.walk(probe.page(), i => probe.typeOf(i) === "StyledSwitch" && probe.within(i, "ConfigSwitch") && i.activeFocusOnTab, []).length;
        }
        // the keys on a stop of the page, as Tab would leave them (a setup step: the test then presses real keys)
        function focusStop(name: string): string {
            const stop = probe.stops().find(i => probe.describe(i) === name);
            stop?.forceActiveFocus(Qt.TabFocusReason);
            return probe.describe(probe.focusItem());
        }
        function checked(name: string): string {
            const stop = probe.stops().find(i => probe.describe(i) === name);
            return stop ? String(stop.checked) : "missing";
        }
        function expanded(): string {
            return String(probe.walk(probe.content(), i => probe.typeOf(i) === "NavigationRail", [])[0]?.expanded ?? "none");
        }
        // a value's last two characters, and whether it holds more than one line: the field's, then the config's
        function valueEnd(name: string): string {
            const field = probe.walk(probe.page(), i => i.cursorPosition !== undefined && probe.describe(i) === name, [])[0];
            const config = name.startsWith("field:User agent") ? Config.options.networking.userAgent
                : name === "field:System prompt" ? Config.options.ai.systemPrompt : null;
            const end = t => typeof t === "string" ? JSON.stringify(t.slice(-2)) + (t.includes("\n") ? " lines" : " line") : "none";
            return end(field?.text) + " " + end(config);
        }
        function endpoints(): int {
            return Config.options.ai.extraModels.length;
        }
        function rules(): int {
            return Config.options.ai.approvals.shellRules.length;
        }
        function light(json: string): void {
            MaterialThemeLoader.applyColors(json);
        }
    }
}
