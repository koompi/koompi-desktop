import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.koompi.island.pages.timer

DayTile {
    id: root

    objectName: "day-tile-focus"
    icon: "local_fire_department"
    label: Translation.tr("Focus today")

    StyledText {
        font.family: Appearance.font.family.numbers
        font.variableAxes: Appearance.font.variableAxes.numbers
        font.pixelSize: Appearance.font.pixelSize.huge
        color: Appearance.colors.colOnLayer0
        text: Translation.tr("%1 min").arg(PomodoroLog.todayMinutes)
    }
    StyledText {
        Layout.fillWidth: true
        elide: Text.ElideRight
        font.pixelSize: Appearance.font.pixelSize.smaller
        color: Appearance.colors.colSubtext
        text: {
            if (TimerService.pomodoroRunning)
                return TimerService.pomodoroBreak ? Translation.tr("On a break") : Translation.tr("Focusing now");
            if (PomodoroLog.todayLaps === 0)
                return Translation.tr("Start a lap on the Timer page");
            return PomodoroLog.todayLaps === 1 ? Translation.tr("1 lap since you signed in") : Translation.tr("%1 laps since you signed in").arg(PomodoroLog.todayLaps);
        }
    }
}
