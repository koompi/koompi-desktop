import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import "calendar_layout.js" as CalendarLayout
import Quickshell
import qs.modules.koompi.island

ColumnLayout {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    property alias grid: monthGrid
    property date selected: new Date()
    property bool connecting: false
    readonly property date first: CalendarLayout.monthOf(root.selected, 0)
    readonly property bool thisMonth: root.first.getMonth() === DateTime.clock.date.getMonth() && root.first.getFullYear() === DateTime.clock.date.getFullYear()
    readonly property var events: GoogleCalendar.eventsOn(root.selected)
    // the day's open tasks sit under its events
    readonly property var tasks: Todo.list.filter(t => !t.done && (t.due ?? "").startsWith(Qt.formatDate(root.selected, "yyyy-MM-dd")))
    readonly property var lines: root.events.map(e => `${e.allDay ? Translation.tr("All day") : Qt.locale().toString(e.start, Config.options.time.format)}  ${e.summary}`)
        .concat(root.tasks.map(t => `☐ ${Todo.when(t)}  ${t.content}`))

    function reset(): void {
        root.selected = new Date();
        root.connecting = false;
    }

    function shift(months: int): void {
        root.selected = CalendarLayout.monthOf(root.selected, months);
    }

    spacing: Appearance.spacing.small

    RowLayout {
        Layout.fillWidth: true
        Layout.minimumHeight: prev.implicitHeight
        spacing: 0

        StyledText {
            Layout.fillWidth: true
            elide: Text.ElideRight
            font.family: Appearance.font.family.title
            font.variableAxes: Appearance.font.variableAxes.title
            font.pixelSize: Appearance.font.pixelSize.large
            color: root.scheme.fg
            text: root.first.toLocaleDateString(Qt.locale(), "MMMM yyyy")
        }
        IslandIconButton {
            visible: !root.thisMonth && !root.connecting
            symbol: "today"
            tip: Translation.tr("Back to today")
            onClicked: root.reset()
        }
        IslandIconButton {
            id: prev
            visible: !root.connecting
            symbol: "chevron_left"
            name: Translation.tr("Previous month")
            onClicked: root.shift(-1)
        }
        IslandIconButton {
            visible: !root.connecting
            symbol: "chevron_right"
            name: Translation.tr("Next month")
            onClicked: root.shift(1)
        }
    }

    MonthGrid {
        id: monthGrid
        Layout.alignment: Qt.AlignHCenter
        visible: !root.connecting
        first: root.first
        selected: root.selected
        onPicked: day => root.selected = day
    }

    RowLayout {
        Layout.fillWidth: true
        visible: !root.connecting
        spacing: Appearance.spacing.small

        StyledText {
            objectName: "day-calendar-none"
            Layout.fillWidth: true
            elide: Text.ElideRight
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: root.scheme.subtext
            text: !GoogleCalendar.connected && root.tasks.length === 0 ? Translation.tr("No calendar connected") : root.lines.length === 0 ? Translation.tr("Nothing on %1").arg(root.selected.toLocaleDateString(Qt.locale(), "ddd d MMM")) : root.selected.toLocaleDateString(Qt.locale(), "dddd d MMMM")
        }
        IslandPill {
            objectName: "day-calendar-connect"
            visible: !GoogleCalendar.connected
            label: Translation.tr("Connect")
            onClicked: root.connecting = true
        }
        IslandIconButton {
            visible: GoogleCalendar.connected
            symbol: "link"
            tip: Translation.tr("Calendar link")
            colIcon: root.scheme.subtext
            onClicked: root.connecting = true
        }
    }

    // a line with Khmer in it is the tallest a title can be, so every event row is that high
    StyledText {
        id: line
        visible: false
        color: root.scheme.fg
        font.pixelSize: Appearance.font.pixelSize.smaller
        text: "Ag ប្រជុំ"
    }

    StyledListView {
        id: eventList
        objectName: "day-calendar-events"
        Layout.fillWidth: true
        // two whole rows, kept on an empty day too, so picking a day does not resize the island
        Layout.preferredHeight: 2 * line.implicitHeight
        visible: !root.connecting
        clip: true
        spacing: 0
        snapMode: ListView.SnapToItem
        animateAppearance: false
        scrollAnimation: false
        model: root.lines

        delegate: StyledText {
            required property string modelData
            width: ListView.view.width
            height: line.implicitHeight
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: root.scheme.fg
            textFormat: Text.PlainText // an event's or a task's words as written
            text: modelData
        }

        IslandScrollTint {
            view: eventList
            value: root.scheme.subtext
        }
    }

    Loader {
        Layout.fillWidth: true
        Layout.fillHeight: true
        active: root.connecting
        visible: active
        sourceComponent: CalendarConnect {
            onDone: root.connecting = false
            Component.onCompleted: field.forceActiveFocus()
        }
    }

    Item {
        Layout.fillHeight: true
        visible: !root.connecting
    }
}
