pragma ComponentBehavior: Bound

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import Quickshell

// The emoji scope (Super+.): the emoji as a grid that fills the column, eight to a row, the one under the keys or the
// pointer on the plate and its name in a quiet line under the grid. Arrows move, Enter copies it and the column goes.
Item {
    id: root

    required property var scheme
    // takes LauncherSearch's results while true
    property bool live: false
    readonly property int columns: 8
    readonly property var currentEntry: emojiModel.values[grid.currentIndex] ?? null
    readonly property int currentIndex: grid.currentIndex
    readonly property int rowCount: emojiModel.values.length
    // the keys moved the current cell: it wears the ring; the pointer moves only the plate
    property bool keyed: true

    signal ran(bool keepOpen)

    function take(): void {
        emojiModel.values = LauncherSearch.results ?? [];
        grid.currentIndex = 0;
        grid.positionViewAtBeginning();
        root.keyed = true;
    }
    onLiveChanged: if (root.live) root.take()
    Connections {
        target: LauncherSearch
        enabled: root.live
        function onResultsChanged() {
            root.take();
        }
    }

    // by one along a row, by a row up and down
    function move(by: int): void {
        if (root.rowCount === 0)
            return;
        root.keyed = true;
        grid.currentIndex = Math.max(0, Math.min(root.rowCount - 1, grid.currentIndex + by));
        grid.positionViewAtIndex(grid.currentIndex, GridView.Contain);
    }

    function run(index: int): void {
        const row = emojiModel.values[index];
        if (!row)
            return;
        root.ran(row.keepOpen);
        row.execute();
    }

    FontMetrics {
        id: nameMetrics
        font.family: Appearance.font.family.main
        font.pixelSize: Appearance.font.pixelSize.smaller
    }

    GridView {
        id: grid
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            bottom: nameLine.top
        }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        keyNavigationEnabled: false
        highlightFollowsCurrentItem: false
        cellWidth: Math.floor(width / root.columns)
        cellHeight: grid.cellWidth

        model: ScriptModel {
            id: emojiModel
            objectProp: "key"
        }

        delegate: Item {
            id: cell
            required property var modelData
            required property int index
            readonly property bool current: cell.index === grid.currentIndex
            width: grid.cellWidth
            height: grid.cellHeight

            Rectangle {
                id: plate
                anchors.fill: parent
                anchors.margins: 2
                radius: Appearance.rounding.small
                color: root.scheme.elementActive
                opacity: cell.current ? 1 : 0
            }
            Rectangle {
                objectName: "launchpadRing"
                anchors.fill: plate
                radius: plate.radius
                visible: cell.current && root.keyed
                color: "transparent"
                border.width: 2
                border.color: root.scheme.fg
            }
            StyledText {
                anchors.centerIn: parent
                text: cell.modelData.iconName
                font.pixelSize: Appearance.font.pixelSize.hugeass
                color: root.scheme.fg
            }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: {
                    root.keyed = false;
                    grid.currentIndex = cell.index;
                }
                onClicked: root.run(cell.index)
            }
        }
    }

    StyledText {
        id: nameLine
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        height: Math.ceil(nameMetrics.height * 1.3) + Appearance.spacing.normal
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: root.currentEntry?.name ?? ""
        color: root.scheme.subtext
        font.pixelSize: Appearance.font.pixelSize.smaller
    }
}
