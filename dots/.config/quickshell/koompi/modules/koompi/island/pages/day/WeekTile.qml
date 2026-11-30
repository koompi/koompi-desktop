import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import "calendar_layout.js" as CalendarLayout

DayTile {
    id: root

    readonly property date today: DateTime.clock.date
    readonly property int remaining: Todo.list.filter(t => !t.done).length
    readonly property var next: {
        const now = DateTime.clock.date;
        return GoogleCalendar.events.find(e => e.allDay ? CalendarLayout.sameDay(e.start, now) || e.start > now : e.start >= now) ?? null;
    }

    objectName: "day-tile-week"
    icon: "date_range"
    label: Translation.tr("This week")

    RowLayout {
        Layout.fillWidth: true
        spacing: 0

        Repeater {
            model: CalendarLayout.weekOf(root.today)

            delegate: ColumnLayout {
                id: day
                required property var modelData
                required property int index
                readonly property bool isToday: CalendarLayout.sameDay(day.modelData, root.today)
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    font.pixelSize: Appearance.font.pixelSize.smallest
                    color: Appearance.colors.colSubtext
                    text: Translation.tr(CalendarLayout.weekDays[day.index])
                }
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: Math.max(number.implicitWidth, number.implicitHeight) + Appearance.spacing.hairline
                    implicitHeight: implicitWidth
                    radius: Appearance.rounding.full
                    color: day.isToday ? Appearance.colors.colPrimary : "transparent"

                    StyledText {
                        id: number
                        anchors.centerIn: parent
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        font.weight: day.isToday ? Font.DemiBold : Font.Normal
                        color: day.isToday ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer0
                        text: day.modelData.getDate()
                    }
                }
            }
        }
    }

    StyledText {
        Layout.fillWidth: true
        elide: Text.ElideRight
        font.pixelSize: Appearance.font.pixelSize.smaller
        color: Appearance.colors.colOnLayer0
        text: root.remaining === 0 ? Translation.tr("Nothing left to do") : root.remaining === 1 ? Translation.tr("1 task left") : Translation.tr("%1 tasks left").arg(root.remaining)
    }
    StyledText {
        Layout.fillWidth: true
        visible: root.next !== null
        elide: Text.ElideRight
        font.pixelSize: Appearance.font.pixelSize.smaller
        color: Appearance.colors.colSubtext
        text: root.next ? `${root.next.start.toLocaleDateString(Qt.locale(), "ddd")} ${root.next.allDay ? "" : Qt.locale().toString(root.next.start, Config.options.time.format) + " "}${root.next.summary}` : ""
    }
}
