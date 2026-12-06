
    // tests/test_keyboard_settings_choices.sh appends this inside the ShellRoot of keyboard_settings_probe.qml. It reads
    // Settings' rows of choices, the marks a text value wears when it has the keys, the language list's highlight, a
    // slider's step, the page's scroll, and the address bar's two buttons in a window of their own.
    property bool addressShown: false
    property int addressNavigations: 0
    property string addressLast: ""

    FloatingWindow {
        title: "kt-address"
        visible: probe.addressShown
        implicitWidth: 640
        implicitHeight: 120
        color: Appearance.m3colors.m3background

        AddressBar {
            id: addressBar
            anchors.centerIn: parent
            width: 560
            directory: "/tmp/kt/one/two"
            onNavigateToDirectory: path => {
                probe.addressNavigations++;
                probe.addressLast = path;
            }
        }
    }

    // the page's rows of choices that show, each named by the subsection or section it sits in, "#2" on a repeat
    function selectionRows(): var {
        return probe.walk(probe.page(), i => probe.typeOf(i) === "ConfigSelectionArray" && i.visible && i.width > 0, []);
    }
    function rowChoices(row): var {
        return row.children.filter(c => probe.typeOf(c) === "SelectionGroupButton");
    }
    function rowNames(): var {
        const seen = {};
        return probe.selectionRows().map(row => {
            let title = "";
            for (let at = row.parent; at && !title; at = at.parent)
                title = typeof at.title === "string" ? at.title : "";
            seen[title] = (seen[title] ?? 0) + 1;
            return seen[title] > 1 ? `${title}#${seen[title]}` : title;
        });
    }
    function rowByName(name): Item {
        return probe.selectionRows()[probe.rowNames().indexOf(name)] ?? null;
    }
    // the text values that show: MaterialTextField and MaterialTextArea
    function textValues(): var {
        return probe.walk(probe.page(), i => /^MaterialText(Field|Area)/.test(String(i)) && i.visible && i.enabled && i.width > 0, []);
    }
    function caretOf(field): Item {
        return probe.walk(field, i => String(i).startsWith("CursorDelegate"), [])[0] ?? null;
    }
    function comboBox(): Item {
        return probe.walk(probe.page(), i => probe.typeOf(i) === "StyledComboBox" && i.visible, [])[0] ?? null;
    }
    function rgba(c): string {
        return c ? probe.hex(c) + Math.round(c.a * 255).toString(16).padStart(2, "0") : "none";
    }

    IpcHandler {
        target: "rows"

        function names(): string {
            return JSON.stringify(probe.rowNames());
        }
        // a row: its choices, the selected one, the one with the keys, which of them Tab stops on, the line each of the
        // two is on and how many lines the row takes
        function state(name: string): string {
            const row = probe.rowByName(name);
            if (!row)
                return "missing";
            const choices = probe.rowChoices(row);
            const stops = probe.stops();
            const selected = choices.findIndex(c => c.toggled);
            const focus = choices.findIndex(c => c.activeFocus);
            const lineOf = k => k >= 0 ? [...new Set(choices.map(c => Math.round(c.y)))].sort((a, b) => a - b).indexOf(Math.round(choices[k].y)) : -1;
            return JSON.stringify({
                "n": choices.length,
                "selected": selected,
                "focus": focus,
                "stops": choices.map((c, k) => stops.includes(c) ? k : -1).filter(k => k >= 0),
                "selectedLine": lineOf(selected),
                "focusLine": lineOf(focus),
                "lines": new Set(choices.map(c => Math.round(c.y))).size
            });
        }
        // the keys on the page's stop before the row, as Tab would leave them, or on the list when the row is first
        function focusBefore(name: string): string {
            const row = probe.rowByName(name);
            const first = row ? probe.rowChoices(row).find(c => c.activeFocusOnTab) : null;
            const stops = probe.stops();
            const at = stops.indexOf(first);
            if (at > 0)
                stops[at - 1].forceActiveFocus(Qt.TabFocusReason);
            else if (at === 0)
                probe.walk(probe.content(), i => probe.typeOf(i) === "SettingsKeys", [])[0]?.focusList();
            return probe.describe(probe.focusItem());
        }

        function fieldCount(): int {
            return probe.textValues().length;
        }
        // the keys on the k-th text value, by Tab or by the pointer, from the list: a value that has them already keeps
        // the reason it got them by
        function focusField(k: int, how: string): string {
            const field = probe.textValues()[k];
            probe.walk(probe.content(), i => probe.typeOf(i) === "SettingsKeys", [])[0]?.focusList();
            field?.forceActiveFocus(how === "pointer" ? Qt.MouseFocusReason : Qt.TabFocusReason);
            return probe.describe(probe.focusItem());
        }
        // what the k-th text value shows: its rings that show and their colour, the edge (a field's outline while
        // focused, a text area's underline), the caret, against the accent
        function field(k: int): string {
            const field = probe.textValues()[k];
            if (!field)
                return "missing";
            const rings = probe.ringsOf(field);
            const shown = rings.filter(r => r.visible);
            const want = rings[0] ? ((rings[0].scheme ?? rings[0].QsWindow.window?.scheme)?.fg ?? Appearance.colors.colOnLayer0) : null;
            const area = /^MaterialTextArea/.test(String(field));
            const underline = area ? field.background.children.find(c => c.height === 1 && !String(c).startsWith("FocusRing")) : null;
            // Qt's container reads its focused outline back as its resting one, so the focused one is read where it is
            // set: a Binding the field gives it, else the style's, the accent
            const bound = area ? null : (field.resources ?? []).find(o => o.property === "focusedOutlineColor");
            return JSON.stringify({
                "name": probe.describe(field),
                "focused": field.activeFocus,
                "rings": rings.length,
                "shown": shown.length,
                "ring": shown[0] ? probe.hex(shown[0].border.color) : null,
                "want": want ? probe.hex(want) : null,
                "edge": area ? probe.rgba(underline?.color) : probe.rgba(bound ? bound.value : field.Material.accentColor),
                "rest": area ? null : probe.rgba(field.background.outlineColor),
                "caret": probe.caretOf(field) ? probe.hex(probe.caretOf(field).color) : null,
                "accent": probe.hex(field.scheme?.accent ?? Appearance.m3colors.m3primary)
            });
        }

        function focusCombo(): string {
            probe.comboBox()?.forceActiveFocus(Qt.TabFocusReason);
            return probe.describe(probe.focusItem());
        }
        // the language list: open or not, the current and the highlighted row, each row's plate, and the plate a lit
        // row wears
        function combo(): string {
            const box = probe.comboBox();
            if (!box)
                return "missing";
            const list = box.popup.contentItem;
            const rows = (list?.contentItem?.children ?? []).filter(c => c.index !== undefined && c.color !== undefined && c.visible);
            return JSON.stringify({
                "open": box.popup.visible,
                "current": box.currentIndex,
                "highlighted": box.highlightedIndex,
                "plates": rows.map(r => ({ "i": r.index, "plate": probe.rgba(r.color) })),
                "lit": probe.rgba(Appearance.colors.colLayer3Hover),
                "litCurrent": probe.rgba(Appearance.colors.colSecondaryContainerHover)
            });
        }

        function slider(name: string): string {
            const slider = probe.stops().find(i => probe.describe(i) === name);
            return slider ? String(Math.round(slider.value * 100) / 100) : "missing";
        }
        function scroll(): string {
            const page = probe.page();
            return JSON.stringify({ "y": Math.round(page?.contentY ?? -1), "most": Math.round((page?.contentHeight ?? 0) - (page?.height ?? 0)) });
        }

        function showAddress(): void {
            probe.addressShown = true;
        }
        function hideAddress(): void {
            probe.addressShown = false;
        }
        // the keys on one of the address bar's buttons, by its glyph
        function focusAddress(glyph: string): string {
            const button = probe.walk(addressBar, i => i.contentItem?.text === glyph && i.clicked !== undefined, [])[0];
            button?.forceActiveFocus(Qt.TabFocusReason);
            return button ? `${button.activeFocus} rings=${probe.ringsOf(button).filter(r => r.visible).length}` : "missing";
        }
        function address(): string {
            return `${probe.addressNavigations} ${probe.addressLast || "-"} ${addressBar.showBreadcrumb}`;
        }
    }
}
