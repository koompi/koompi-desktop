pragma ComponentBehavior: Bound

import QtQuick
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import qs.modules.koompi.island

// three lines in sight, the current one lit in the middle; the list slides with elementMove, so reduce motion swaps it
Item {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    property var lines: []
    property int index: -1
    property bool seekable: false
    readonly property Item current: {
        repeater.count;
        return root.index >= 0 ? repeater.itemAt(root.index) : null;
    }
    // before the first line an empty slot stands in for it, so the first line waits underneath
    readonly property real middle: root.current ? root.current.y + root.current.height / 2 : -list.spacing - litMetrics.lineSpacing / 2
    readonly property real target: Math.round(root.height / 2 - root.middle)
    readonly property alias offset: list.y
    // three lines, each wrapped to two at most
    readonly property real fullHeight: Math.ceil(2 * litMetrics.lineSpacing + 4 * dimMetrics.lineSpacing + 2 * list.spacing)

    signal seek(int ms)

    objectName: "lyrics-lines"
    clip: true
    implicitHeight: root.fullHeight

    FontMetrics {
        id: litMetrics
        font.family: Appearance.font.family.title
        font.pixelSize: Appearance.font.pixelSize.large
    }
    FontMetrics {
        id: dimMetrics
        font.family: Appearance.font.family.main
        font.pixelSize: Appearance.font.pixelSize.small
    }

    Column {
        id: list
        width: root.width
        spacing: Appearance.spacing.small
        y: root.target
        Behavior on y {
            animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
        }

        Repeater {
            id: repeater
            model: root.lines

            delegate: StyledText {
                id: line
                required property var modelData
                required property int index
                readonly property bool lit: line.index === root.index
                readonly property bool near: Math.abs(line.index - root.index) <= 1
                readonly property bool timed: typeof line.modelData.t_ms === "number"

                function pick(): void {
                    if (root.seekable && line.timed)
                        root.seek(line.modelData.t_ms);
                }

                objectName: "lyrics-line"
                width: list.width
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                maximumLineCount: 2
                elide: Text.ElideRight
                font.family: line.lit ? Appearance.font.family.title : Appearance.font.family.main
                font.variableAxes: line.lit ? Appearance.font.variableAxes.title : Appearance.font.variableAxes.main
                font.pixelSize: line.lit ? Appearance.font.pixelSize.large : Appearance.font.pixelSize.small
                color: line.lit ? root.scheme.fg : root.scheme.subtext
                // a timed rest has no words; a note keeps its place in the list
                text: line.modelData.text || "♪"
                opacity: line.near ? 1 : 0
                Behavior on opacity {
                    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: root.seekable && line.near && line.timed
                    cursorShape: Qt.PointingHandCursor
                    onClicked: line.pick()
                }
            }
        }
    }
}
