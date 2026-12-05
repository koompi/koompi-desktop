//@ pragma UseQApplication
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
//@ pragma Env QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000

// Remove two slashes below and adjust the value to change the UI scale
////@ pragma Env QT_SCALE_FACTOR=1

import "modules/common"
import "services"
import "panelFamilies"

import QtQuick
import QtQuick.Window
import Quickshell

ShellRoot {
    id: root

    ReloadPopup {}

    Component.onCompleted: {
        MaterialThemeLoader.reapplyTheme()
        Hyprsunset.load()
        HyprlandModes.load()
        EasyEffects.load()
        DarkMode.load()
        FirstRunExperience.load()
        ConflictKiller.load()
        Cliphist.refresh()
        SearchBench.load()
        Wallpapers.load()
        Updates.load()
        SessionRestore.load()
        StartupApps.load()
    }

    // One panel family, always. A config.json that still says panelFamily (the
    // retired "waffle" family) is not read: whatever it holds, this shell loads.
    LazyLoader {
        active: Config.ready
        component: KoompiFamily {}
    }
}

