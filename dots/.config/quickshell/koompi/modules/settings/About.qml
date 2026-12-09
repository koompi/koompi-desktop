import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.modules.common
import qs.modules.common.widgets

ContentPage {
    forceWidth: true

    // A link in the page's words: Tab reaches it and Enter or Space opens it, as a click does
    component LinkText: StyledText {
        id: link
        required property string url
        font.pixelSize: Appearance.font.pixelSize.normal
        textFormat: Text.MarkdownText
        activeFocusOnTab: true
        Accessible.role: Accessible.Link
        Accessible.name: link.url
        onLinkActivated: target => Qt.openUrlExternally(target)
        Keys.onPressed: event => {
            if ([Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(event.key) && (event.modifiers & ~Qt.KeypadModifier) === Qt.NoModifier) {
                if (!event.isAutoRepeat)
                    Qt.openUrlExternally(link.url);
                event.accepted = true;
            }
        }
        PointingHandLinkHover {}
        FocusRing {
            anchors.margins: -Appearance.spacing.small
            radius: Appearance.rounding.small
        }
    }

    ContentSection {
        icon: "box"
        title: Translation.tr("Distro")
        
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 20
            Layout.topMargin: 10
            Layout.bottomMargin: 10
            IconImage {
                implicitSize: 80
                // KOOMPI logo is theme-adaptive: white on dark, navy on light
                source: Quickshell.iconPath(Appearance.m3colors.darkmode ? "koompi" : "koompi-light")
            }
            ColumnLayout {
                Layout.alignment: Qt.AlignVCenter
                // spacing: 10
                StyledText {
                    text: SystemInfo.distroName
                    font.pixelSize: Appearance.font.pixelSize.title
                }
                LinkText {
                    url: SystemInfo.homeUrl
                    text: SystemInfo.homeUrl
                    visible: SystemInfo.homeUrl.length > 0
                }
            }
        }

        Flow {
            Layout.fillWidth: true
            spacing: 5

            RippleButtonWithIcon {
                materialIcon: "auto_stories"
                mainText: Translation.tr("Documentation")
                onClicked: {
                    Qt.openUrlExternally(SystemInfo.documentationUrl)
                }
            }
            RippleButtonWithIcon {
                materialIcon: "support"
                mainText: Translation.tr("Help & Support")
                onClicked: {
                    Qt.openUrlExternally(SystemInfo.supportUrl)
                }
            }
            RippleButtonWithIcon {
                materialIcon: "bug_report"
                mainText: Translation.tr("Report a Bug")
                onClicked: {
                    Qt.openUrlExternally(SystemInfo.bugReportUrl)
                }
            }
            RippleButtonWithIcon {
                materialIcon: "policy"
                materialIconFill: false
                mainText: Translation.tr("Privacy Policy")
                onClicked: {
                    Qt.openUrlExternally(SystemInfo.privacyPolicyUrl)
                }
            }
            
        }

    }
    ContentSection {
        icon: "folder_managed"
        title: Translation.tr("Desktop")

        ColumnLayout {
            Layout.fillWidth: true
            Layout.topMargin: 10
            Layout.bottomMargin: 10
            spacing: 4
            StyledText {
                text: Translation.tr("KOOMPI Desktop")
                font.pixelSize: Appearance.font.pixelSize.title
            }
            StyledText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: Translation.tr("Free software, GPL-3.0")
                font.pixelSize: Appearance.font.pixelSize.normal
            }
            StyledText {
                objectName: "uptimeRow"
                text: Translation.tr("Up for %1").arg(DateTime.uptime.replace(/,/g, "").replace(/(\d+)d/, "$1 d").replace(/(\d+)h/, "$1 h").replace(/(\d+)m/, "$1 min"))
                font.pixelSize: Appearance.font.pixelSize.normal
                color: Appearance.colors.colSubtext
            }
            LinkText {
                url: "https://github.com/koompi/koompi-desktop"
                text: url
            }
            LinkText {
                Layout.maximumWidth: parent.width
                wrapMode: Text.Wrap
                url: "https://github.com/end-4/dots-hyprland"
                text: Translation.tr("Started from %1 by end-4, with thanks").arg("[illogical-impulse](https://github.com/end-4/dots-hyprland)")
            }
        }

        Flow {
            Layout.fillWidth: true
            spacing: 5

            RippleButtonWithIcon {
                materialIcon: "auto_stories"
                mainText: Translation.tr("Documentation")
                onClicked: {
                    Qt.openUrlExternally("https://github.com/koompi/koompi-desktop")
                }
            }
            RippleButtonWithIcon {
                materialIcon: "adjust"
                materialIconFill: false
                mainText: Translation.tr("Issues")
                onClicked: {
                    Qt.openUrlExternally("https://github.com/koompi/koompi-desktop/issues")
                }
            }
            RippleButtonWithIcon {
                materialIcon: "forum"
                mainText: Translation.tr("Discussions")
                onClicked: {
                    Qt.openUrlExternally("https://github.com/koompi/koompi-desktop/discussions")
                }
            }
            RippleButtonWithIcon {
                materialIcon: "favorite"
                mainText: Translation.tr("Support end-4")
                onClicked: {
                    Qt.openUrlExternally("https://github.com/sponsors/end-4")
                }
            }

            
        }
    }
}
