import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.koompi.island.pages.day

// adding a task is the primary action, so the add field takes the focus
Item {
    id: root

    property real maxWidth: 0
    property real maxHeight: 0
    readonly property bool available: true
    property Item initialFocusItem: todo.field
    // the month grid is seven two-em cells; the other columns take its width
    readonly property real columnWidth: Appearance.font.pixelSize.normal * 14
    // six weeks of the month with two lines of events under them
    readonly property real columnHeight: Appearance.font.pixelSize.normal * 16
    // under three columns' width the month goes below the other two
    readonly property bool wide: root.maxWidth <= 0 || root.maxWidth >= 3 * root.columnWidth + 2 * layout.columnSpacing

    implicitWidth: layout.implicitWidth
    implicitHeight: layout.implicitHeight

    function opened(arg: var): void {
        tiles.editing = false;
        todo.reset();
        calendar.reset();
        root.initialFocusItem = arg === "calendar" ? calendar.grid : todo.field;
    }

    function closed(): void {
        tiles.editing = false;
        todo.reset();
        calendar.reset();
    }

    GridLayout {
        id: layout
        anchors.fill: parent
        columns: root.wide ? 3 : 2
        columnSpacing: Appearance.spacing.large
        rowSpacing: Appearance.spacing.large

        DayTiles {
            id: tiles
            Layout.preferredWidth: root.columnWidth
            Layout.preferredHeight: root.columnHeight
            Layout.fillHeight: true
        }
        DayTodo {
            id: todo
            Layout.preferredWidth: root.columnWidth
            Layout.preferredHeight: root.columnHeight
            Layout.fillHeight: true
        }
        DayCalendar {
            id: calendar
            Layout.columnSpan: root.wide ? 1 : 2
            Layout.alignment: Qt.AlignHCenter | Qt.AlignTop
            Layout.preferredWidth: root.columnWidth
            Layout.preferredHeight: root.columnHeight
            Layout.fillHeight: true
        }
    }
}
