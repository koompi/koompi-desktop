pragma ComponentBehavior: Bound

import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

// A tool the turn called, said in plain words. The raw call opens under it on a
// click, Space or Return, and stays closed until then.
ColumnLayout {
    id: root
    property var call: ({})
    // the message's own text: a call it already shows in a fence is not said twice
    property string shownText: ""
    property bool open: false
    property real progress: root.open ? 1 : 0

    readonly property string name: root.call?.name ?? ""
    readonly property string rawArguments: {
        const args = root.call?.arguments;
        if (args === undefined || args === null) return "";
        return typeof args === "string" ? args : JSON.stringify(args);
    }
    readonly property var args: {
        const args = root.call?.arguments;
        if (args !== null && typeof args === "object") return args;
        try {
            const parsed = JSON.parse(root.rawArguments);
            return parsed !== null && typeof parsed === "object" ? parsed : ({});
        } catch (e) {
            return ({});
        }
    }
    readonly property string sentence: root.say(root.name, root.args)

    spacing: 0

    Behavior on progress {
        animation: Appearance.animation.elementResize.numberAnimation.createObject(this)
    }

    function readable(name) {
        if (name === "browser") return Translation.tr("the browser");
        if (name === "desktop") return Translation.tr("the desktop");
        return name.replace(/_/g, " ");
    }

    function say(name, a) {
        // what ToolRunner writes into its approval fence for the three tools that ask first
        const fenced = String({ "ask_agent": a.task, "run_shell_command": a.command,
            "set_shell_config": a.key === undefined ? "" : `${a.key} = ${a.value}` }[name] ?? "").trim();
        const shown = fenced.length > 0 && root.shownText.includes(fenced);
        // the message above already says what was done and shows the value: the line only opens the call
        if (shown) return Translation.tr("Details");
        const value = String({ "set_owner_name": a.name, "remember": a.text, "recall": a.query, "search_web": a.query,
            "fetch_url": a.url, "get_shell_config": a.section }[name] ?? fenced).replace(/\s+/g, " ").trim();
        switch (name) {
        case "switch_to_search_mode": return Translation.tr("Switched to web search");
        case "get_shell_config": return value ? Translation.tr("Read the %1 settings").arg(value) : Translation.tr("Read the settings");
        }
        if (value.length === 0) return Translation.tr("Used %1").arg(root.readable(name));
        switch (name) {
        case "set_owner_name": return Translation.tr("Saved your name: %1").arg(value);
        case "remember": return Translation.tr("Remembered: %1").arg(value);
        case "recall": return Translation.tr("Looked in memory for: %1").arg(value);
        case "search_web": return Translation.tr("Searched the web for: %1").arg(value);
        case "fetch_url": return Translation.tr("Read the page: %1").arg(value);
        case "ask_agent": return Translation.tr("Asked the agent: %1").arg(value);
        case "run_shell_command": return Translation.tr("Ran a command: %1").arg(value);
        case "set_shell_config": return Translation.tr("Changed a setting: %1").arg(value);
        default: return Translation.tr("Used %1").arg(root.readable(name));
        }
    }

    RippleButton {
        id: button
        objectName: "callButton"
        Layout.fillWidth: true
        implicitHeight: row.implicitHeight + 4
        buttonRadius: Appearance.rounding.small
        colBackgroundHover: Appearance.colors.colLayer1Hover
        colRipple: Appearance.colors.colLayer1Active
        focusPolicy: Qt.StrongFocus
        activeFocusOnTab: true

        Accessible.role: Accessible.Button
        Accessible.name: root.sentence
        Accessible.description: root.open ? Translation.tr("Hide the call") : Translation.tr("Show the call")

        onClicked: root.open = !root.open
        Keys.onReturnPressed: event => {
            root.open = !root.open;
            event.accepted = true;
        }
        Keys.onEnterPressed: event => {
            root.open = !root.open;
            event.accepted = true;
        }

        Rectangle { // focus ring, so the keyboard sees what the mouse sees
            anchors.fill: parent
            radius: Appearance.rounding.small
            color: "transparent"
            border.width: button.activeFocus ? 2 : 0
            border.color: Appearance.colors.colPrimary
        }

        contentItem: RowLayout {
            id: row
            spacing: 5

            MaterialSymbol {
                Layout.alignment: Qt.AlignTop
                text: "arrow_outward"
                iconSize: Appearance.font.pixelSize.smallie
                color: Appearance.colors.colOnSurfaceVariant
            }

            StyledText {
                Layout.alignment: Qt.AlignTop
                text: root.sentence
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colOnSurfaceVariant
            }

            MaterialSymbol {
                objectName: "callChevron"
                Layout.alignment: Qt.AlignTop
                text: "keyboard_arrow_down"
                iconSize: Appearance.font.pixelSize.normal
                color: Appearance.colors.colOnSurfaceVariant
                rotation: 180 * root.progress
            }

            Item { // the chevron sits by the words it opens, not across the column
                Layout.fillWidth: true
            }
        }
    }

    Item { // the raw call, opened on demand
        objectName: "callBody"
        Layout.fillWidth: true
        implicitHeight: (detail.implicitHeight + 8) * root.progress
        visible: root.progress > 0
        opacity: root.progress
        clip: true

        StyledText {
            id: detail
            objectName: "callDetail"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: 4
            anchors.leftMargin: 4
            text: `${root.name} ${root.rawArguments}`.trim()
            wrapMode: Text.WrapAnywhere
            font.family: Appearance.font.family.monospace
            font.pixelSize: Appearance.font.pixelSize.smallest
            color: Appearance.colors.colOnSurfaceVariant
        }
    }
}
