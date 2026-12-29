//@ pragma UseQApplication
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
//@ pragma Env QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000

// Remove two slashes below and adjust the value to change the UI scale
////@ pragma Env QT_SCALE_FACTOR=1

import "modules/common"
import "services"

import QtQuick
import QtQuick.Window
import Quickshell

import qs.modules.koompi.aiControl
import qs.modules.koompi.background
import qs.modules.koompi.bar
import qs.modules.koompi.cheatsheet
import qs.modules.koompi.dock
import qs.modules.koompi.intelligence
import qs.modules.koompi.island
import qs.modules.koompi.launchpad
import qs.modules.koompi.lock
import qs.modules.koompi.onScreenKeyboard
import qs.modules.koompi.overview
import qs.modules.koompi.polkit
import qs.modules.koompi.regionSelector
import qs.modules.koompi.screenCorners
import qs.modules.koompi.screensaver
import qs.modules.koompi.screenTranslator
import qs.modules.koompi.sessionScreen
import qs.modules.koompi.aiChat.feedback
import qs.modules.koompi.aiChat.memory
import qs.modules.koompi.sidebarRight
import qs.modules.koompi.settings
import qs.modules.koompi.snapPreview
import qs.modules.koompi.tour
import qs.modules.koompi.trial
import qs.modules.koompi.verticalBar
import qs.modules.koompi.wallpaperSelector
import qs.modules.koompi.scratchpadDismiss

ShellRoot {
    id: root

    component PanelLoader: LazyLoader {
        property bool extraCondition: true
        active: Config.ready && extraCondition
    }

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
        Wallpapers.load()
        Updates.load()
        SessionRestore.load()
        StartupApps.load()
        AppUsage.load()
    }

    // nothing is built before config.json has been read, so a surface's own flag is not read before then either
    LazyLoader {
        active: Config.ready
        component: Scope {
            PanelLoader { extraCondition: !Config.options.bar.vertical; component: Bar {} }
            PanelLoader { component: Background {} }
            PanelLoader { component: Cheatsheet {} }
            PanelLoader { component: Dock {} }
            PanelLoader { component: Intelligence {} }
            PanelLoader { component: Island {} }
            PanelLoader { component: AiControl {} }
            PanelLoader { extraCondition: Ai.feedback.panelOpen; component: FeedbackWindow { service: Ai.feedback } }
            PanelLoader { extraCondition: Ai.feedback.correctionOpen; component: CorrectionWindow { service: Ai.feedback } }
            PanelLoader { extraCondition: MemoryService.browserOpen; component: MemoryBrowserWindow {} }
            PanelLoader { component: Launchpad {} }
            PanelLoader { component: Lock {} }
            PanelLoader { component: OnScreenKeyboard {} }
            PanelLoader { component: Overview {} }
            PanelLoader { component: Polkit {} }
            PanelLoader { component: RegionSelector {} }
            PanelLoader { component: ScreenCorners {} }
            PanelLoader { component: Screensaver {} }
            PanelLoader { component: ScreenTranslator {} }
            PanelLoader { component: SessionScreen {} }
            PanelLoader { component: SettingsWindow {} }
            PanelLoader { component: SidebarRight {} }
            PanelLoader { extraCondition: Config.options.windows.snapPreview; component: SnapPreview {} }
            PanelLoader { extraCondition: Config.options.bar.vertical; component: VerticalBar {} }
            PanelLoader { component: WallpaperSelector {} }
            PanelLoader { component: ScratchpadDismiss {} }
            PanelLoader { component: Tour {} }
            PanelLoader { extraCondition: (Quickshell.env("KOOMPI_TRIAL") ?? "") !== ""; component: Trial {} }
        }
    }
}
