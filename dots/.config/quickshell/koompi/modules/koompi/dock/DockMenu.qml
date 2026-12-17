import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.koompi.bar

// A dock icon's menu, above it: the global menu's rows on a card of the dock's own glass, its hairline and corner
// (bar/GlobalMenuPopup.qml, a submenu's card). New Window, then Keep in Dock or Remove from Dock.
Item {
    id: root

    required property var scheme
    property color fill: "transparent"
    // the row it is for, null while it is shut
    property var row: null
    property int highlight: -1
    // where its top left is on the screen, for its glass
    property point glassAt: Qt.point(0, 0)
    readonly property bool shown: root.row !== null && root.entries.length > 0
    readonly property var entries: {
        const row = root.row;
        if (!row?.entry)
            return [];
        return [
            {
                "id": "new",
                "label": Translation.tr("New Window"),
                "enabled": true
            },
            {
                "sep": true
            },
            {
                "id": row.kept ? "remove" : "keep",
                "label": row.kept ? Translation.tr("Remove from Dock") : Translation.tr("Keep in Dock"),
                "enabled": true
            }
        ];
    }
    // GlobalMenuEntry asks its menu whether an entry opens a submenu
    readonly property QtObject menu: QtObject {
        function hasChildrenFor(entry: var): bool {
            return false;
        }
    }

    signal chosen(string id)

    visible: root.shown
    implicitWidth: Math.ceil(Math.max(152, column.implicitWidth + 2 * Appearance.spacing.small))
    implicitHeight: Math.ceil(column.implicitHeight + 2 * Appearance.spacing.small)

    function step(by: int): void {
        const count = root.entries.length;
        let i = root.highlight;
        for (let n = 0; n < count; n++) {
            i = (i + by + count) % count;
            if (!root.entries[i].sep) {
                root.highlight = i;
                return;
            }
        }
    }

    function take(): void {
        const entry = root.entries[root.highlight];
        if (entry && !entry.sep)
            root.chosen(entry.id);
    }

    onRowChanged: root.highlight = -1

    BarGlassCard {
        anchors.fill: parent
        radius: Appearance.rounding.normal
        color: root.fill
        border.color: root.scheme.separator
        at: root.glassAt
    }

    ColumnLayout {
        id: column
        x: Appearance.spacing.small
        y: Appearance.spacing.small
        width: root.width - 2 * Appearance.spacing.small
        spacing: 0

        Repeater {
            model: root.entries

            delegate: GlobalMenuEntry {
                required property var modelData
                required property int index

                entry: modelData
                menu: root.menu
                scheme: root.scheme
                Layout.fillWidth: true
                keyHighlighted: root.highlight === index
                onEntered: root.highlight = index
                onTriggered: root.chosen(modelData.id)
            }
        }
    }
}
