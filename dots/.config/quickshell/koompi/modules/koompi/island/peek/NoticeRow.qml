import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.koompi.island

// A notification in the peek: its app's icon and name, one line, and "+N" for the ones behind it. No buttons: the
// click is the peek's. A newer one takes the place of this one on one fade, the whole row together.
Item {
    id: root

    required property IslandScheme scheme
    // PeekSpecs.notice's "notice", or null
    property var notice: null
    readonly property var shown: fade.shown
    readonly property real fadeOpacity: fade.opacity
    readonly property int more: root.shown?.more ?? 0
    readonly property string picture: root.shown?.image ? "image" : root.shown?.appIcon ? "icon" : "glyph"

    IslandFade {
        id: fade
        value: root.notice
    }

    RowLayout {
        anchors {
            fill: parent
            leftMargin: Appearance.spacing.large
            rightMargin: Appearance.spacing.large
        }
        spacing: Appearance.spacing.normal
        opacity: fade.opacity

        // the picture the list shows for it: its image (notify-send -i, a sender's photo), else its app's icon, else a
        // glyph for its words
        Item {
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: Appearance.font.pixelSize.huge
            implicitHeight: Appearance.font.pixelSize.huge

            ClippingRectangle {
                anchors.fill: parent
                visible: root.picture === "image"
                radius: Appearance.rounding.full
                color: "transparent"

                // no fade of its own: it comes in with the row
                Image {
                    anchors.fill: parent
                    source: root.picture === "image" ? root.shown.image : ""
                    sourceSize: Qt.size(width * (root.QsWindow.window?.devicePixelRatio ?? 1), height * (root.QsWindow.window?.devicePixelRatio ?? 1))
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                }
            }

            IconImage {
                anchors.fill: parent
                visible: root.picture === "icon"
                asynchronous: true
                source: root.picture === "icon" ? Quickshell.iconPath(root.shown.appIcon, "image-missing") : ""
            }

            MaterialSymbol {
                anchors.centerIn: parent
                visible: root.picture === "glyph"
                text: root.shown?.symbol ?? ""
                fill: 1
                iconSize: Appearance.font.pixelSize.larger
                color: root.scheme.fg
            }
        }

        StyledText {
            Layout.alignment: Qt.AlignVCenter
            // the app's name gives way to the line first
            Layout.maximumWidth: root.width / 3
            visible: text.length > 0
            text: root.shown?.app ?? ""
            textFormat: Text.PlainText
            elide: Text.ElideRight
            maximumLineCount: 1
            font.pixelSize: Appearance.font.pixelSize.small
            color: root.scheme.subtext
        }

        StyledText {
            objectName: "noticeLine"
            Layout.alignment: Qt.AlignVCenter
            Layout.fillWidth: true
            text: root.shown?.text ?? ""
            textFormat: Text.PlainText
            elide: Text.ElideRight
            maximumLineCount: 1
            font.pixelSize: Appearance.font.pixelSize.small
            color: root.scheme.fg
        }

        StyledText {
            objectName: "noticeMore"
            Layout.alignment: Qt.AlignVCenter
            visible: root.more > 0
            text: Translation.tr("+%1").arg(root.more)
            font.pixelSize: Appearance.font.pixelSize.small
            font.features: ({ "tnum": 1 })
            color: root.scheme.subtext
        }
    }
}
