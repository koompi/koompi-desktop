import QtQuick
import qs.services
import qs.modules.common
import qs.modules.common.widgets

ContentSection {
    icon: "top_panel_open"
    title: Translation.tr("Island")

    ConfigRow {
        uniform: true
        ConfigSwitch {
            buttonIcon: "check"
            text: Translation.tr("Island")
            checked: Config.options.island.enable
            onCheckedChanged: {
                Config.options.island.enable = checked;
            }
        }
        ConfigSwitch {
            buttonIcon: "highlight_mouse_cursor"
            text: Translation.tr("Open on hover")
            enabled: Config.options.island.enable
            checked: Config.options.island.hoverOpen
            onCheckedChanged: {
                Config.options.island.hoverOpen = checked;
            }
        }
    }
    ConfigRow {
        uniform: true
        ConfigSwitch {
            buttonIcon: "keyboard_arrow_down"
            text: Translation.tr("Show the island's tab under the bar")
            enabled: Config.options.island.enable
            checked: Config.options.island.tab
            onCheckedChanged: {
                Config.options.island.tab = checked;
            }
        }
    }
}
