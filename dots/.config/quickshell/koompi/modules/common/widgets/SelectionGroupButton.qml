import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.services
import qs.modules.common
import qs.modules.common.widgets

GroupButton {
    id: root
    horizontalPadding: 12
    verticalPadding: 8
    bounce: false
    property string buttonIcon
    property bool leftmost: false
    property bool rightmost: false
    leftRadius: (toggled || leftmost) ? (height / 2) : Appearance.rounding.unsharpenmore
    rightRadius: (toggled || rightmost) ? (height / 2) : Appearance.rounding.unsharpenmore
    // a segmented control: a quiet track, the chosen segment raised one step
    colBackground: Appearance.colors.colSelectionTrack
    colBackgroundHover: Appearance.colors.colSelectionTrackHover
    colBackgroundActive: Appearance.colors.colSelectionTrackActive
    colBackgroundToggled: Appearance.colors.colSelected
    colBackgroundToggledHover: Appearance.colors.colSelectedHover
    colBackgroundToggledActive: Appearance.colors.colSelectedActive

    contentItem: RowLayout {
        spacing: 4 * (root.buttonText?.length > 0)

        // the icon turns green when selected; a chip with no icon of its own shows a check then,
        // so the state never rests on the plate's step alone
        Loader {
            Layout.alignment: Qt.AlignVCenter
            active: (root.buttonIcon && root.buttonIcon.length > 0) || root.toggled
            visible: active
            sourceComponent: Item {
                implicitWidth: materialSymbol.implicitWidth
                MaterialSymbol {
                    id: materialSymbol
                    anchors.centerIn: parent
                    text: root.buttonIcon || "check"
                    iconSize: Appearance.font.pixelSize.larger
                    color: root.toggled ? Appearance.colors.colSelectedAccent : Appearance.colors.colOnSelectionTrack
                }
            }
        }

        Item {
            implicitWidth: root.buttonText?.length > 0 ? textItem.implicitWidth : 0
            implicitHeight: textMetrics.height // Force height to that of regular text

            TextMetrics {
                id: textMetrics
                font.family: Appearance.font.family.main
                text: "Abc"
            }

            StyledText {
                id: textItem
                anchors.centerIn: parent
                color: root.toggled ? Appearance.colors.colOnSelected : Appearance.colors.colOnSelectionTrack
                font.variableAxes: root.toggled ? Appearance.font.variableAxes.title : (textItem.shouldUseNumberFont ? ({}) : Appearance.font.variableAxes.main)
                text: root.buttonText
            }
        }
    }
}
