import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// Mirror shows the page's main display, the one the Position rows are measured from: the built-in screen when there is one,
// so a laptop shows its own screen on a projector; the focused display would change with wherever Settings happens to be
ContentSubsection {
    id: row

    required property var page
    readonly property var on: Object.values(row.page.hyprMonitors).filter(m => !m.disabled)
    readonly property bool mirrored: row.on.some(m => (m.mirrorOf ?? "none") !== "none")
    readonly property string waitingAs: ["mirror", "extend"].includes(row.page.pending?.kind) ? row.page.pending.kind : ""
    readonly property string mainName: row.page.anchorName
    readonly property string current: row.mirrored ? "mirror" : "extend"

    visible: row.on.length > 1
    // a choice for the whole page, set apart from the first display under it
    Layout.bottomMargin: 8

    ConfigSelectionArray {
        currentValue: row.waitingAs !== "" ? row.waitingAs : row.current
        options: [
            { displayName: Translation.tr("Extend"), icon: "width_wide", value: "extend" },
            { displayName: Translation.tr("Mirror"), icon: "flip", value: "mirror" }
        ]
        onSelected: newValue => {
            if (!row.page.locked && newValue !== row.current)
                row.page.run(`${row.mainName}/${newValue}`, newValue === "mirror" ? ["mirror", "all", row.mainName] : ["extend"]);
        }
    }

    StyledText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        font.pixelSize: Appearance.font.pixelSize.smaller
        color: Appearance.colors.colSubtext
        text: /^(eDP|LVDS|DSI)/.test(row.mainName) ? Translation.tr("Mirror shows the built-in screen on the others")
            : Translation.tr("Mirror shows %1 on the others").arg(row.mainName)
    }

    DisplaysKeepBar {
        page: row.page
        kinds: ["mirror", "extend"]
    }

    DisplaysRowError {
        page: row.page
        rows: [`${row.mainName}/mirror`, `${row.mainName}/extend`, "/extend"]
    }
}
