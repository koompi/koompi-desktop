pragma ComponentBehavior: Bound

import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts

StyledPopup {
    id: root
    keyIndex: 3 // Super+Ctrl+3; the order is listed in Bar.qml
    property string formattedDate: Qt.locale().toString(DateTime.clock.date, "dddd, MMMM dd, yyyy")
    readonly property var pending: Todo.list.filter(item => !item.done)
    // five keep the card a glance; the rest are counted
    readonly property int listed: 5
    // a task's line starts under the label's text, past the row's glyph
    readonly property real indent: Appearance.font.pixelSize.large + Appearance.spacing.small

    ColumnLayout {
        anchors.centerIn: parent
        spacing: Appearance.spacing.small

        StyledPopupHeaderRow {
            icon: "calendar_month"
            label: root.formattedDate
        }

        StyledPopupValueRow {
            icon: "checklist"
            label: Translation.tr("To Do:")
            value: ""
        }

        StyledText {
            Layout.leftMargin: root.indent
            visible: root.pending.length === 0
            color: root.scheme.subtext
            text: Translation.tr("No pending tasks")
        }

        Repeater {
            model: root.pending.slice(0, root.listed)
            delegate: RowLayout {
                id: task
                required property var modelData
                required property int index
                Layout.leftMargin: root.indent
                // past two OSD widths a task wraps, as the island's peek elides past them
                Layout.maximumWidth: Appearance.sizes.osdWidth * 2
                spacing: Appearance.spacing.small

                StyledText {
                    Layout.alignment: Qt.AlignTop
                    color: root.scheme.subtext
                    font.features: ({ "tnum": 1 })
                    text: `${task.index + 1}.`
                }
                StyledText {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    color: root.scheme.fg
                    text: task.modelData.content
                }
            }
        }

        StyledText {
            Layout.leftMargin: root.indent
            visible: root.pending.length > root.listed
            color: root.scheme.subtext
            text: Translation.tr("... and %1 more").arg(root.pending.length - root.listed)
        }
    }
}
