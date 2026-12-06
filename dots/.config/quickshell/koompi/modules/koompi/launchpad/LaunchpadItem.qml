import qs.modules.common
import qs.modules.common.widgets
import QtQuick

// One app on the card: its icon on the plate every app icon has, its name under it on up to two lines. The selected
// app sits on the bar's neutral plate; picked by a key, it wears a ring in the card's text colour too.
Item {
    id: root

    property var entry
    required property var scheme
    property real iconSize: 56
    property bool selected: false
    property bool ringed: false
    property bool launching: false
    property bool dimmed: false
    // the card's pages are at rest (LaunchpadPager): a tip shows only then, so it is placed where it stays
    property bool still: true

    signal activated
    signal hovered

    opacity: root.dimmed ? 0.35 : 1
    Behavior on opacity {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }

    Rectangle {
        id: plate
        anchors.fill: parent
        anchors.margins: 2
        radius: Appearance.rounding.small
        color: root.scheme.elementActive
        opacity: root.selected ? 1 : 0
        Behavior on opacity {
            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
        }
    }

    // the keyboard's place, not a second plate
    Rectangle {
        objectName: "launchpadRing"
        anchors.fill: plate
        radius: plate.radius
        visible: root.selected && root.ringed
        color: "transparent"
        border.width: 2
        border.color: root.scheme.fg
    }

    Item {
        id: iconBox
        anchors.horizontalCenter: parent.horizontalCenter
        y: Appearance.spacing.normal
        width: root.iconSize
        height: root.iconSize

        AppIconPlate {
            id: icon
            anchors.fill: parent
            iconName: root.entry?.icon ?? ""
            label: root.entry?.name ?? ""
            size: root.iconSize
            // The plate is the theme's, white in light mode and dark grey in dark. The bar's glass can go the other way
            // (dark over a dark wallpaper in light mode), and a lit tile on it is a tile on a tile, so there the icon
            // goes bare, as the bar's own icons are; the rest of the time the plates keep the grid even. An app with no
            // icon keeps its plate, which carries its letter (`resolved` reads the same bare or plated).
            bare: (root.scheme.fg.hslLightness > 0.5) !== Appearance.m3colors.darkmode && icon.resolved
            // Shrinks under the spinner rather than hiding, so the tile still says which app is starting.
            scale: root.launching ? 0.62 : (mouseArea.pressed ? 0.92 : 1)
            opacity: root.launching ? 0.55 : 1

            Behavior on scale {
                animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
            }
            Behavior on opacity {
                animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
            }
        }

        Loader {
            anchors.centerIn: parent
            active: root.launching
            sourceComponent: MaterialLoadingIndicator {
                implicitSize: root.iconSize
                loading: true
            }
        }
    }

    // Two lines before it elides, broken between words where it can: a long German compound or a Khmer name takes
    // the second line rather than an ellipsis.
    StyledText {
        id: label
        objectName: "launchpadName"
        anchors {
            top: iconBox.bottom
            topMargin: Appearance.spacing.small
            left: parent.left
            right: parent.right
            leftMargin: Appearance.spacing.small
            rightMargin: Appearance.spacing.small
        }
        horizontalAlignment: Text.AlignHCenter
        text: root.entry?.name ?? ""
        wrapMode: Text.Wrap
        maximumLineCount: 2
        elide: Text.ElideRight
        color: root.scheme.fg
        font.pixelSize: Appearance.font.pixelSize.smaller
    }

    // the chosen app's whole name, when the two lines cut it
    LaunchpadTip {
        objectName: "launchpadTip"
        text: root.entry?.name ?? ""
        extraVisibleCondition: false
        alternativeVisibleCondition: root.selected && label.truncated && root.still
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: root.hovered()
        onClicked: root.activated()
    }
}
