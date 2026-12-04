import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.koompi.island.pages.day
import Quickshell
import qs.modules.koompi.island

RowLayout {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    readonly property string phase: TimerService.pomodoroLongBreak ? Translation.tr("Long break") : TimerService.pomodoroBreak ? Translation.tr("Break") : Translation.tr("Focus")
    readonly property bool fresh: TimerService.pomodoroSecondsLeft === TimerService.pomodoroLapDuration && TimerService.pomodoroCycle === 0 && !TimerService.pomodoroBreak

    spacing: Appearance.spacing.large

    CircularProgress {
        objectName: "timer-ring"
        implicitSize: IslandMetrics.timerRing
        lineWidth: Appearance.spacing.small
        value: TimerService.pomodoroLapDuration > 0 ? TimerService.pomodoroSecondsLeft / TimerService.pomodoroLapDuration : 0
        enableAnimation: false
        colPrimary: root.scheme.accent
        colSecondary: root.scheme.elementActive

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 0

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                font.family: Appearance.font.family.numbers
                font.variableAxes: Appearance.font.variableAxes.numbers
                font.features: ({
                        "tnum": 1
                    })
                font.pixelSize: Appearance.font.pixelSize.hugeass
                color: root.scheme.fg
                text: {
                    const m = Math.floor(TimerService.pomodoroSecondsLeft / 60).toString().padStart(2, "0");
                    const s = Math.floor(TimerService.pomodoroSecondsLeft % 60).toString().padStart(2, "0");
                    return `${m}:${s}`;
                }
            }
            StyledText {
                Layout.alignment: Qt.AlignHCenter
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: root.scheme.subtext
                text: root.phase
            }
        }
    }

    ColumnLayout {
        Layout.preferredWidth: IslandMetrics.timerColumn
        Layout.alignment: Qt.AlignVCenter
        spacing: Appearance.spacing.small

        StyledText {
            Layout.fillWidth: true
            elide: Text.ElideRight
            font.family: Appearance.font.family.title
            font.variableAxes: Appearance.font.variableAxes.title
            font.pixelSize: Appearance.font.pixelSize.large
            color: root.scheme.fg
            text: Translation.tr("Lap %1 of %2").arg(TimerService.pomodoroCycle + 1).arg(TimerService.cyclesBeforeLongBreak)
        }
        // the ring already names the phase, so this line is the plan
        StyledText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: root.scheme.subtext
            text: Translation.tr("%1 min, then a %2 min break").arg(Math.round(TimerService.focusTime / 60)).arg(Math.round(TimerService.breakTime / 60))
        }
        RowLayout {
            Layout.topMargin: Appearance.spacing.small
            spacing: Appearance.spacing.small

            IslandPill {
                objectName: "timer-pomodoro-toggle"
                primary: true
                label: TimerService.pomodoroRunning ? Translation.tr("Pause") : root.fresh ? Translation.tr("Start") : Translation.tr("Resume")
                onClicked: TimerService.togglePomodoro()
            }
            IslandPill {
                visible: !root.fresh
                label: Translation.tr("Reset")
                onClicked: TimerService.resetPomodoro()
            }
        }
    }
}
