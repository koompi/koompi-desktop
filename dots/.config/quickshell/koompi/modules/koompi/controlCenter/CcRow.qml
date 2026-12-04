import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell

Item {
    id: root

    property string icon
    property string title
    property string detail
    property bool hasToggle: true
    property bool toggled: false
    property bool hasDetail: false
    // a row with choices: a click opens its list, and the on/off is the switch at its right end
    property bool expandable: false
    property bool expanded: false
    property bool hasSwitch: false
    // a grid tile: its plate brightens when on, and the icon disc is the switch of a row with choices
    property bool tile: false
    // shown when it exists here and More has not folded it away
    property bool available: true
    property bool folded: false
    // its place in the grid, in cells from the top left; -1 off the grid
    property int cell: -1
    readonly property var scheme: root.QsWindow.window?.scheme ?? CcMetrics.theme
    // a lit icon sits in the panel's own fill: on a lit plate the flipped accents fall under 3:1
    readonly property color hole: root.QsWindow.window?.fill ?? root.scheme.surface
    property string onWord: Translation.tr("On")
    property string offWord: Translation.tr("Off")
    property bool activateOpens: !hasToggle || expandable
    readonly property string stateWord: !hasToggle ? "" : toggled ? onWord : offWord
    property alias trailing: trailingRow.data

    // one eased number each for on and for the pointer: the plate, the disc and the icon move together
    property real lit: root.hasToggle && root.toggled ? 1 : 0
    property real hot: area.containsMouse ? 1 : 0
    Behavior on lit {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }
    Behavior on hot {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }

    signal activated
    signal opened

    function activate(): void {
        if (activateOpens)
            root.opened();
        else
            root.activated();
    }

    visible: root.available && !root.folded
    Layout.fillWidth: true
    implicitHeight: Math.max(root.tile ? CcMetrics.tileHeight : CcMetrics.rowHeight, words.implicitHeight + 2 * Appearance.spacing.small)
    activeFocusOnTab: true
    opacity: enabled ? 1 : 0.5

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            root.activate();
            event.accepted = true;
        } else if (event.key === Qt.Key_Right && !root.tile && (root.hasDetail || root.expandable)) {
            root.opened();
            event.accepted = true;
        }
    }

    Rectangle {
        objectName: "plate"
        anchors.fill: parent
        radius: Appearance.rounding.normal
        color: root.scheme.blend(root.scheme.element, root.scheme.elementActive, (root.tile ? root.lit : 0) + root.hot / 2)
    }
    CcFocusRing {
        scheme: root.scheme
        radius: Appearance.rounding.normal
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activate()
    }

    RowLayout {
        anchors {
            fill: parent
            leftMargin: Appearance.spacing.normal
            rightMargin: Appearance.spacing.normal
        }
        spacing: root.tile ? Appearance.spacing.small : Appearance.spacing.normal

        Rectangle {
            id: plate
            objectName: root.hasSwitch && root.tile ? root.objectName + "-switch" : ""
            readonly property bool tabOnly: true
            activeFocusOnTab: root.hasSwitch && root.tile
            Accessible.role: Accessible.CheckBox
            Accessible.name: root.title
            Accessible.checked: root.toggled
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                    root.activated();
                    event.accepted = true;
                }
            }
            Layout.preferredWidth: CcMetrics.plate
            Layout.preferredHeight: CcMetrics.plate
            // a disc when off, a rounded square when on: the shape says it too
            radius: width / 2 + (Appearance.rounding.small - width / 2) * root.lit
            color: root.scheme.blend(root.scheme.element, root.hole, root.lit)

            CcFocusRing {
                scheme: root.scheme
                radius: plate.radius
            }

            MouseArea {
                anchors.fill: parent
                enabled: root.hasSwitch && root.tile
                cursorShape: Qt.PointingHandCursor
                onClicked: root.activated()
            }

            MaterialSymbol {
                objectName: "icon"
                anchors.centerIn: parent
                iconSize: 22
                fill: root.lit
                color: ColorUtils.mix(root.scheme.accent, root.scheme.fg, root.lit)
                text: root.icon
            }
        }

        ColumnLayout {
            id: words
            Layout.fillWidth: true
            spacing: 0
            // a long name takes a second line before it is cut
            StyledText {
                objectName: "title"
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.pixelSize.small
                font.weight: Font.DemiBold
                color: root.scheme.fg
                text: root.title
            }
            StyledText {
                objectName: "detail"
                Layout.fillWidth: true
                visible: text.length > 0
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.pixelSize.smaller
                // a lit plate is lighter or darker by a step: the second line goes to the text colour to keep 4.5:1
                color: root.scheme.blend(root.scheme.subtext, root.scheme.fg, root.tile ? root.lit : 0)
                text: root.detail.length > 0 || !root.tile ? root.detail : root.stateWord
            }
        }

        RowLayout {
            id: trailingRow
            spacing: Appearance.spacing.small
        }

        StyledText {
            objectName: "state"
            visible: root.hasToggle && !root.hasSwitch && !root.tile
            font.pixelSize: Appearance.font.pixelSize.small
            font.weight: root.toggled ? Font.Bold : Font.Normal
            color: root.toggled ? root.scheme.fg : root.scheme.subtext
            text: root.stateWord
        }

        CcSwitch {
            objectName: root.objectName + "-switch"
            visible: root.hasSwitch && !root.tile
            checked: root.toggled
            label: root.title
            onFlipped: root.activated()
        }

        MaterialSymbol {
            visible: root.hasDetail || root.expandable
            iconSize: 20
            color: root.scheme.subtext
            text: root.expandable ? (root.expanded ? "expand_less" : "expand_more") : "chevron_right"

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
