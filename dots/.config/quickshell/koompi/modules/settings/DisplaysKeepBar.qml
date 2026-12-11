import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// the one keep-or-revert question; each row that can change a display carries it, and only the row whose change waits shows it
Loader {
    id: bar

    required property var page
    required property var kinds
    property string monitorName: ""
    readonly property var pending: bar.page.pending
    readonly property string kind: bar.pending?.kind ?? "rate"
    readonly property bool waiting: bar.pending !== null && bar.kinds.includes(bar.kind)
        && (bar.monitorName === "" || bar.pending.monitor === bar.monitorName)

    function question() {
        switch (bar.kind) {
        case "scale": return Translation.tr("Keep this scale?");
        case "mode": return Translation.tr("Keep this resolution?");
        case "rotate": return Translation.tr("Keep this rotation?");
        case "mirror": return Translation.tr("Keep Mirror?");
        case "extend": return Translation.tr("Keep Extend?");
        default: return Translation.tr("Keep this refresh rate?");
        }
    }

    function shown(older) {
        const p = bar.pending;
        switch (bar.kind) {
        case "scale": return bar.page.scaleText(older ? p.previous : p.scale);
        case "mode": return older ? p.previous : p.mode;
        case "rotate": return bar.page.rotationText(older ? p.previous : p.rotation);
        case "mirror": return older ? Translation.tr("Extend") : Translation.tr("Mirror");
        case "extend": return older ? Translation.tr("Mirror") : Translation.tr("Extend");
        default: return bar.page.rateLabel(older ? p.previous : p.rate, bar.page.ratesAtCurrentSize(bar.page.hyprMonitors[p.monitor]));
        }
    }

    Layout.fillWidth: true
    active: bar.waiting
    visible: bar.waiting
    sourceComponent: NoticeBox {
        materialIcon: "schedule"
        text: "<b>" + bar.question() + "</b><br>"
            + Translation.tr("%1 now. Going back to %2 in %3 s").arg(bar.shown(false)).arg(bar.shown(true)).arg(bar.page.secondsLeft)
        RippleButtonWithIcon {
            materialIcon: "check"
            mainText: Translation.tr("Keep")
            onClicked: bar.page.answer("keep")
        }
        RippleButtonWithIcon {
            materialIcon: "undo"
            mainText: Translation.tr("Revert")
            onClicked: bar.page.answer("revert")
        }
    }
}
