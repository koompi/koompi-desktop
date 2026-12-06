    // tests/test_keyboard_welcome.sh appends this to a copy of welcome.qml, inside its window, so the real first-run
    // window answers where the keys went: the item with them, its ring, the trail Tab leaves, the locale value
    QtObject {
        id: probeHelp
        property var trail: []
        function name(item): string {
            if (!item)
                return "none";
            if (item === localeInput)
                return "locale";
            if (item === generateTranslationBtn)
                return "generate";
            if (item === showNextTimeSwitch)
                return "showNextTime";
            for (let at = item, depth = 0; at && depth < 4; at = at.parent, depth++) {
                for (const v of [at.buttonText, at.mainText, at.placeholderText, typeof at.text === "string" ? at.text : "", at.title])
                    if (typeof v === "string" && /[A-Za-z]/.test(v))
                        return v.replace(/\s+/g, " ").slice(0, 40);
            }
            return String(item).split(/_QML|\(/)[0];
        }
        function rings(item): var {
            const out = [];
            const look = at => {
                if (String(at).startsWith("FocusRing") && at.control === item && !out.includes(at))
                    out.push(at);
                for (const child of at.children ?? [])
                    look(child);
            };
            for (let at = item, depth = 0; at && depth < 3; at = at.parent, depth++)
                look(at);
            return out;
        }
    }
    Connections {
        target: root
        function onActiveFocusItemChanged() {
            probeHelp.trail.push(probeHelp.name(root.activeFocusItem));
        }
    }
    IpcHandler {
        target: "probe"
        function ready(): string {
            return String(Config.ready && root.visible);
        }
        function focused(): string {
            return probeHelp.name(root.activeFocusItem);
        }
        // the focused item's ring: whether one shows, and its colour against the theme's text colour
        function ring(): string {
            const item = root.activeFocusItem;
            if (!item)
                return "none";
            const rings = probeHelp.rings(item);
            if (rings.length === 0)
                return "rings=0";
            const r = rings[0];
            return `rings=${rings.length} shown=${r.visible} colour=${r.border.color} want=${Appearance.colors.colOnLayer0}`;
        }
        function resetTrail(): void {
            probeHelp.trail = [];
        }
        function trail(): string {
            return probeHelp.trail.join(" | ");
        }
        function locale(): string {
            return JSON.stringify(localeInput.text);
        }
        function language(): string {
            return Config.options.language.ui;
        }
        function generating(): string {
            return String(translationProc.running);
        }
        function shown(): string {
            return String(root.visible);
        }
    }
}
