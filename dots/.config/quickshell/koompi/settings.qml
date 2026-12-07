//@ pragma UseQApplication
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
//@ pragma Env QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000

// Adjust this to make the app smaller or larger
//@ pragma Env QT_SCALE_FACTOR=1

// The fallback when the shell is not running: koompi-settings starts this alone. With the shell up,
// modules/koompi/settings/SettingsWindow.qml hosts the same SettingsContent.

import QtQuick
import QtQuick.Controls
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.settings

ApplicationWindow {
    id: root

    visible: true
    onClosing: Qt.quit()
    title: "KOOMPI Settings"

    Component.onCompleted: {
        MaterialThemeLoader.reapplyTheme()
        Config.readWriteDelay = 0 // Settings app always only sets one var at a time so delay isn't needed
    }

    minimumWidth: 750
    minimumHeight: 500
    width: 1100
    height: 750
    color: Appearance.m3colors.m3background

    SettingsContent {
        anchors.fill: parent
        initialPage: Quickshell.env("KOOMPI_SETTINGS_PAGE") ?? ""
        onCloseRequested: root.close()
    }
}
