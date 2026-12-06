import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick

// The column's one field: what is typed goes to the grid's place as a ranked list. A sigil's scope is named at its
// right end, so Super+V and Super+. say where they went.
Item {
    id: root

    required property var scheme
    property bool active: false
    readonly property alias input: searchInput

    signal edited(string text)
    signal pressed(var event)

    MaterialSymbol {
        id: searchIcon
        anchors {
            left: parent.left
            leftMargin: Appearance.spacing.normal
            verticalCenter: parent.verticalCenter
        }
        text: "search"
        iconSize: Appearance.font.pixelSize.larger
        color: root.scheme.subtext
    }

    StyledText {
        id: scopeLabel
        anchors {
            right: parent.right
            rightMargin: Appearance.spacing.normal
            verticalCenter: parent.verticalCenter
        }
        visible: root.active && LauncherSearch.activeScopeLabel !== ""
        text: LauncherSearch.activeScopeLabel
        color: root.scheme.subtext
        font.pixelSize: Appearance.font.pixelSize.smaller
    }

    StyledTextInput {
        id: searchInput
        objectName: "launchpadSearch"
        anchors {
            left: searchIcon.right
            leftMargin: Appearance.spacing.normal
            right: scopeLabel.visible ? scopeLabel.left : parent.right
            rightMargin: Appearance.spacing.normal
            verticalCenter: parent.verticalCenter
        }
        focus: true
        clip: true
        selectByMouse: true
        color: root.scheme.fg
        font.pixelSize: Appearance.font.pixelSize.normal
        selectionColor: root.scheme.accent
        selectedTextColor: root.scheme.onAccent
        onTextChanged: root.edited(text)

        StyledText {
            anchors.fill: parent
            visible: searchInput.text.length === 0
            text: Translation.tr("Search")
            color: root.scheme.subtext
            font.pixelSize: Appearance.font.pixelSize.normal
            elide: Text.ElideRight
        }

        Keys.onPressed: event => root.pressed(event)
    }
}
