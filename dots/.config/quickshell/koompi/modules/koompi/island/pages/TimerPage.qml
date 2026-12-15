import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.koompi.island.pages.day
import qs.modules.koompi.island.pages.timer
import Quickshell
import qs.modules.koompi.island

FocusScope {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    property real maxWidth: 0
    property real maxHeight: 0
    readonly property bool available: true
    readonly property Item initialFocusItem: root
    property bool stopwatch: false
    readonly property var views: [Translation.tr("Pomodoro"), Translation.tr("Stopwatch")]

    // both faces are one shape, so switching them does not resize the island
    implicitWidth: column.implicitWidth
    implicitHeight: column.implicitHeight

    function opened(arg: var): void {
        root.stopwatch = TimerService.stopwatchRunning && !TimerService.pomodoroRunning;
    }

    function toggle(): void {
        if (root.stopwatch)
            TimerService.toggleStopwatch();
        else
            TimerService.togglePomodoro();
    }

    Keys.onPressed: event => {
        if (event.modifiers !== Qt.NoModifier)
            return;
        if (event.key === Qt.Key_Space)
            root.toggle();
        else if (event.key === Qt.Key_R)
            root.stopwatch ? TimerService.stopwatchReset() : TimerService.resetPomodoro();
        // Enter, not L: l is vim's right, which steps the island's pages
        else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && root.stopwatch && TimerService.stopwatchRunning)
            TimerService.stopwatchRecordLap();
        else if (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown)
            root.stopwatch = !root.stopwatch;
        else
            return;
        event.accepted = true;
    }

    ColumnLayout {
        id: column
        anchors.fill: parent
        spacing: Appearance.spacing.normal

        // the tabs, the face and the page row under them share one centre line
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: Appearance.spacing.hairline

            Repeater {
                model: root.views

                delegate: RippleButton {
                    id: tab
                    required property string modelData
                    required property int index
                    readonly property bool current: (tab.index === 1) === root.stopwatch

                    objectName: `timer-tab-${tab.index}`
                    implicitHeight: name.implicitHeight + 2 * Appearance.spacing.small
                    implicitWidth: name.implicitWidth + 2 * Appearance.spacing.normal
                    buttonRadius: Appearance.rounding.full
                    focusPolicy: Qt.NoFocus
                    colBackground: tab.current ? root.scheme.target.elementActive : "transparent"
                    colBackgroundHover: tab.current ? root.scheme.target.elementActive : root.scheme.target.element
                    colRipple: root.scheme.target.elementActive
                    Accessible.role: Accessible.PageTab
                    Accessible.name: tab.modelData
                    onClicked: root.stopwatch = tab.index === 1

                    contentItem: StyledText {
                        id: name
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        font.weight: tab.current ? Font.DemiBold : Font.Normal
                        color: tab.current ? root.scheme.fg : root.scheme.subtext
                        text: tab.modelData
                    }
                }
            }
        }

        PomodoroView {
            visible: !root.stopwatch
            Layout.alignment: Qt.AlignHCenter
        }
        StopwatchView {
            visible: root.stopwatch
            Layout.alignment: Qt.AlignHCenter
        }
    }
}
