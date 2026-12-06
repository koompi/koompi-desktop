import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell

import qs.modules.koompi.controlCenter
import qs.modules.koompi.sidebarRight.notifications

Item {
    id: root
    property int sidebarPadding: Appearance.spacing.normal
    property string drawer: ""
    // Survives the slide-out so the drawer keeps its content while closing.
    property string drawerPage: ""
    property var returnTo: null
    property bool drawerWasOpen: false
    property alias head: headPage
    property alias body: bodyScroll
    property alias notes: notesScroll
    readonly property var scheme: root.QsWindow.window?.scheme ?? CcMetrics.theme
    property var brightnessMonitor: Brightness.getMonitorForScreen(root.QsWindow.window?.screen)
    readonly property var lists: ["wifi", "bluetooth", "sound", "power"]
    readonly property var titles: ({
            "display": Translation.tr("Display"),
            "battery": Translation.tr("Battery"),
            "edit": Translation.tr("Edit modules")
        })

    onDrawerChanged: {
        if (drawer.length > 0) {
            if (!drawerWasOpen)
                returnTo = root.Window.window?.activeFocusItem ?? null;
            drawerWasOpen = true;
            drawerPage = drawer;
            Qt.callLater(() => drawerView.backButton.forceActiveFocus(Qt.TabFocusReason));
        } else {
            drawerWasOpen = false;
            Qt.callLater(root.restoreFocus);
        }
    }

    function restoreFocus(): void {
        const target = root.returnTo;
        if (target && target.visible)
            target.forceActiveFocus(Qt.TabFocusReason);
        else
            headPage.focusFirst();
    }

    // Esc folds one thing at a time: the drawer, then an open list; false means nothing was open
    function back(): bool {
        if (root.drawer.length > 0) {
            root.drawer = "";
            return true;
        }
        return headPage.fold();
    }

    function showModule(name: string): void {
        if (root.lists.indexOf(name) >= 0) {
            root.drawer = "";
            headPage.expanded = name;
            bodyScroll.contentY = 0;
        } else {
            root.drawer = name;
        }
    }

    function clampScroll(view): void {
        const end = Math.max(0, view.contentHeight - view.height);
        if (view.contentY > end)
            view.contentY = end;
    }

    // brings a focused item into view, in the notifications' own scroll first, then the panel's
    function reveal(item): void {
        for (const view of [notesScroll, bodyScroll]) {
            // before the first layout a view has no height, and a scroll worked out then outlives it
            if (view.height <= 0)
                continue;
            let inside = false;
            for (let p = item?.parent; p && !inside; p = p.parent)
                inside = p === view.contentItem;
            if (!inside)
                continue;
            const top = item.mapToItem(view.contentItem, 0, 0).y;
            const bottom = top + item.height;
            if (top < view.contentY)
                view.contentY = Math.max(0, top - Appearance.spacing.normal);
            else if (bottom > view.contentY + view.height)
                view.contentY = Math.min(view.contentHeight - view.height, bottom - view.height + Appearance.spacing.normal);
        }
    }

    Binding {
        target: CcMetrics
        property: "compact"
        value: (root.QsWindow.window?.screen?.height ?? 1000) < 1000
    }

    Connections {
        target: root.Window.window
        function onActiveFocusItemChanged() {
            root.reveal(root.Window.window.activeFocusItem);
        }
    }

    Connections {
        target: GlobalStates
        function onSidebarRightOpenChanged() {
            if (!GlobalStates.sidebarRightOpen) {
                root.drawer = "";
                headPage.expanded = "";
                headPage.more = false;
            } else {
                Qt.callLater(root.restoreFocus);
            }
        }
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
            const forward = event.key === Qt.Key_Down;
            let next = root.Window.window?.activeFocusItem?.nextItemInFocusChain(forward);
            for (let i = 0; next && next.tabOnly && i < 4; i++)
                next = next.nextItemInFocusChain(forward);
            next?.forceActiveFocus(Qt.TabFocusReason);
            event.accepted = true;
        }
    }

    Component.onCompleted: Qt.callLater(root.restoreFocus)

    // what the page asks for, top to foot: the header, the quick settings and every notification, unscrolled. The
    // window gives the card this much, or the screen's height when that is less; then the notifications' room scrolls.
    readonly property real mainNatural: 3 * sidebarPadding + Appearance.spacing.small + header.implicitHeight
        + headPage.implicitHeight + sidebarPadding + notifications.implicitHeight
    readonly property real natural: Math.max(root.mainNatural, drawerView.shown ? drawerView.natural : 0)
    // a list unfolding under its row eases its own height; the card keeps to it instead of easing after it
    readonly property bool settling: headPage.unfolding

    // the window draws the surface, the bar's own; this is only what lies on it
    Item {
        id: card
        objectName: "panel-card"

        anchors.fill: parent
        clip: true

        // the drawer has no fill of its own: the page under it shows only left of its edge
        Item {
            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
            }
            width: drawerView.visible ? Math.max(0, drawerView.x) : card.width
            clip: drawerView.visible

            ColumnLayout {
                x: sidebarPadding
                y: sidebarPadding
                width: card.width - sidebarPadding * 2
                height: card.height - sidebarPadding * 2
                spacing: sidebarPadding

                RowLayout {
                    id: header
                    Layout.fillWidth: true
                    Layout.topMargin: Appearance.spacing.small
                    spacing: Appearance.spacing.small

                    StyledText {
                        Layout.fillWidth: true
                        Layout.leftMargin: Appearance.spacing.small
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.font.pixelSize.small
                        font.weight: Font.DemiBold
                        color: root.scheme.subtext
                        text: Translation.tr("Quick settings")
                    }
                    CcIconButton {
                        objectName: "cc-edit"
                        glyph: "edit"
                        label: Translation.tr("Edit the optional modules")
                        onClicked: root.showModule("edit")
                    }
                    ButtonGroup {
                        color: root.scheme.group
                        padding: Appearance.spacing.small

                        QuickToggleButton {
                            toggled: Persistent.states.sidebar.pinned
                            buttonIcon: Persistent.states.sidebar.pinned ? "keep" : "keep_off"
                            onClicked: Persistent.states.sidebar.pinned = !Persistent.states.sidebar.pinned
                            StyledToolTip {
                                text: Translation.tr("Pin the panel open and tile windows beside it")
                            }
                        }
                        QuickToggleButton {
                            toggled: false
                            buttonIcon: "settings"
                            onClicked: {
                                GlobalStates.sidebarRightOpen = false;
                                Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/koompi-settings"]);
                            }
                            StyledToolTip {
                                text: Translation.tr("Settings")
                            }
                        }
                        QuickToggleButton {
                            toggled: false
                            buttonIcon: "power_settings_new"
                            onClicked: {
                                GlobalStates.sessionOpen = true;
                            }
                            StyledToolTip {
                                text: Translation.tr("Session")
                            }
                        }
                    }
                }

                StyledFlickable {
                    id: bodyScroll
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentWidth: width
                    contentHeight: bodyColumn.implicitHeight
                    // a scroll set while the column was taller stays past its end; bring it back in
                    onContentHeightChanged: root.clampScroll(bodyScroll)
                    onHeightChanged: root.clampScroll(bodyScroll)

                    ColumnLayout {
                        id: bodyColumn
                        width: bodyScroll.width - (bodyScroll.ScrollBar.vertical?.visible ? 10 : 0)
                        spacing: sidebarPadding

                        CcMainPage {
                            id: headPage
                            Layout.fillWidth: true
                            brightnessMonitor: root.brightnessMonitor
                            onOpenPage: name => root.showModule(name)
                        }
                        // what the tiles leave, never under a third of the card: past that the whole column scrolls
                        Item {
                            objectName: "nc-room"
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.max(bodyScroll.height - headPage.height - bodyColumn.spacing, Math.min(notesScroll.contentHeight, card.height / 3))

                            StyledFlickable {
                                id: notesScroll
                                anchors.fill: parent
                                clip: true
                                contentWidth: width
                                contentHeight: notifications.implicitHeight
                                onContentHeightChanged: root.clampScroll(notesScroll)
                                onHeightChanged: root.clampScroll(notesScroll)

                                NotificationCenter {
                                    id: notifications
                                    width: notesScroll.width - (notesScroll.ScrollBar.vertical?.visible ? 10 : 0)
                                }
                            }
                            CcScrollTint {
                                view: notesScroll
                                value: root.scheme.subtext
                            }
                        }
                    }
                }
                CcScrollTint {
                    view: bodyScroll
                    value: root.scheme.subtext
                }
            }
        }

        SidebarDrawer {
            id: drawerView
            shown: root.drawer.length > 0
            onDismissed: root.drawer = ""
            title: root.titles[root.drawerPage] ?? ""
            // Every page named, and an unknown one draws nothing. A default branch
            // here silently opened whichever page it named instead.
            sourceComponent: {
                switch (root.drawerPage) {
                case "display": return displayPage;
                case "battery": return batteryPage;
                case "edit": return editPage;
                }
                return null;
            }
        }
    }

    Component {
        id: displayPage
        CcPadded {
            CcDisplayPage {
                anchors.fill: parent
            }
        }
    }

    Component {
        id: batteryPage
        CcPadded {
            CcBatteryPage {
                anchors.fill: parent
            }
        }
    }

    Component {
        id: editPage
        CcPadded {
            CcEditPage {
                anchors.fill: parent
            }
        }
    }
}
