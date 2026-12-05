pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import Qt5Compat.GraphicalEffects
import qs.services
import qs.modules.common
import qs.modules.common.widgets

Item {
    id: row

    required property SystemTrayItem item
    required property BarScheme scheme
    property bool keyHighlighted: false
    // the list's keys (SysTrayList): the item holding them, and the part of this row Tab is on, 1 Pin and 2 Menu
    property Item keys: null
    property int keyPart: 0
    property bool menuColumn: true
    // the side of the list away from the bar, where a tip covers no row
    property int tipEdges: Edges.Right

    readonly property bool selected: hover.hovered || row.keyHighlighted
    // an app that quits leaves its row for a turn with no item
    readonly property string name: row.item ? TrayService.titleForItem(row.item) : ""

    signal triggered
    signal menuRequested
    signal pinRequested
    signal entered

    implicitHeight: 36 // the tray menu's row (SysTrayMenu)
    implicitWidth: content.implicitWidth + content.anchors.leftMargin + content.anchors.rightMargin

    Rectangle {
        anchors.fill: parent
        visible: row.selected
        radius: Appearance.rounding.verysmall
        color: row.scheme.elementActive
    }

    // on the row, so its own buttons keep it highlighted
    HoverHandler {
        id: hover
        onHoveredChanged: if (hover.hovered)
            row.entered()
    }

    MouseArea {
        objectName: "rowArea"
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: event => {
            if (event.button === Qt.RightButton)
                row.menuRequested();
            else
                row.triggered();
        }
    }

    RowLayout {
        id: content
        anchors {
            fill: parent
            leftMargin: Appearance.spacing.small * 2
            rightMargin: Appearance.spacing.small
        }
        spacing: Appearance.spacing.normal

        Item {
            implicitWidth: 20 // the bar's tray icon
            implicitHeight: 20

            // hidden until read, so a glyph never flashes in a colour made for another panel
            IconImage {
                id: icon
                objectName: "rowIcon"
                anchors.fill: parent
                source: row.item?.icon ?? ""
                visible: icon.status !== Image.Error && sampler.reading !== null && !sampler.reading.glyph
            }
            TrayIconSampler {
                id: sampler
                anchors.fill: icon
                image: icon
                source: String(row.item?.icon ?? "")
            }
            // a glyph's one flat colour is no identity of its own: it takes the list's ink
            ColorOverlay {
                objectName: "rowGlyph"
                anchors.fill: icon
                source: icon
                visible: icon.status !== Image.Error && sampler.reading?.glyph === true
                color: row.scheme.fg
            }
            // Qt caches a failed lookup for the life of the process (SysTrayItem)
            MaterialSymbol {
                anchors.centerIn: parent
                visible: icon.status === Image.Error
                text: "extension"
                iconSize: parent.height
                color: row.scheme.fg
            }
        }

        StyledText {
            objectName: "rowName"
            Layout.fillWidth: true
            Layout.maximumWidth: 220 // a long name elides before the list fills a small screen
            text: row.name
            color: row.scheme.fg
            elide: Text.ElideRight
        }

        RowButton {
            id: pinButton
            objectName: "rowPin"
            part: 1
            glyph: "push_pin"
            tip: Translation.tr("Pin")
            onClicked: row.pinRequested()
        }

        // a row with no menu keeps the menu's room, so the pins stand in one column
        Item {
            visible: row.menuColumn
            implicitWidth: menuButton.implicitWidth
            implicitHeight: menuButton.implicitHeight

            RowButton {
                id: menuButton
                objectName: "rowMenu"
                part: 2
                anchors.fill: parent
                visible: row.item?.hasMenu ?? false
                glyph: "more_vert"
                tip: Translation.tr("Menu")
                onClicked: row.menuRequested()
            }
        }
    }

    component RowButton: RippleButton {
        id: button
        property string glyph
        property string tip
        property int part: 0

        // the list's keys are on the list, not here: Tab's part wears the ring
        focusRing: false
        FocusRing {
            control: row.keys ?? button
            active: row.keys !== null && row.keyPart === button.part
            scheme: row.scheme
            radius: height / 2
        }

        implicitWidth: Appearance.sizes.baseBarHeight - Appearance.spacing.small * 3
        implicitHeight: implicitWidth
        padding: 0
        buttonRadius: Appearance.rounding.full
        colBackground: "transparent"
        // ripplebutton eases its own background: it takes the scheme's target, not its fade
        colBackgroundHover: row.scheme.target.hover
        colRipple: row.scheme.pressed

        contentItem: MaterialSymbol {
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: button.glyph
            iconSize: Appearance.font.pixelSize.larger
            color: row.selected ? row.scheme.fg : row.scheme.subtext
        }
    }

    // beside the row, outside the list: above its button it lay on the next row's buttons
    PopupToolTip {
        objectName: "rowTip"
        text: pinButton.hovered ? pinButton.tip : menuButton.hovered ? menuButton.tip : ""
        extraVisibleCondition: text.length > 0
        anchorEdges: row.tipEdges
    }
}
