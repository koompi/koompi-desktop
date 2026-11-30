pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import "ask.js" as AskJs

// The languages trans knows, filtered as you type. Enter takes the highlighted one, Escape goes back.
FocusScope {
    id: root

    property var languages: []
    property bool withDetect: false
    property string current: ""
    signal chosen(string code)
    signal dismissed

    readonly property var shown: {
        const list = AskJs.filterLanguages(root.languages, filter.text);
        if (!root.withDetect || filter.text.trim().length > 0)
            return list;
        return [{ "code": "auto", "name": Translation.tr("Detect language"), "own": "" }, ...list];
    }

    function begin(): void {
        filter.text = "";
        const at = root.shown.findIndex(l => l.code === root.current);
        list.currentIndex = Math.max(0, at);
        list.positionViewAtIndex(list.currentIndex, ListView.Center);
        filter.forceActiveFocus();
    }

    function take(): void {
        const hit = root.shown[list.currentIndex];
        if (hit)
            root.chosen(hit.code);
    }

    RowLayout {
        id: filterRow
        width: root.width
        spacing: Appearance.spacing.normal

        MaterialSymbol {
            Layout.leftMargin: Appearance.spacing.small
            text: "search"
            iconSize: Appearance.font.pixelSize.normal
            color: Appearance.colors.colSubtext
        }

        StyledTextInput {
            id: filter
            objectName: "languageFilter"
            Layout.fillWidth: true
            focus: true
            clip: true
            selectByMouse: true
            color: Appearance.colors.colOnLayer0
            font.pixelSize: Appearance.font.pixelSize.small
            onTextChanged: list.currentIndex = 0
            onAccepted: root.take()
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
                    const step = event.key === Qt.Key_Down ? 1 : -1;
                    list.currentIndex = Math.max(0, Math.min(root.shown.length - 1, list.currentIndex + step));
                    list.positionViewAtIndex(list.currentIndex, ListView.Contain);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Escape) {
                    root.dismissed();
                    event.accepted = true;
                }
            }

            StyledText {
                anchors.fill: parent
                visible: filter.text.length === 0
                text: Translation.tr("Search languages")
                color: Appearance.colors.colSubtext
                font.pixelSize: Appearance.font.pixelSize.small
                elide: Text.ElideRight
            }
        }
    }

    StyledListView {
        id: list
        y: filterRow.height + Appearance.spacing.small
        width: root.width
        height: Math.max(0, root.height - y)
        clip: true
        spacing: 0
        popin: false
        animateAppearance: false
        model: root.shown
        currentIndex: 0

        delegate: RippleButton {
            id: row
            required property var modelData
            required property int index
            width: ListView.view.width
            implicitHeight: label.implicitHeight + 2 * Appearance.spacing.small
            buttonRadius: Appearance.rounding.verysmall
            focusPolicy: Qt.NoFocus
            toggled: row.index === list.currentIndex
            colBackground: "transparent"
            colBackgroundHover: Appearance.colors.colBarElementBackground
            colBackgroundToggled: Appearance.colors.colBarElementBackgroundActive
            colBackgroundToggledHover: Appearance.colors.colBarElementBackgroundActive
            colRipple: Appearance.colors.colBarElementBackgroundActive
            colRippleToggled: Appearance.colors.colBarElementBackgroundActive
            onClicked: root.chosen(row.modelData.code)

            contentItem: RowLayout {
                spacing: Appearance.spacing.normal

                StyledText {
                    id: label
                    Layout.leftMargin: Appearance.spacing.small
                    text: row.modelData.name
                    color: Appearance.colors.colOnLayer0
                    font.pixelSize: Appearance.font.pixelSize.small
                }
                StyledText {
                    Layout.fillWidth: true
                    visible: row.modelData.own !== row.modelData.name
                    text: row.modelData.own
                    color: Appearance.colors.colSubtext
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    elide: Text.ElideRight
                }
                MaterialSymbol {
                    Layout.rightMargin: Appearance.spacing.small
                    visible: row.modelData.code === root.current
                    text: "check"
                    iconSize: Appearance.font.pixelSize.normal
                    color: Appearance.colors.colPrimary
                }
            }
        }
    }
}
