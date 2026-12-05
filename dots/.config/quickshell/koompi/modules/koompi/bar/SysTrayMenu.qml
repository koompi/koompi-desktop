pragma ComponentBehavior: Bound

import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell

PopupWindow {
    id: root
    required property QsMenuHandle trayItemMenuHandle
    property string trayItemId: ""
    // the opener's: the list's glass and colours, or the bar's
    property BarScheme scheme: ownScheme
    property color fill: "transparent"
    // a popup is blurred through the window under it, not from the wallpaper as the bar's layers are, so its
    // glass is as dense as its faintest text needs over anything: white under light text, black under dark;
    // each tone's need, carried across a turn of the bar on its scheme's own progress
    readonly property real tint: {
        const need = s => s.tintOver([{ "mean": s.lightText ? 1 : 0, "sd": 0 }], root.fill.a);
        return need(ownScheme) + (need(otherScheme) - need(ownScheme)) * root.scheme.tone;
    }
    readonly property color surface: ColorUtils.applyAlpha(root.fill.a > 0 ? root.fill : root.scheme.glass, root.tint)

    signal menuClosed
    signal menuOpened(qsWindow: var) // Correct type is QsWindow, but QML does not like that

    BarScheme {
        id: ownScheme
    }
    BarScheme {
        id: otherScheme
        flipped: true
    }

    color: "transparent"
    // room between the menu and what it hangs from: flush under the bar from a tray icon
    property real padding: Appearance.sizes.elevationMargin

    implicitHeight: {
        let result = 0;
        for (let child of stackView.children) {
            result = Math.max(child.implicitHeight, result);
        }
        return result + popupBackground.padding * 2 + root.padding * 2;
    }
    implicitWidth: {
        let result = 0;
        for (let child of stackView.children) {
            result = Math.max(child.implicitWidth, result);
        }
        return result + popupBackground.padding * 2 + root.padding * 2;
    }

    function open() {
        root.visible = true;
        root.menuOpened(root);
    }

    function close() {
        root.visible = false;
        while (stackView.depth > 1)
            stackView.pop();
        root.menuClosed();
    }

    // By key, from whichever window holds the keys (SysTray for an icon on the bar, SysTrayList beside the list): Up
    // and Down choose an entry, Enter or Space takes it, Right opens a submenu, Left and Escape come back out of one.
    // At the top level Left and Escape are the opener's to answer, so they return false.
    property Item keyItem: null
    // opened by key: the first entry is chosen
    property bool keyOpened: false

    // the chosen entry's text, for the tests: an app's entry, or the menu's own Pin and Back rows by name
    function keyLabel(): string {
        return root.keyItem?.menuEntry?.text ?? root.keyItem?.objectName ?? "";
    }

    function keyEntries(): var {
        const out = [];
        for (const child of stackView.currentItem?.children ?? []) {
            const entry = child.keyHighlighted !== undefined ? child : child.item;
            if (entry && entry.keyHighlighted !== undefined && entry.visible && entry.enabled)
                out.push(entry);
        }
        return out;
    }

    function moveKey(step: int): void {
        const all = root.keyEntries();
        if (all.length === 0)
            return;
        const at = all.indexOf(root.keyItem);
        root.keyItem = all[at < 0 ? (step > 0 ? 0 : all.length - 1) : (at + step + all.length) % all.length];
    }

    function keyBack(): bool {
        if (stackView.depth <= 1)
            return false;
        stackView.pop();
        root.chooseFirst();
        return true;
    }

    // the first entry, past a submenu's Back, which Left and Escape already are
    function chooseFirst(): void {
        root.keyItem = null;
        root.moveKey(1);
        if (root.keyItem?.objectName === "trayMenuBack")
            root.moveKey(1);
    }

    function handleKey(key: int): bool {
        const entry = root.keyEntries().includes(root.keyItem) ? root.keyItem : null;
        if (key === Qt.Key_Up || key === Qt.Key_Down)
            root.moveKey(key === Qt.Key_Up ? -1 : 1);
        else if (key === Qt.Key_Escape || key === Qt.Key_Left)
            return root.keyBack();
        else if (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space || key === Qt.Key_Right) {
            const into = entry?.menuEntry?.hasChildren ?? false;
            if (!entry || (key === Qt.Key_Right && !into))
                return true;
            (entry.releaseAction ?? entry.downAction)();
            if (into)
                Qt.callLater(root.chooseFirst);
        }
        return true;
    }

    onVisibleChanged: {
        if (root.visible && root.keyOpened)
            Qt.callLater(root.chooseFirst);
        if (!root.visible)
            root.keyItem = null;
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.BackButton | Qt.RightButton
        onPressed: event => {
            if ((event.button === Qt.BackButton || event.button === Qt.RightButton) && stackView.depth > 1)
                stackView.pop();
        }

        Rectangle {
            id: popupBackground
            objectName: "trayMenuGlass"
            readonly property real padding: 4 // the bar menus' (GlobalMenuPopup)
            anchors {
                left: parent.left
                right: parent.right
                verticalCenter: Config.options.bar.vertical ? parent.verticalCenter : undefined
                top: Config.options.bar.vertical ? undefined : Config.options.bar.bottom ? undefined : parent.top
                bottom: Config.options.bar.vertical ? undefined : Config.options.bar.bottom ? parent.bottom : undefined
                margins: root.padding
            }

            color: root.surface
            radius: Appearance.rounding.small
            border.width: 1
            border.color: root.scheme.lightText ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.16)
            clip: true

            // the glass is there at once, as the bar's menus: hyprland blurs no pixel under 0.2 alpha
            implicitWidth: stackView.implicitWidth + popupBackground.padding * 2
            implicitHeight: stackView.implicitHeight + popupBackground.padding * 2

            Behavior on implicitHeight {
                animation: Appearance.animation.elementResize.numberAnimation.createObject(this)
            }
            Behavior on implicitWidth {
                animation: Appearance.animation.elementResize.numberAnimation.createObject(this)
            }

            StackView {
                id: stackView
                anchors {
                    fill: parent
                    margins: popupBackground.padding
                }
                pushEnter: NoAnim {}
                pushExit: NoAnim {}
                popEnter: NoAnim {}
                popExit: NoAnim {}

                implicitWidth: currentItem.implicitWidth
                implicitHeight: currentItem.implicitHeight

                initialItem: SubMenu {
                    handle: root.trayItemMenuHandle
                }
            }
        }
    }

    // ripplebutton eases its own background: it takes where the scheme goes, not its fade
    component MenuButton: RippleButton {
        id: menuButton
        // chosen by key (handleKey): the hover veil, as a menu row is
        property bool keyHighlighted: root.keyItem === menuButton
        buttonRadius: popupBackground.radius - popupBackground.padding
        horizontalPadding: 12
        implicitWidth: contentItem.implicitWidth + horizontalPadding * 2
        implicitHeight: 36
        colBackground: ColorUtils.transparentize(root.scheme.target.hover, menuButton.keyHighlighted ? 0 : 1)
        colBackgroundHover: root.scheme.target.hover
        colRipple: root.scheme.pressed
    }

    component NoAnim: Transition {
        NumberAnimation {
            duration: 0
        }
    }

    component SubMenu: ColumnLayout {
        id: submenu
        required property QsMenuHandle handle
        property bool isSubMenu: false
        property bool shown: false
        readonly property bool pinShown: root.trayItemId.length > 0 && stackView.depth === 1
        opacity: shown ? 1 : 0

        Behavior on opacity {
            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
        }

        Component.onCompleted: shown = true
        StackView.onActivating: shown = true
        StackView.onDeactivating: shown = false
        StackView.onRemoved: destroy()

        QsMenuOpener {
            id: menuOpener
            menu: submenu.handle
        }

        spacing: 0

        Loader {
            Layout.fillWidth: true
            visible: submenu.isSubMenu
            active: visible
            sourceComponent: MenuButton {
                id: backButton
                objectName: "trayMenuBack"
                downAction: () => stackView.pop()

                contentItem: RowLayout {
                    anchors {
                        verticalCenter: parent.verticalCenter
                        left: parent.left
                        right: parent.right
                        leftMargin: backButton.horizontalPadding
                        rightMargin: backButton.horizontalPadding
                    }
                    spacing: 8
                    MaterialSymbol {
                        iconSize: 20
                        text: "chevron_left"
                        color: root.scheme.fg
                    }
                    StyledText {
                        Layout.fillWidth: true
                        text: Translation.tr("Back")
                        font.pixelSize: Appearance.font.pixelSize.smallie
                        color: root.scheme.fg
                    }
                }
            }
        }
        MenuButton {
            id: pinEntry
            objectName: "trayMenuPin"
            Layout.fillWidth: true

            visible: submenu.pinShown
            releaseAction: () => TrayService.togglePin(root.trayItemId);

            contentItem: RowLayout {
                anchors {
                    verticalCenter: parent.verticalCenter
                    left: parent.left
                    right: parent.right
                    leftMargin: pinEntry.horizontalPadding
                    rightMargin: pinEntry.horizontalPadding
                }
                spacing: 8

                MaterialSymbol {
                    iconSize: 18
                    text: "push_pin"
                    color: root.scheme.fg
                }

                StyledText {
                    Layout.fillWidth: true
                    text: TrayService.isPinned(root.trayItemId) ? Translation.tr("Unpin") : Translation.tr("Pin")
                    font.pixelSize: Appearance.font.pixelSize.smallie
                    color: root.scheme.fg
                }
            }
        }

        // only under the pin row: with none it would open on a line
        Rectangle {
            objectName: "trayMenuRule"
            visible: submenu.pinShown
            Layout.fillWidth: true
            implicitHeight: 1
            color: root.scheme.separator
            Layout.topMargin: 4
            Layout.bottomMargin: 4
        }

        Repeater {
            id: menuEntriesRepeater
            property bool iconColumnNeeded: {
                for (let i = 0; i < menuOpener.children.values.length; i++) {
                    if (menuOpener.children.values[i].icon.length > 0)
                        return true;
                }
                return false;
            }
            property bool specialInteractionColumnNeeded: {
                for (let i = 0; i < menuOpener.children.values.length; i++) {
                    if (menuOpener.children.values[i].buttonType !== QsMenuButtonType.None)
                        return true;
                }
                return false;
            }
            model: menuOpener.children
            delegate: SysTrayMenuEntry {
                id: trayEntry
                required property QsMenuEntry modelData
                keyHighlighted: root.keyItem === trayEntry
                forceIconColumn: menuEntriesRepeater.iconColumnNeeded
                forceSpecialInteractionColumn: menuEntriesRepeater.specialInteractionColumnNeeded
                menuEntry: modelData
                scheme: root.scheme

                buttonRadius: popupBackground.radius - popupBackground.padding

                onDismiss: root.close()
                onOpenSubmenu: handle => {
                    stackView.push(subMenuComponent.createObject(null, {
                        handle: handle,
                        isSubMenu: true
                    }));
                }
            }
        }
    }

    Component {
        id: subMenuComponent
        SubMenu {}
    }
}
