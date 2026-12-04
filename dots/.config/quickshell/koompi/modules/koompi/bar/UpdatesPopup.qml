import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland

StyledPopup {
    id: root
    // a hover popup cannot hold a button
    clickToShow: true

    // lua dispatch: a legacy `exec [float]` string errors silently here
    readonly property string runUpdate: "hl.dsp.exec_cmd([==[bash -c '"
        + 'for t in wezterm foot "kitty -1" alacritty konsole kgx uxterm xterm; do '
        + 'command -v "${t%% *}" >/dev/null 2>&1 || continue; '
        + 'exec koompi-launch --id koompi-update --terminal "${TERMINAL:-$t}" -- '
        + 'bash -c "koompi update; read -rsn1 -p \\"Done. Press any key to close.\\""; done; '
        + 'koompi-notify-send "No terminal installed" "Run koompi update from a shell"\''
        + ']==], { float = true, center = true, size = "(monitor_w*0.7) (monitor_h*0.7)" })'

    ColumnLayout {
        anchors.centerIn: parent
        spacing: Appearance.spacing.small

        StyledPopupHeaderRow {
            icon: "system_update"
            label: Translation.tr("Updates available")
        }

        StyledText {
            color: root.scheme.fg
            text: Updates.count === 1
                ? Translation.tr("1 package can be updated")
                : Translation.tr("%1 packages can be updated").arg(Updates.count)
        }

        StyledText {
            visible: Updates.lastChecked !== null
            color: root.scheme.subtext
            font.pixelSize: Appearance.font.pixelSize.small
            text: Updates.lastChecked === null ? "" : Translation.tr("Last checked %1").arg(Qt.locale().toString(Updates.lastChecked, Config.options.time.format))
        }

        // neutral plates in the bar's text, the action the denser; target colours, as the buttons ease their own
        RowLayout {
            Layout.topMargin: Appearance.spacing.small
            spacing: Appearance.spacing.small

            DialogButton {
                objectName: "updateNow"
                buttonText: Translation.tr("Update now")
                colBackground: root.scheme.target.elementActive
                colBackgroundHover: root.actionHover
                colRipple: root.scheme.target.elementActive
                colEnabled: root.scheme.target.fg
                onClicked: {
                    Hyprland.dispatch(root.runUpdate);
                    root.close();
                }
            }

            DialogButton {
                enabled: !Updates.checking
                buttonText: Updates.checking ? Translation.tr("Checking...") : Translation.tr("Check again")
                colBackground: root.scheme.target.element
                colBackgroundHover: root.scheme.target.elementActive
                colRipple: root.scheme.target.elementActive
                colEnabled: root.scheme.target.fg
                colDisabled: root.scheme.target.fg
                onClicked: Updates.refresh()
            }
        }
    }
}
