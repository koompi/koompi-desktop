pragma Singleton
import QtQuick
import Quickshell
import qs.services
import qs.modules.common

// TimerService keeps no history, so focus done today is counted here, from when the shell started
Singleton {
    id: root

    property int focusSeconds: 0
    property int focusLaps: 0
    property string day: ""
    property int lastStart: -1
    readonly property bool counting: root.day === DateTime.clock.date.toDateString()
    readonly property int todayMinutes: root.counting ? Math.floor(root.focusSeconds / 60) : 0
    readonly property int todayLaps: root.counting ? root.focusLaps : 0

    // every bar hears the same phase change; the lap's start time, not yet reset when the change lands, lets one through
    function phaseEnded(): bool {
        const start = Persistent.states.timer.pomodoro.start;
        if (start === root.lastStart)
            return false;
        root.lastStart = start;
        const today = new Date().toDateString();
        if (today !== root.day) {
            root.day = today;
            root.focusSeconds = 0;
            root.focusLaps = 0;
        }
        if (TimerService.pomodoroBreak) {
            root.focusSeconds += TimerService.focusTime;
            root.focusLaps += 1;
        }
        return true;
    }

    function peekSpec(): var {
        const long = TimerService.pomodoroLongBreak;
        const seconds = long ? TimerService.longBreakTime : TimerService.pomodoroBreak ? TimerService.breakTime : TimerService.focusTime;
        const name = long ? Translation.tr("Long break") : TimerService.pomodoroBreak ? Translation.tr("Break") : Translation.tr("Focus");
        return {
            "id": "timer",
            "icon": TimerService.pomodoroBreak ? "local_cafe" : "local_fire_department",
            "text": Translation.tr("%1 · %2 min").arg(name).arg(Math.round(seconds / 60)),
            "progress": -1,
            "duration": 0
        };
    }
}
