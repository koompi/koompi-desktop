pragma ComponentBehavior: Bound

import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

/**
 * A login that tries another compositor (koompi-session, $KOOMPI_TRIAL): "Keep this desktop?" with the seconds that
 * are left, on every screen, and after a yes a way back for as long as the login lasts.
 *
 * Only a click answers. Somebody in front of a black screen presses keys, Enter first, so the question takes no
 * keyboard focus and there is no IPC for it. koompi-session has the clock and acts on the answer.
 */
Scope {
    id: root

    readonly property string trial: Quickshell.env("KOOMPI_TRIAL") ?? ""
    property int left: -1
    property bool kept: false
    property bool leaving: false
    readonly property bool asking: !root.kept && root.left >= 0

    function say(answer: string): void {
        answerFile.setText(`${answer}\n`);
    }
    function keep(): void {
        root.kept = true;
        root.say("keep");
    }

    FileView {
        path: `${root.trial}.left`
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const said = text().trim();
            if (said === "kept") root.kept = true;
            else if (/^\d+$/.test(said)) root.left = Number(said);
        }
    }
    FileView {
        id: answerFile
        path: `${root.trial}.answer`
        preload: false
        printErrors: false
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: question
            required property ShellScreen modelData
            objectName: "trialQuestion"
            screen: question.modelData
            visible: root.asking || root.leaving
            onBackingWindowVisibleChanged: if (question.backingWindowVisible && root.asking) root.say("asked")
            color: "transparent"
            WlrLayershell.namespace: "quickshell:trial"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            anchors.top: true
            margins.top: Appearance.sizes.barHeight + Appearance.spacing.normal
            implicitWidth: card.width + Appearance.sizes.elevationMargin * 2
            implicitHeight: card.height + Appearance.sizes.elevationMargin * 2
            mask: Region { item: card }

            StyledRectangularShadow { target: card }
            Rectangle {
                id: card
                anchors.centerIn: parent
                width: 400
                height: content.implicitHeight + Appearance.spacing.large * 2
                radius: Appearance.rounding.large
                color: Appearance.m3colors.m3surfaceContainerHigh

                ColumnLayout {
                    id: content
                    anchors.fill: parent
                    anchors.margins: Appearance.spacing.large
                    spacing: Appearance.spacing.normal

                    WindowDialogTitle {
                        Layout.fillWidth: true
                        text: root.leaving ? Translation.tr("Go back to your usual desktop?") : Translation.tr("Keep this desktop?")
                    }
                    WindowDialogParagraph {
                        objectName: "trialText"
                        Layout.fillWidth: true
                        text: root.leaving ? Translation.tr("It closes everything you have open here.")
                            : Translation.tr("If you don't click, your usual desktop comes back in %1 seconds. It closes what you have opened since.").arg(root.left)
                    }
                    RowLayout {
                        Layout.alignment: Qt.AlignRight
                        spacing: Appearance.spacing.small

                        DialogButton {
                            objectName: "trialBack"
                            buttonText: Translation.tr("Go back")
                            onClicked: root.say("back")
                        }
                        DialogButton {
                            objectName: "trialKeep"
                            buttonText: root.leaving ? Translation.tr("Stay") : Translation.tr("Keep it")
                            colBackground: Appearance.colors.colPrimary
                            colBackgroundHover: Appearance.colors.colPrimaryHover
                            colEnabled: Appearance.colors.colOnPrimary
                            onClicked: root.leaving ? root.leaving = false : root.keep()
                        }
                    }
                }
            }
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: wayBack
            required property ShellScreen modelData
            objectName: "trialWayBack"
            screen: wayBack.modelData
            visible: root.kept && !root.leaving
            color: "transparent"
            WlrLayershell.namespace: "quickshell:trialWayBack"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            anchors {
                bottom: true
                right: true
            }
            implicitWidth: pill.width + Appearance.sizes.elevationMargin * 2
            implicitHeight: pill.height + Appearance.sizes.elevationMargin * 2
            mask: Region { item: pill }

            StyledRectangularShadow { target: pill }
            Rectangle {
                id: pill
                anchors.centerIn: parent
                width: button.implicitWidth
                height: button.implicitHeight
                radius: Appearance.rounding.full
                color: Appearance.m3colors.m3surfaceContainerHigh

                DialogButton {
                    id: button
                    objectName: "trialLeave"
                    anchors.fill: parent
                    buttonText: Translation.tr("Go back")
                    onClicked: root.leaving = true
                }
            }
        }
    }
}
