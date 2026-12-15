import QtQuick
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import "calendar_layout.js" as CalendarLayout
import "../../vim-keys.js" as Vim
import Quickshell
import qs.modules.koompi.island

// focused, the arrows and h j k l walk the days, so they do not switch pages there
Item {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    required property date first
    required property date selected
    readonly property date today: DateTime.clock.date
    readonly property var cells: CalendarLayout.monthCells(root.first)
    readonly property var eventDays: {
        const days = {};
        GoogleCalendar.events.forEach(e => days[e.start.toDateString()] = true);
        Todo.list.filter(t => !t.done && t.due).forEach(t => days[new Date(`${t.due.slice(0, 10)}T12:00`).toDateString()] = true);
        return days;
    }
    // two digits with air either side; a row tall enough for a number and the dot under it
    readonly property real cellWidth: Appearance.font.pixelSize.normal * 2
    readonly property real cellHeight: Appearance.font.pixelSize.smaller * 2

    signal picked(date day)

    objectName: "day-calendar-grid"
    activeFocusOnTab: true
    implicitWidth: 7 * root.cellWidth
    implicitHeight: weekDays.height + 6 * root.cellHeight
    Accessible.role: Accessible.Table
    Accessible.name: root.selected.toLocaleDateString(Qt.locale(), Locale.LongFormat)

    Keys.onPressed: event => {
        const steps = {
            [Qt.Key_Left]: -1,
            [Qt.Key_Right]: 1,
            [Qt.Key_Up]: -7,
            [Qt.Key_Down]: 7
        };
        const arrow = Vim.arrow(event);
        if (arrow in steps)
            root.picked(CalendarLayout.addDays(root.selected, steps[arrow]));
        else if (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown)
            root.picked(new Date(root.selected.getFullYear(), root.selected.getMonth() + (event.key === Qt.Key_PageUp ? -1 : 1), 1));
        else if (event.key === Qt.Key_Home)
            root.picked(new Date());
        else
            return;
        event.accepted = true;
    }

    Row {
        id: weekDays
        Repeater {
            model: CalendarLayout.weekDays
            delegate: StyledText {
                required property string modelData
                width: root.cellWidth
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Appearance.font.pixelSize.smallest
                color: root.scheme.subtext
                text: Translation.tr(modelData)
            }
        }
    }

    Grid {
        anchors.top: weekDays.bottom
        columns: 7

        Repeater {
            model: root.cells

            delegate: Item {
                id: cell
                required property var modelData
                readonly property bool isToday: CalendarLayout.sameDay(cell.modelData, root.today)
                readonly property bool isSelected: CalendarLayout.sameDay(cell.modelData, root.selected)
                readonly property bool inMonth: cell.modelData.getMonth() === root.first.getMonth()

                width: root.cellWidth
                height: root.cellHeight

                Rectangle {
                    anchors.centerIn: parent
                    width: root.cellHeight - Appearance.spacing.hairline
                    height: width
                    radius: Appearance.rounding.full
                    color: cell.isToday ? root.scheme.accent : cell.isSelected || hover.hovered ? root.scheme.elementActive : "transparent"
                    border.width: cell.isSelected && root.activeFocus ? 2 : 0
                    border.color: cell.isToday ? root.scheme.fg : root.scheme.accent
                }
                StyledText {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -Appearance.spacing.hairline
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    font.weight: cell.isToday ? Font.DemiBold : Font.Normal
                    color: cell.isToday ? root.scheme.onAccent : cell.inMonth ? root.scheme.fg : root.scheme.separator
                    text: cell.modelData.getDate()
                }
                Rectangle {
                    // the dot sits in the circle's lower edge, under the number
                    objectName: "day-calendar-dot"
                    visible: root.eventDays[cell.modelData.toDateString()] === true
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Appearance.spacing.hairline * 2
                    width: Appearance.spacing.hairline * 2
                    height: width
                    radius: Appearance.rounding.full
                    color: cell.isToday ? root.scheme.onAccent : root.scheme.accent
                }
                HoverHandler {
                    id: hover
                    cursorShape: Qt.PointingHandCursor
                }
                TapHandler {
                    onTapped: root.picked(cell.modelData)
                }
            }
        }
    }
}
