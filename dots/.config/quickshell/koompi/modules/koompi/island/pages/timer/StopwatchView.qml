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
    // stopwatch time is in hundredths of a second
    function format(hundredths: real, sign: bool): string {
        const cs = Math.floor(hundredths) % 100;
        const total = Math.floor(hundredths / 100);
        const m = Math.floor(total / 60).toString().padStart(2, "0");
        const s = (total % 60).toString().padStart(2, "0");
        return `${sign ? "+" : ""}${m}:${s}.${cs.toString().padStart(2, "0")}`;
    }

    spacing: Appearance.spacing.large

    ColumnLayout {
        Layout.alignment: Qt.AlignVCenter
        spacing: Appearance.spacing.small

        StyledText {
            objectName: "timer-stopwatch-time"
            font.family: Appearance.font.family.numbers
            font.variableAxes: Appearance.font.variableAxes.numbers
            font.pixelSize: Appearance.font.pixelSize.hugeass
            color: root.scheme.fg
            text: root.format(TimerService.stopwatchTime, false)
        }
        RowLayout {
            spacing: Appearance.spacing.small

            IslandPill {
                objectName: "timer-stopwatch-toggle"
                primary: true
                label: TimerService.stopwatchRunning ? Translation.tr("Pause") : TimerService.stopwatchTime === 0 ? Translation.tr("Start") : Translation.tr("Resume")
                onClicked: TimerService.toggleStopwatch()
            }
            IslandPill {
                visible: TimerService.stopwatchRunning || TimerService.stopwatchTime > 0
                label: TimerService.stopwatchRunning ? Translation.tr("Lap") : Translation.tr("Reset")
                onClicked: TimerService.stopwatchRunning ? TimerService.stopwatchRecordLap() : TimerService.stopwatchReset()
            }
        }
    }

    StyledListView {
        id: laps
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumWidth: Appearance.font.pixelSize.normal * 10
        visible: TimerService.stopwatchLaps.length > 0
        clip: true
        spacing: 0
        animateAppearance: false
        model: TimerService.stopwatchLaps.map((v, i, all) => ({
                    "n": i + 1,
                    "at": v,
                    "split": v - (i > 0 ? all[i - 1] : 0)
                })).reverse()

        delegate: RowLayout {
            required property var modelData
            width: ListView.view.width
            spacing: Appearance.spacing.small

            StyledText {
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: root.scheme.subtext
                text: `${modelData.n}`
            }
            StyledText {
                Layout.fillWidth: true
                font.family: Appearance.font.family.numbers
                font.pixelSize: Appearance.font.pixelSize.small
                color: root.scheme.fg
                text: root.format(modelData.at, false)
            }
            StyledText {
                font.family: Appearance.font.family.numbers
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: root.scheme.subtext
                text: root.format(modelData.split, true)
            }
        }

        IslandScrollTint {
            view: laps
            value: root.scheme.subtext
        }
    }
}
