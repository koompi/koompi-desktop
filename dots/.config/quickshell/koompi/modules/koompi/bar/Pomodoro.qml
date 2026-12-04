import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.modules.koompi.island.pages.timer
import QtQuick
import QtQuick.Layouts
import Quickshell

MouseArea {
    id: root
    // the colours of the surface it is drawn on: the bar's glass may be the other tone (BarScheme)
    readonly property BarScheme barScheme: root.QsWindow.window?.barScheme ?? ownBarScheme
    BarScheme {
        id: ownBarScheme
    }
    property bool borderless: Config.options.bar.borderless

    readonly property bool running: TimerService.pomodoroRunning
    /// A timer nobody has started yet is not worth permanent bar space. Once it
    /// runs, or has been left part-way through a lap, it is in session and the
    /// bar shows it.
    readonly property bool inSession: running || TimerService.pomodoroSecondsLeft !== TimerService.pomodoroLapDuration
    readonly property bool isBreak: TimerService.pomodoroBreak
    // running is eased here, as one number for the ring, its glyph and the time; the scheme's colours already fade
    property real lit: root.running ? 1 : 0
    Behavior on lit {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }
    // on in the accent; focus and break are told apart by the glyph
    readonly property color phaseColor: ColorUtils.mix(root.barScheme.accent, root.barScheme.inactive, root.lit)
    readonly property string phaseIcon: !running ? "play_arrow" : (isBreak ? "local_cafe" : "local_fire_department")
    readonly property string timeText: {
        let m = Math.floor(TimerService.pomodoroSecondsLeft / 60).toString().padStart(2, '0');
        let s = Math.floor(TimerService.pomodoroSecondsLeft % 60).toString().padStart(2, '0');
        return `${m}:${s}`;
    }

    implicitWidth: rowLayout.implicitWidth + rowLayout.anchors.leftMargin + rowLayout.anchors.rightMargin
    implicitHeight: Appearance.sizes.barHeight
    acceptedButtons: Qt.LeftButton

    // the Timer page holds start, pause and reset; with the island off the chip still starts and pauses
    onPressed: {
        if (Config.options.island.enable)
            GlobalStates.islandPageRequested("timer", root.QsWindow.window?.screen ?? null);
        else
            TimerService.togglePomodoro();
    }

    // every bar hears a phase end; PomodoroLog lets the first through, so one peek shows
    Connections {
        target: TimerService
        function onPomodoroBreakChanged() {
            if (TimerService.pomodoroRunning && Persistent.ready && PomodoroLog.phaseEnded())
                GlobalStates.islandPeekRequested(PomodoroLog.peekSpec());
        }
    }

    RowLayout {
        id: rowLayout
        spacing: 5
        anchors.fill: parent
        anchors.leftMargin: 4
        anchors.rightMargin: 4

        CircularProgress {
            objectName: "pomodoroRing"
            Layout.alignment: Qt.AlignVCenter
            implicitSize: Math.round(Appearance.sizes.barHeight * 0.62)
            lineWidth: 2
            enableAnimation: false // value ticks several times a second; an 800ms ease would only lag
            value: TimerService.pomodoroLapDuration > 0 ? (TimerService.pomodoroSecondsLeft / TimerService.pomodoroLapDuration) : 0
            colPrimary: root.phaseColor
            colSecondary: root.barScheme.elementActive

            MaterialSymbol {
                objectName: "pomodoroGlyph"
                anchors.centerIn: parent
                text: root.phaseIcon
                iconSize: Appearance.font.pixelSize.small
                color: root.phaseColor
            }
        }

        StyledText {
            objectName: "pomodoroTime"
            Layout.alignment: Qt.AlignVCenter
            font.pixelSize: Appearance.font.pixelSize.normal
            font.family: Appearance.font.family.monospace // tabular -> width stays constant as it ticks
            color: ColorUtils.mix(root.barScheme.fg, root.barScheme.inactive, root.lit)
            text: root.timeText
        }
    }

}
