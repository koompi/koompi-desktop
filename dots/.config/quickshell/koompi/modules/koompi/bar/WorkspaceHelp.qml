import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

/**
 * The workspace strip explaining itself, once, on a first run: a bar popup under the
 * workspaces widget, on the bar's surface and clamped to its screen like the others.
 *
 * Its own marker file rather than the first-run one: `first_run.txt` is written
 * the moment the shell greets you, so anything keyed to it has already missed
 * its chance. This one is written when the hint is dismissed, which is what
 * "never again after it is dismissed" asks for.
 */
StyledPopup {
    id: root

    // The workspaces widget, used to place the hint under it.
    property Item target
    hoverTarget: root.target
    // dismissed by its own button and nothing else: no click on the strip pins it, none outside closes it
    clickToShow: false

    readonly property string superKey: Config.options.cheatsheet.superKey || "􀀀"
    readonly property string markerPath: FileUtils.trimFileProtocol(`${Directories.state}/user/workspace_help_seen.txt`)
    // Shown only once the marker is known to be missing, so a slow or failed
    // read leaves the desktop as it was rather than popping a hint at someone
    // who has seen it.
    property bool dismissed: true

    active: Config.options.windows.workspaceHelp && !root.dismissed && root.target !== null

    readonly property Item gotIt: gotItButton

    function dismiss() {
        root.dismissed = true;
        root.marker.setText("Workspace hint shown and dismissed.\n");
    }

    // Named, or the popup's `contentItem` default property swallows it.
    property FileView marker: FileView {
        path: Qt.resolvedUrl(root.markerPath)
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                root.dismissed = false;
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: Appearance.spacing.small

        StyledPopupHeaderRow {
            icon: "grid_view"
            label: Translation.tr("These are your workspaces")
        }

        StyledText {
            // about fifty characters a line, a paragraph read at a glance
            Layout.maximumWidth: 340
            wrapMode: Text.Wrap
            color: root.scheme.subtext
            font.pixelSize: Appearance.font.pixelSize.small
            text: Translation.tr("Each one holds its own set of windows, so you can keep work in one and everything else in another.")
        }

        RowLayout {
            Layout.topMargin: Appearance.spacing.hairline
            spacing: Appearance.spacing.small

            StyledText {
                color: root.scheme.subtext
                font.pixelSize: Appearance.font.pixelSize.small
                text: Translation.tr("Next one:")
            }
            KeyboardKey {
                key: root.superKey
                borderColor: root.scheme.element
                keyColor: "transparent"
                textColor: root.scheme.fg
            }
            StyledText {
                color: root.scheme.subtext
                font.pixelSize: Appearance.font.pixelSize.small
                text: "+"
            }
            KeyboardKey {
                key: Translation.tr("Page Down")
                borderColor: root.scheme.element
                keyColor: "transparent"
                textColor: root.scheme.fg
            }
            StyledText {
                Layout.fillWidth: true
                color: root.scheme.subtext
                font.pixelSize: Appearance.font.pixelSize.small
                text: Translation.tr("or scroll here")
            }
        }

        DialogButton {
            id: gotItButton
            Layout.alignment: Qt.AlignRight
            Layout.topMargin: Appearance.spacing.small
            buttonText: Translation.tr("Got it")
            colBackground: root.scheme.target.elementActive
            colBackgroundHover: root.actionHover
            colRipple: root.scheme.target.elementActive
            colEnabled: root.scheme.target.fg
            onClicked: root.dismiss()

            // a stop of the bar's keys while the hint is up (BarContent): they press it from the bar
            BarKeyRing {
                z: 1
                radius: gotItButton.buttonEffectiveRadius
            }
        }
    }
}
