import qs.modules.common
import qs.modules.common.widgets
import qs.modules.koompi.controlCenter
import QtQuick
import QtQuick.Layouts
import Quickshell

// no fill of its own: it slides over the card's glass, and the page under it is cut at its left edge
Item {
    id: root
    property string title
    property alias sourceComponent: body.sourceComponent
    property bool shown: false
    property alias backButton: backButton
    signal dismissed
    readonly property var scheme: root.QsWindow.window?.scheme ?? CcMetrics.theme

    property real dragX: 0
    // what the page asks for with its header, so the card can be as tall while it is open
    readonly property real natural: 3 * Appearance.spacing.normal + backButton.implicitHeight + (body.item?.implicitHeight ?? 0)

    width: parent?.width ?? 0
    height: parent?.height ?? 0
    x: (shown ? 0 : width) + dragX
    visible: x < width

    Behavior on x {
        enabled: !dragHandler.active
        animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
    }

    // Drag right to go back. A handler, not a MouseArea, so it only takes the
    // grab once the pointer has travelled: taps still reach the toggles.
    DragHandler {
        id: dragHandler
        target: null
        yAxis.enabled: false
        onActiveTranslationChanged: root.dragX = Math.max(0, activeTranslation.x)
        onActiveChanged: {
            if (active) {
                root.dragX = 0;
                return;
            }
            if (root.dragX > root.width / 4) root.dismissed();
            root.dragX = 0;
        }
    }

    MouseArea {
        anchors.fill: parent
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Appearance.spacing.normal
        spacing: Appearance.spacing.normal

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            spacing: Appearance.spacing.normal

            RippleButton {
                id: backButton
                objectName: "drawer-back"
                implicitWidth: 32
                implicitHeight: 32
                buttonRadius: 16
                colBackgroundHover: root.scheme.target.element
                colRipple: root.scheme.target.elementActive
                onClicked: root.dismissed()
                contentItem: MaterialSymbol {
                    anchors.centerIn: parent
                    iconSize: 20
                    color: root.scheme.fg
                    text: "arrow_back"
                }
                focusScheme: root.scheme
            }
            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.pixelSize.larger
                color: root.scheme.fg
                text: root.title
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            Loader {
                id: body
                anchors.fill: parent
                active: root.visible
            }
        }
    }

    // Topmost, but deaf to every other button, so it costs the content nothing.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.BackButton
        onClicked: root.dismissed()
    }
}
