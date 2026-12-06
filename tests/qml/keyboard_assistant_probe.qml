//@ pragma UseQApplication
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.services
import qs.modules.common
import qs.modules.koompi.intelligence

// tests/test_keyboard_assistant.sh drives the real assistant window with real keys and asks this where they went: the
// name of the item with the keys, its ring, the composer's text, the transcript's current message, a code block's
// Copy, an approval card waiting for a decision.
ShellRoot {
    id: root
    Intelligence {
        id: intelligence
    }

    property var pendingMessage: null

    function walk(item, out) {
        if (!item)
            return out;
        out.push(item);
        for (const child of item.children ?? [])
            root.walk(child, out);
        return out;
    }
    function items() {
        return root.walk(intelligence.window?.contentItem, []);
    }
    function typeOf(item) {
        return String(item).split(/_QML|\(/)[0];
    }
    function within(item, type) {
        for (let at = item; at; at = at.parent)
            if (root.typeOf(at) === type)
                return true;
        return false;
    }
    function shown(type) {
        return root.items().filter(i => root.typeOf(i) === type && i.visible && i.height > 0);
    }
    function listView() {
        return root.items().find(i => root.typeOf(i) === "StyledListView" && root.within(i, "ChatTranscript")) ?? null;
    }
    function focusItem() {
        return intelligence.window?.contentItem?.Window.window?.activeFocusItem ?? null;
    }
    // a name for an item that reads the same on the base and on the branch
    function describe(item) {
        if (!item)
            return "none";
        const glyph = item.contentItem?.text ?? "";
        if (root.within(item, "ChatComposer")) {
            if (root.typeOf(item) === "StyledTextArea")
                return "composer";
            if (glyph === "attach_file")
                return "attach";
            if (glyph === "arrow_upward" || glyph === "stop")
                return "send";
        }
        if (root.typeOf(item) === "ScrollToBottomButton")
            return "scrollToBottom";
        if (item.objectName === "railPane")
            return "rail:" + item.label;
        if (item.objectName === "starter")
            return "starter";
        if (item.objectName)
            return item.objectName;
        if (root.typeOf(item) === "AiMessage")
            return "message:" + item.messageIndex;
        if (root.typeOf(item) === "StyledListView" && root.within(item, "ChatTranscript"))
            return "transcript";
        if (item.accessibleName)
            return item.accessibleName;
        if (item.buttonText)
            return item.buttonText;
        if (root.typeOf(item) === "TextArea")
            return root.within(item, "MessageCodeBlock") ? "code-text" : "answer-text";
        return root.typeOf(item);
    }
    function lum(c) {
        const f = v => v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
        return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
    }
    function contrast(a, b) {
        const x = root.lum(a), y = root.lum(b);
        return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05);
    }
    function over(top, under) {
        const a = top.a;
        return Qt.rgba(top.r * a + under.r * (1 - a), top.g * a + under.g * (1 - a), top.b * a + under.b * (1 - a), 1);
    }
    // what is drawn under an item: every coloured ancestor laid over the one below it, on black for the scrim
    function surfaceUnder(item) {
        const chain = [];
        for (let i = item.parent; i; i = i.parent)
            if (i.color !== undefined && i.color !== null && i.color.a !== undefined && i.visible && i.color.a > 0 && i.objectName !== "intelligenceScrim")
                chain.unshift(i.color);
        let c = Qt.rgba(0, 0, 0, 1);
        for (const k of chain)
            c = root.over(k, c);
        return c;
    }
    function hex(c) {
        const h = v => Math.round(v * 255).toString(16).padStart(2, "0");
        return "#" + h(c.r) + h(c.g) + h(c.b);
    }
    function ringsOf(item) {
        const test = i => String(i).startsWith("FocusRing") && i.control === item;
        const out = root.walk(item, []).filter(test);
        // a message's ring sits beside its words, not under them; a control's background holds its own
        for (const i of root.walk(item.parent, []))
            if (test(i) && !out.includes(i))
                out.push(i);
        return out;
    }
    function messageAt(index) {
        return root.items().find(i => root.typeOf(i) === "AiMessage" && i.messageIndex === index && i.visible) ?? null;
    }
    function codeArea() {
        return root.items().find(i => root.typeOf(i) === "TextArea" && root.within(i, "MessageCodeBlock") && i.visible && i.height > 0) ?? null;
    }
    function answerArea() {
        return root.items().find(i => root.typeOf(i) === "TextArea" && root.within(i, "MessageTextBlock") && i.visible && i.height > 0 && i.text.length > 0) ?? null;
    }

    IpcHandler {
        target: "probe"
        function ready(): string {
            return Config.ready + " " + (Ai.models["fixture-llm"] !== undefined);
        }
        function pick(): string {
            Ai.setModel("fixture-llm", false, true);
            return Ai.currentModelId;
        }
        function focused(): string {
            return root.describe(root.focusItem());
        }
        // the focused item's ring: shown, its colour and the colour it should be (the card's text), its contrast with
        // what is under the item
        function ring(): string {
            const item = root.focusItem();
            if (!item)
                return "none";
            const rings = root.ringsOf(item);
            if (rings.length === 0)
                return "rings=0";
            const r = rings[0];
            const want = Appearance.colors.colOnLayer0;
            const ink = r.visible ? r.border.color : want;
            const surface = root.surfaceUnder(item);
            return `rings=${rings.length} shown=${r.visible} colour=${root.hex(ink)} want=${root.hex(want)} surface=${root.contrast(ink, surface).toFixed(2)}`;
        }
        // where the item with the keys is in the window: x y width height
        function rect(): string {
            const item = root.focusItem();
            if (!item)
                return "none";
            const p = item.mapToItem(null, 0, 0);
            return `${Math.round(p.x)} ${Math.round(p.y)} ${Math.round(item.width)} ${Math.round(item.height)}`;
        }
        function composerText(): string {
            const field = root.items().find(i => root.typeOf(i) === "StyledTextArea" && root.within(i, "ChatComposer"));
            return JSON.stringify(field?.text ?? null);
        }
        function state(): string {
            return GlobalStates.intelligenceOpen + " " + IntelligenceContext.currentPane;
        }
        function messages(): int {
            return root.listView()?.count ?? -1;
        }
        // the transcript's current message, and whether it is on screen
        function current(): string {
            const list = root.listView();
            const item = list?.currentItem;
            if (!item)
                return "none";
            const top = list.contentY, bottom = top + list.height;
            return `${list.currentIndex} shown=${item.y < bottom && item.y + item.height > top}`;
        }
        // a code block's Copy, lit for a moment after it copies
        function copied(): string {
            const button = root.items().find(i => i.accessibleName === "Copy code" && i.visible);
            return button ? String(button.activated) : "missing";
        }
        // a click into a code block or an answer's words leaves the keys there
        function focusCode(): string {
            const area = root.codeArea();
            area?.forceActiveFocus(Qt.MouseFocusReason);
            return root.describe(root.focusItem());
        }
        function codeText(): string {
            return JSON.stringify(root.codeArea()?.text ?? null);
        }
        function focusAnswer(): string {
            const area = root.answerArea();
            area?.forceActiveFocus(Qt.MouseFocusReason);
            return root.describe(root.focusItem());
        }
        function answerText(): string {
            return JSON.stringify(root.answerArea()?.text ?? null);
        }
        // what ToolRunner.askFirst leaves on a message that waits for a decision
        function pend(): string {
            Ai.addMessage("Checking the load.\n\n**Run a command**\n\n```command\nuptime\n```", "assistant");
            const ids = Ai.messageIDs;
            root.pendingMessage = Ai.messageByID[ids[ids.length - 1]];
            root.pendingMessage.functionCall = { "name": "run_shell_command", "args": { "command": "uptime" }, "id": "probe-call", "summary": "uptime" };
            root.pendingMessage.functionPending = true;
            return String(root.pendingMessage.functionPending);
        }
        function pending(): string {
            return String(root.pendingMessage?.functionPending ?? "none");
        }
        // where the message waiting for a decision sits in the transcript
        function pendingIndex(): int {
            const m = root.items().find(i => root.typeOf(i) === "AiMessage" && i.messageData === root.pendingMessage);
            return m ? m.messageIndex : -1;
        }
        // long answers, so the conversation is taller than the window
        function fill(n: int): int {
            const text = Array.from({ "length": 30 }, (_, i) => `Line ${i + 1} of a long answer.`).join("\n\n");
            for (let k = 0; k < n; k++)
                Ai.addMessage(text, "assistant");
            return root.listView()?.count ?? -1;
        }
        // whether the conversation shows its end, and whether Scroll to Bottom is wanted
        function atEnd(): string {
            const button = root.items().find(i => root.typeOf(i) === "ScrollToBottomButton");
            return `${root.listView()?.atYEnd} ${button?.wanted}`;
        }
        // the model picker: shown, the row its highlight is on (one past the models: Add a provider), how many models
        function picker(): string {
            const p = root.items().find(i => root.typeOf(i) === "ModelPicker");
            return p ? `${p.visible} ${p.selectedIndex} ${p.rowCount}` : "missing";
        }
        // the theme's light palette, applied as the shell applies its colours
        function light(json: string): void {
            MaterialThemeLoader.applyColors(json);
        }
    }
}
