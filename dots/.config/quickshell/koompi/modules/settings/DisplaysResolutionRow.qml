import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import "display-scale.js" as DisplayScale

// a short list: the display's own size, marked best, and the other sizes of its shape; the rate follows in the tool
ContentSubsection {
    id: row

    required property var page
    required property string monitorName
    required property var hyprInfo
    readonly property var choices: DisplayScale.resolutions(row.hyprInfo)
    readonly property string current: row.hyprInfo ? `${row.hyprInfo.width}x${row.hyprInfo.height}` : ""
    readonly property bool waiting: row.page.pending?.kind === "mode" && row.page.pending?.monitor === row.monitorName
    readonly property string shown: row.waiting ? row.page.pending.mode : row.current

    function pick(size) {
        if (!row.page.locked && size !== row.current)
            row.page.run(`${row.monitorName}/mode`, ["mode", row.monitorName, size]);
    }

    visible: row.choices.length > 1
    title: Translation.tr("Resolution")

    Repeater {
        model: row.choices
        delegate: RowLayout {
            id: line
            required property var modelData
            Layout.fillWidth: true
            spacing: 8
            StyledRadioButton {
                // the binding says which is running; a click asks the tool, it does not toggle
                checkable: false
                checked: line.modelData.size === row.shown
                description: line.modelData.size
                Accessible.name: line.modelData.best ? `${line.modelData.size}, ${Translation.tr("Best for this display")}` : line.modelData.size
                onClicked: row.pick(line.modelData.size)
            }
            StyledText {
                visible: line.modelData.best
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: Translation.tr("Best for this display")
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colSubtext
            }
        }
    }

    DisplaysKeepBar {
        page: row.page
        kinds: ["mode"]
        monitorName: row.monitorName
    }

    DisplaysRowError {
        page: row.page
        rows: [`${row.monitorName}/mode`]
    }
}
