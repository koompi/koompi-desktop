import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

/**
 * Which model answers, chosen without leaving the chat. The list comes in
 * through `models` and the choice goes out through `picked`, so the component
 * knows nothing about the Ai singleton and a probe can drive it with three
 * fake rows. Up/Down move the highlight, Enter takes it, Escape and a click
 * outside close it (the owner listens for `dismissed`). Down past the last
 * model reaches "Add a provider", which takes the keys and the ring.
 */
FocusScope {
    id: root

    // [{ id, name, description, auth }]; auth "chatgpt" is a model on the ChatGPT plan
    property var models: []
    property string currentId: ""
    // currentId is the model Automatic routes to; the mark goes on Automatic's own row, listed first
    property bool autoPicked: (Persistent.states?.ai?.model ?? "") === "auto"
    readonly property string checkedId: root.autoPicked && root.indexOf("auto") >= 0 ? "auto" : root.currentId
    property int selectedIndex: -1
    property real maxHeight: 260
    readonly property int rowCount: rows.count
    readonly property Item providersRow: addProvider
    // A reveal asked for before the list had a size; retried when it gets one.
    property int pendingReveal: -1
    // Where the pointer last was, in the picker's own coordinates. The list
    // scrolling under a resting pointer re-hovers a row without moving it.
    property point lastPointer: Qt.point(-1, -1)

    signal picked(string id)
    signal dismissed()
    signal providersRequested() // the last row: a cloud model is added in Settings, not here

    implicitHeight: sheet.implicitHeight
    Accessible.role: Accessible.List
    Accessible.name: Translation.tr("Which model answers")

    function indexOf(id) {
        for (let i = 0; i < root.models.length; i++) {
            if (root.models[i].id === id)
                return i;
        }
        return -1;
    }

    function rowAt(index) {
        return rows.itemAt(index);
    }

    // the rows, then Add a provider as one more: on it the keys and the ring leave the list's highlight for that row
    function moveSelection(step) {
        const next = Math.min(root.models.length, Math.max(0, root.selectedIndex + step));
        root.selectedIndex = next;
        if (next === root.models.length) {
            addProvider.forceActiveFocus(Qt.TabFocusReason);
            return;
        }
        if (addProvider.activeFocus)
            root.focusFirst(Qt.BacktabFocusReason);
        root.revealRow(next);
    }

    function activateSelected() {
        if (root.selectedIndex === root.models.length)
            root.providersRequested();
        else if (root.selectedIndex >= 0 && root.selectedIndex < root.models.length)
            root.picked(root.models[root.selectedIndex].id);
    }

    // the scope would hand the keys straight back to the add row if it were still its focus
    function focusFirst(reason) {
        addProvider.focus = false;
        root.forceActiveFocus(reason ?? Qt.TabFocusReason);
    }

    // Keep the highlighted row inside the viewport when the list is taller than
    // the sheet allows. On the first open the layouts may not have been polished
    // yet (a row past the first still sits at y 0, the list has no height), so
    // the reveal stays pending and runs again from the geometry that lands last.
    function revealRow(index) {
        const row = rows.itemAt(index);
        if (!row)
            return;
        if (row.height === 0 || list.height === 0 || (index > 0 && row.y === 0)) {
            root.pendingReveal = index;
            return;
        }
        root.pendingReveal = -1;
        if (row.y < list.contentY)
            list.contentY = row.y;
        else if (row.y + row.height > list.contentY + list.height)
            list.contentY = row.y + row.height - list.height;
    }

    function retryReveal() {
        if (root.visible && root.pendingReveal >= 0)
            root.revealRow(root.pendingReveal);
    }

    function rowInView(index) {
        const row = rows.itemAt(index);
        return !!row && row.y >= list.contentY && row.y + row.height <= list.contentY + list.height;
    }

    // Hover selects only when the pointer itself moved: the same point seen
    // again is the list scrolling underneath it after an arrow key.
    function noteHover(index, point) {
        if (point.x === root.lastPointer.x && point.y === root.lastPointer.y)
            return;
        root.lastPointer = point;
        // the keys follow the highlight back from Add a provider, so there is one mark
        if (addProvider.activeFocus)
            root.focusFirst(Qt.MouseFocusReason);
        root.selectedIndex = index;
    }

    // A Connections block, not `onVisibleChanged`: the owner sets its own
    // onVisibleChanged on the instance (to hand focus over), and an instance
    // handler replaces the component's, which would leave the highlight unseeded.
    Connections {
        target: root
        function onVisibleChanged() {
            if (!root.visible)
                return;
            root.selectedIndex = Math.max(0, root.indexOf(root.checkedId));
            root.pendingReveal = root.selectedIndex;
            Qt.callLater(root.revealRow, root.selectedIndex);
        }
    }

    // Focus moving elsewhere (a Tab out, a click in the composer, the window
    // closing) counts as a click outside.
    onActiveFocusChanged: {
        if (!root.activeFocus && root.visible)
            root.dismissed();
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Up) {
            root.moveSelection(-1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Down) {
            root.moveSelection(1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            root.activateSelected();
            event.accepted = true;
        } else if (event.key === Qt.Key_Escape) {
            root.dismissed();
            event.accepted = true;
        }
    }

    Rectangle {
        id: sheet
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
        }
        color: Appearance.colors.colLayer2
        radius: Appearance.rounding.normal
        implicitHeight: sheetColumn.implicitHeight + 12 * 2
        clip: true

        ColumnLayout {
            id: sheetColumn
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: 12
            }
            spacing: 4

            RowLayout {
                Layout.fillWidth: true
                StyledText {
                    Layout.fillWidth: true
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: Appearance.colors.colOnLayer2
                    text: Translation.tr("Which model answers")
                }
                RippleButton {
                    implicitWidth: 24
                    implicitHeight: 24
                    buttonRadius: Appearance.rounding.full
                    focusPolicy: Qt.NoFocus
                    Accessible.name: Translation.tr("Close")
                    contentItem: MaterialSymbol {
                        anchors.centerIn: parent
                        text: "close"
                        horizontalAlignment: Text.AlignHCenter
                        iconSize: Appearance.font.pixelSize.larger
                        color: Appearance.colors.colOnSurfaceVariant
                    }
                    onClicked: root.dismissed()
                }
            }

            StyledText {
                visible: root.models.length === 0
                Layout.fillWidth: true
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colOnSurfaceVariant
                text: Translation.tr("No models to choose from")
            }

            Flickable {
                id: list
                Layout.fillWidth: true
                implicitHeight: Math.min(rowColumn.implicitHeight, root.maxHeight)
                contentHeight: rowColumn.implicitHeight
                contentWidth: width
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                onHeightChanged: root.retryReveal()
                onContentHeightChanged: root.retryReveal()

                ColumnLayout {
                    id: rowColumn
                    width: list.width
                    spacing: 2

                    Repeater {
                        id: rows
                        model: root.models
                        delegate: RippleButton {
                            id: row
                            required property var modelData
                            required property int index
                            readonly property bool isCurrent: row.modelData.id === root.checkedId
                            readonly property bool selected: root.selectedIndex === row.index
                            readonly property bool usesPlan: (row.modelData.auth ?? "") === "chatgpt"

                            Layout.fillWidth: true
                            implicitHeight: rowContent.implicitHeight + 6 * 2
                            buttonRadius: Appearance.rounding.small
                            focusPolicy: Qt.NoFocus
                            colBackground: selected ? Appearance.colors.colLayer2Hover : "transparent"
                            colBackgroundHover: Appearance.colors.colLayer2Hover
                            Accessible.role: Accessible.ListItem
                            Accessible.name: row.isCurrent ? Translation.tr("%1, current").arg(row.modelData.name) : row.modelData.name
                            Accessible.description: row.modelData.description ?? ""
                            Accessible.selected: row.selected
                            onYChanged: root.retryReveal()
                            onHeightChanged: root.retryReveal()

                            contentItem: RowLayout {
                                id: rowContent
                                spacing: 8

                                MaterialSymbol {
                                    Layout.leftMargin: 4
                                    text: "check"
                                    opacity: row.isCurrent ? 1 : 0
                                    iconSize: Appearance.font.pixelSize.larger
                                    color: Appearance.colors.colOnLayer2
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0
                                    StyledText {
                                        Layout.fillWidth: true
                                        font.pixelSize: Appearance.font.pixelSize.small
                                        font.weight: row.isCurrent ? Font.DemiBold : Font.Normal
                                        color: Appearance.m3colors.m3onSurface
                                        elide: Text.ElideRight
                                        text: row.modelData.name
                                    }
                                    StyledText {
                                        Layout.fillWidth: true
                                        visible: text.length > 0
                                        font.pixelSize: Appearance.font.pixelSize.smallest
                                        color: Appearance.colors.colOnSurfaceVariant
                                        elide: Text.ElideRight
                                        // a plan model is paid for by the sign-in, not a key; say so where it is picked
                                        text: row.usesPlan ? Translation.tr("Using ChatGPT plan") : (row.modelData.description ?? "")
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.NoButton
                                hoverEnabled: true
                                onPositionChanged: mouse => root.noteHover(row.index, row.mapToItem(root, mouse.x, mouse.y))
                            }
                            onClicked: root.picked(row.modelData.id)
                        }
                    }
                }
            }

            // Without it the list is only what is already set up, and a remote
            // model has no way in from where people look for one.
            RippleButton {
                id: addProvider
                objectName: "addProvider"
                Layout.fillWidth: true
                implicitHeight: addContent.implicitHeight + 6 * 2
                buttonRadius: Appearance.rounding.small
                focusPolicy: Qt.NoFocus
                colBackground: "transparent"
                colBackgroundHover: Appearance.colors.colLayer2Hover
                Accessible.name: Translation.tr("Add a provider")
                onClicked: root.providersRequested()

                contentItem: RowLayout {
                    id: addContent
                    spacing: 8

                    MaterialSymbol {
                        Layout.leftMargin: 4
                        text: "add"
                        iconSize: Appearance.font.pixelSize.larger
                        color: Appearance.colors.colOnLayer2
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        StyledText {
                            Layout.fillWidth: true
                            font.pixelSize: Appearance.font.pixelSize.small
                            color: Appearance.colors.colOnLayer2
                            text: Translation.tr("Add a provider")
                        }
                        StyledText {
                            Layout.fillWidth: true
                            font.pixelSize: Appearance.font.pixelSize.smallest
                            color: Appearance.colors.colOnSurfaceVariant
                            elide: Text.ElideRight
                            text: Translation.tr("ChatGPT plan, an API key or your own server")
                        }
                    }
                }
            }
        }
    }
}
