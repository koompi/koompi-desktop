import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell

// one line: the icon names the slider, the number says where it is
Item {
    id: root

    property string icon
    property string title
    property real value: 0
    property bool hasDetail: false
    readonly property var scheme: root.QsWindow.window?.scheme ?? CcMetrics.theme

    signal moved(real value)
    signal opened

    function step(delta: real): void {
        root.moved(Math.max(0, Math.min(1, bar.value + delta)));
    }

    Layout.fillWidth: true
    implicitHeight: CcMetrics.rowHeight
    activeFocusOnTab: true
    Accessible.role: Accessible.Slider
    Accessible.name: root.title

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Left || event.key === Qt.Key_Right) {
            root.step(event.key === Qt.Key_Left ? -0.05 : 0.05);
            event.accepted = true;
        } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) && root.hasDetail) {
            root.opened();
            event.accepted = true;
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: Appearance.rounding.normal
        color: root.scheme.element
    }
    CcFocusRing {
        scheme: root.scheme
        radius: Appearance.rounding.normal
    }

    RowLayout {
        anchors {
            fill: parent
            leftMargin: Appearance.spacing.normal
            rightMargin: Appearance.spacing.normal
        }
        spacing: Appearance.spacing.small

        Rectangle {
            Layout.preferredWidth: CcMetrics.plate
            Layout.preferredHeight: CcMetrics.plate
            radius: width / 2
            color: root.scheme.element
            MaterialSymbol {
                anchors.centerIn: parent
                iconSize: 22
                color: root.scheme.fg
                text: root.icon
            }
        }

        StyledSlider {
            id: bar
            Layout.fillWidth: true
            configuration: StyledSlider.Configuration.S
            stopIndicatorValues: []
            focusPolicy: Qt.NoFocus
            highlightColor: root.scheme.accent
            handleColor: root.scheme.accent
            // a groove of the panel's own fill: an element track on the row's plate left the flipped accents under 3:1
            trackColor: root.QsWindow.window?.fill ?? root.scheme.surface
            value: root.value
            onMoved: root.moved(value)
        }

        StyledText {
            id: percent
            objectName: "percent"
            // the widest number, so the slider does not jump as it changes
            Layout.preferredWidth: Math.ceil(wide.advanceWidth)
            horizontalAlignment: Text.AlignRight
            font.pixelSize: Appearance.font.pixelSize.small
            font.weight: Font.DemiBold
            font.features: {
                "tnum": 1
            }
            color: root.scheme.fg
            // the fill's own value: a move the device has not answered, or drops, would leave the two apart
            text: `${Math.round(bar.value * 100)}%`

            TextMetrics {
                id: wide
                font: percent.font
                text: "100%"
            }
        }

        MaterialSymbol {
            visible: root.hasDetail
            iconSize: 20
            color: root.scheme.subtext
            text: "chevron_right"
            MouseArea {
                anchors {
                    fill: parent
                    margins: -8
                }
                cursorShape: Qt.PointingHandCursor
                onClicked: root.opened()
            }
        }
    }
}
