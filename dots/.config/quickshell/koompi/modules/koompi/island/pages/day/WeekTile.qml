import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import "calendar_layout.js" as CalendarLayout
import Quickshell
import qs.modules.koompi.island

// the week's seven days at a size that reads, today marked as the month marks it, then today's first two items and
// what is left to do
DayTile {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    readonly property date today: DateTime.clock.date
    readonly property int remaining: Todo.list.filter(t => !t.done).length
    readonly property string day: Qt.formatDate(root.today, "yyyy-MM-dd")
    // today's events by their start, then the tasks due today: [{ when, what }]
    readonly property var items: GoogleCalendar.eventsOn(root.today).map(e => ({
                "when": e.allDay ? Translation.tr("All day") : Qt.locale().toString(e.start, Config.options.time.format),
                "what": e.summary
            })).concat(Todo.list.filter(t => !t.done && (t.due ?? "").startsWith(root.day)).map(t => ({
                    "when": Todo.when(t),
                    "what": t.content
                }))).slice(0, 2)
    // with nothing today, the next thing coming
    readonly property var next: {
        const now = DateTime.clock.date;
        return GoogleCalendar.events.find(e => e.allDay ? CalendarLayout.sameDay(e.start, now) || e.start > now : e.start >= now) ?? null;
    }
    // a circle a day: the number with air round it, as wide as seven fit in the tile
    readonly property real mark: Appearance.font.pixelSize.normal * 1.625

    objectName: "day-tile-week"
    icon: "date_range"
    label: Translation.tr("This week")

    RowLayout {
        Layout.fillWidth: true
        Layout.bottomMargin: Appearance.spacing.small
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
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: root.scheme.subtext
                    text: Translation.tr(CalendarLayout.weekDays[day.index])
                }
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: root.mark
                    implicitHeight: root.mark
                    radius: Appearance.rounding.full
                    color: day.isToday ? root.scheme.accent : "transparent"

                    StyledText {
                        anchors.centerIn: parent
                        font.family: Appearance.font.family.numbers
                        font.pixelSize: Appearance.font.pixelSize.small
                        font.weight: day.isToday ? Font.DemiBold : Font.Normal
                        color: day.isToday ? root.scheme.onAccent : root.scheme.fg
                        text: day.modelData.getDate()
                    }
                }
            }
        }
    }

    Repeater {
        model: root.items

        delegate: RowLayout {
            required property var modelData
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            StyledText {
                visible: text.length > 0
                font.family: Appearance.font.family.numbers
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: root.scheme.subtext
                text: modelData.when
            }
            StyledText {
                objectName: "day-week-item"
                Layout.fillWidth: true
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: root.scheme.fg
                textFormat: Text.PlainText // an event's or a task's words as written
                text: modelData.what
            }
        }
    }
    StyledText {
        Layout.fillWidth: true
        visible: root.items.length === 0 && root.next !== null
        elide: Text.ElideRight
        font.pixelSize: Appearance.font.pixelSize.smaller
        color: root.scheme.fg
        text: root.next ? `${root.next.start.toLocaleDateString(Qt.locale(), "ddd")} ${root.next.allDay ? "" : Qt.locale().toString(root.next.start, Config.options.time.format) + " "}${root.next.summary}` : ""
    }
    StyledText {
        Layout.fillWidth: true
        elide: Text.ElideRight
        font.pixelSize: Appearance.font.pixelSize.smaller
        color: root.scheme.subtext
        text: root.remaining === 0 ? Translation.tr("Nothing left to do") : root.remaining === 1 ? Translation.tr("1 task left") : Translation.tr("%1 tasks left").arg(root.remaining)
    }
}
