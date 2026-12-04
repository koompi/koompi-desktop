import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets

ContentPage {
    forceWidth: true

    ContentSection {
        icon: "sync_alt"
        title: Translation.tr("Parallax")

        ConfigSwitch {
            buttonIcon: "unfold_more_double"
            text: Translation.tr("Vertical")
            checked: Config.options.background.parallax.vertical
            onCheckedChanged: {
                Config.options.background.parallax.vertical = checked;
            }
        }

        ConfigRow {
            uniform: true
            ConfigSwitch {
                buttonIcon: "counter_1"
                text: Translation.tr("Depends on workspace")
                checked: Config.options.background.parallax.enableWorkspace
                onCheckedChanged: {
                    Config.options.background.parallax.enableWorkspace = checked;
                }
            }
            ConfigSwitch {
                buttonIcon: "side_navigation"
                text: Translation.tr("Depends on sidebars")
                checked: Config.options.background.parallax.enableSidebar
                onCheckedChanged: {
                    Config.options.background.parallax.enableSidebar = checked;
                }
            }
        }
        ConfigSpinBox {
            icon: "loupe"
            text: Translation.tr("Preferred wallpaper zoom (%)")
            value: Config.options.background.parallax.workspaceZoom * 100
            from: 10
            to: 200
            stepSize: 1
            onValueChanged: {
                Config.options.background.parallax.workspaceZoom = value / 100;
            }
        }
    }

    ContentSection {
        icon: "wallpaper"
        title: Translation.tr("Wallpaper per workspace")

        ConfigSwitch {
            buttonIcon: "dashboard"
            text: Translation.tr("Give each workspace its own wallpaper")
            checked: Config.options.background.workspaceWallpapers.enabled
            onCheckedChanged: {
                Config.options.background.workspaceWallpapers.enabled = checked;
            }
            StyledToolTip {
                text: Translation.tr("Workspaces keep whatever you set until you change it.\nCtrl+Super+Alt+T re-rolls only the workspace you are on.\nTheme colours stay tied to the global wallpaper, since they apply to every workspace at once.")
            }
        }

        Repeater {
            model: 10
            ConfigRow {
                id: workspaceRow
                readonly property int workspaceNumber: index + 1
                readonly property var workspaceConfig: Config.options.background.workspaceWallpapers.workspaces[`ws${workspaceRow.workspaceNumber}`]
                readonly property bool hasOwn: workspaceRow.workspaceConfig?.mode === "static" && (workspaceRow.workspaceConfig?.path ?? "").length > 0

                enabled: Config.options.background.workspaceWallpapers.enabled
                opacity: workspaceRow.enabled ? 1 : 0.5

                StyledText {
                    Layout.preferredWidth: 96
                    text: Translation.tr("Workspace %1").arg(workspaceRow.workspaceNumber)
                }
                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideMiddle
                    color: workspaceRow.hasOwn ? Appearance.colors.colOnLayer1 : Appearance.colors.colSubtext
                    text: workspaceRow.hasOwn ? workspaceRow.workspaceConfig.path.split("/").pop() : Translation.tr("Follows the global wallpaper")
                }
                RippleButtonWithIcon {
                    materialIcon: "ifl"
                    mainText: Translation.tr("Shuffle")
                    buttonRadius: Appearance.rounding.small
                    onClicked: {
                        Quickshell.execDetached([`${Directories.scriptPath}/colors/random/random_wall.sh`.replace("file://", ""), String(workspaceRow.workspaceNumber)]);
                    }
                    StyledToolTip {
                        text: Translation.tr("Pick a random wallpaper for this workspace")
                    }
                }
                RippleButtonWithIcon {
                    materialIcon: "backspace"
                    mainText: Translation.tr("Use global")
                    buttonRadius: Appearance.rounding.small
                    enabled: workspaceRow.hasOwn
                    onClicked: {
                        workspaceRow.workspaceConfig.mode = "inherit";
                        workspaceRow.workspaceConfig.path = "";
                    }
                    StyledToolTip {
                        text: Translation.tr("Drop this workspace's own wallpaper and follow the global one again")
                    }
                }
            }
        }
    }
}
