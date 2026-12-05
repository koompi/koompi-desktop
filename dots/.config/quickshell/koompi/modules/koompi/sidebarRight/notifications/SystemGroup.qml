import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.modules.koompi.controlCenter

// Notices from the machine itself, folded by summary: six identical rows are one row reading ×6.
Rectangle {
    id: root
    objectName: "nc-system"
    property bool expanded: false
    readonly property var rows: Notifications.systemRows
    readonly property var scheme: root.QsWindow.window?.scheme ?? CcMetrics.theme

    function clearAll() {
        root.rows.forEach(row => row.ids.forEach(id => Notifications.discardNotification(id)));
    }

    visible: rows.length > 0
    Layout.fillWidth: true
    implicitHeight: column.implicitHeight + Appearance.spacing.normal * 2
    radius: Appearance.rounding.normal
    color: root.scheme.element
    activeFocusOnTab: true

    // the group's keys are for the group itself: a key that comes up from one of its buttons is left alone, and
    // Delete on a row's button clears that row
    Keys.onPressed: event => {
        if (!root.activeFocus)
            return;
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            root.expanded = !root.expanded;
            event.accepted = true;
        } else if (event.key === Qt.Key_Delete || event.key === Qt.Key_Backspace) {
            root.clearAll();
            event.accepted = true;
        }
    }

    CcFocusRing {
        scheme: root.scheme
        radius: root.radius
    }

    ColumnLayout {
        id: column
        anchors.fill: parent
        anchors.margins: Appearance.spacing.normal
        spacing: Appearance.spacing.small

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small
            MaterialSymbol {
                iconSize: 18
                color: root.scheme.subtext
                text: "settings_suggest"
            }
            StyledText {
                Layout.fillWidth: true
                font.pixelSize: Appearance.font.pixelSize.small
                color: root.scheme.fg
                text: Translation.tr("System")
            }
            SmallButton {
                glyph: "close"
                tip: Translation.tr("Clear these")
                onClicked: root.clearAll()
            }
            SmallButton {
                glyph: "keyboard_arrow_down"
                tip: root.expanded ? Translation.tr("Show less") : Translation.tr("Show all")
                rotation: root.expanded ? 180 : 0
                onClicked: root.expanded = !root.expanded
            }
        }

        Repeater {
            model: root.expanded ? root.rows : root.rows.slice(0, 1)
            delegate: RowLayout {
                id: sysRow
                required property var modelData
                required property int index
                readonly property string label: modelData.summary + (modelData.count > 1 ? " ×" + modelData.count : "")
                objectName: "nc-sysrow-" + index
                Layout.fillWidth: true
                spacing: Appearance.spacing.normal

                Keys.onPressed: event => {
                    if (event.key !== Qt.Key_Delete && event.key !== Qt.Key_Backspace)
                        return;
                    sysRow.modelData.ids.forEach(id => Notifications.discardNotification(id));
                    event.accepted = true;
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    StyledText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        font.pixelSize: Appearance.font.pixelSize.small
                        color: root.scheme.fg
                        text: sysRow.label
                    }
                    StyledText {
                        Layout.fillWidth: true
                        visible: text.length > 0
                        elide: Text.ElideRight
                        maximumLineCount: root.expanded ? 3 : 1
                        wrapMode: root.expanded ? Text.Wrap : Text.NoWrap
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: root.scheme.subtext
                        text: sysRow.modelData.body
                    }
                }
                SmallButton { // a file: copy where it is
                    id: copyButton
                    objectName: "nc-syscopy-" + sysRow.index
                    property bool copied: false
                    visible: sysRow.modelData.path !== ""
                    glyph: copied ? "check" : "content_copy"
                    tip: Translation.tr("Copy path")
                    onClicked: {
                        Quickshell.clipboardText = sysRow.modelData.path;
                        copyButton.copied = true;
                        copiedTimer.restart();
                    }
                    Timer {
                        id: copiedTimer
                        interval: 1500
                        onTriggered: copyButton.copied = false
                    }
                }
                SmallButton { // a file: show it, selected, in the file manager
                    objectName: "nc-sysfolder-" + sysRow.index
                    visible: sysRow.modelData.path !== ""
                    glyph: "folder_open"
                    tip: Translation.tr("Show in folder")
                    onClicked: {
                        FileReveal.show(sysRow.modelData.path);
                        GlobalStates.sidebarRightOpen = false;
                    }
                }
                SmallButton {
                    visible: root.expanded
                    glyph: "close"
                    tip: Translation.tr("Clear")
                    onClicked: sysRow.modelData.ids.forEach(id => Notifications.discardNotification(id))
                }
            }
        }
    }

    component SmallButton: RippleButton {
        id: small
        property string glyph
        property string tip
        readonly property var scheme: small.QsWindow.window?.scheme ?? CcMetrics.theme
        implicitWidth: 30
        implicitHeight: 24
        buttonRadius: Appearance.rounding.full
        colBackgroundHover: small.scheme.target.element
        colRipple: small.scheme.target.elementActive
        focusScheme: small.scheme
        contentItem: MaterialSymbol {
            horizontalAlignment: Text.AlignHCenter
            iconSize: Appearance.font.pixelSize.normal
            color: small.scheme.fg
            text: small.glyph
        }
        StyledToolTip {
            text: parent.tip
        }
    }
}
