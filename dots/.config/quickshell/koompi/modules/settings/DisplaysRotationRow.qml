import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// external displays only: a built-in panel turns with the machine, and a turn it does not expect only confuses
ContentSubsection {
    id: row

    required property var page
    required property string monitorName
    required property var hyprInfo
    readonly property bool waiting: row.page.pending?.kind === "rotate" && row.page.pending?.monitor === row.monitorName
    readonly property int current: (row.hyprInfo?.transform ?? 0) < 4 ? (row.hyprInfo?.transform ?? 0) * 90 : -1

    visible: row.hyprInfo !== undefined && !/^(eDP|LVDS|DSI)/.test(row.monitorName)
    title: Translation.tr("Rotation")

    ConfigSelectionArray {
        currentValue: row.waiting ? row.page.pending.rotation : row.current
        options: [0, 90, 180, 270].map(degrees => ({ displayName: row.page.rotationText(degrees), value: degrees }))
        onSelected: newValue => {
            if (!row.page.locked && newValue !== row.current)
                row.page.run(`${row.monitorName}/rotate`, ["rotate", row.monitorName, String(newValue)]);
        }
    }

    DisplaysKeepBar {
        page: row.page
        kinds: ["rotate"]
        monitorName: row.monitorName
    }

    DisplaysRowError {
        page: row.page
        rows: [`${row.monitorName}/rotate`]
    }
}
