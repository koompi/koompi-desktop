import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets

/**
 * Everything that is on and may be forgotten, each light only while it is on, in
 * one fixed order: recording, microphone in use, mic muted, keep awake, Do Not
 * Disturb, dictation. Each is its own hit area; a click turns the mode off or the
 * mute undone, and the lights that only report (recording, mic in use) do nothing.
 * Night light and a muted speaker have no light: the screen and the silence say so.
 */
GridLayout {
    id: root
    // the colours of the surface it is drawn on: the bar's glass may be the other tone (BarScheme)
    readonly property BarScheme barScheme: root.QsWindow.window?.barScheme ?? ownBarScheme
    BarScheme {
        id: ownBarScheme
    }

    // the dimmest the recording light pulses to: as dim as keeps its colour 3:1 on the faintest ground this bar's text is
    // drawn on, solid or glass and either tone, and never under 0.65, past which the pulse reads as a blink
    readonly property real trough: root.barScheme.trough(root.barScheme.target.error,
        root.barScheme.faintest(!(root.QsWindow.window?.barGlass ?? null)), 0.65)

    property real realSpacing: Appearance.spacing.large
    property color color: root.barScheme.fg
    property bool vertical: false
    readonly property var tooltipEdges: (!Config.options.bar.bottom && !Config.options.bar.vertical) ? Edges.Bottom : Edges.Top

    // a Kiri dictation is running: its session is connected to the shell (Dictation), and a Kiri that dies takes the
    // connection with it. The island's peek shows a session; the light shows it only while the island does not (the
    // island open, another peek in front for a moment, or a session the shell left to Kiri's own pill), so the session
    // is on one surface of the shell at a time.
    readonly property bool dictating: Dictation.running

    rowSpacing: 0
    columnSpacing: 0
    columns: root.vertical ? 1 : 16
    // a hidden layout hides its children, so this reads their flags, not its own size
    visible: root.children.some(c => c.reveal)

    // the bar's keys (BarKeys): each light that is on, Enter doing what its click does
    function keyStops(): var {
        return root.children.filter(c => c.reveal && c.toggle).map(c => ({
                    "name": "mode:" + c.objectName,
                    "item": c,
                    "press": c.toggle
                }));
    }

    component ModeIndicator: Revealer {
        id: indicator
        required property string icon
        required property string tooltip
        property var toggle: null
        property bool pulse: false
        property color iconColor: root.color

        vertical: root.vertical
        // clipped only while it opens or closes: the bar's ring stands outside the glyph
        clip: indicator.width < glyph.width || indicator.height < glyph.height
        Layout.alignment: root.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
        Layout.rightMargin: (reveal && !root.vertical) ? root.realSpacing : 0
        Layout.bottomMargin: (reveal && root.vertical) ? root.realSpacing : 0
        Behavior on Layout.rightMargin {
            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
        }
        Behavior on Layout.bottomMargin {
            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
        }

        MaterialSymbol {
            id: glyph
            text: indicator.icon
            iconSize: Appearance.font.pixelSize.larger
            color: indicator.iconColor

            // A light that does not move reads as an icon.
            SequentialAnimation on opacity {
                running: indicator.pulse && indicator.reveal && !Appearance.reduceMotion
                loops: Animation.Infinite
                // stopped mid-pulse, by Reduce Motion or the light going out, it is lit in full again
                onRunningChanged: if (!running) glyph.opacity = 1
                NumberAnimation { to: root.trough; duration: 700; easing.type: Easing.InOutQuad }
                NumberAnimation { to: 1.0; duration: 700; easing.type: Easing.InOutQuad }
            }

            MouseArea {
                id: indicatorHover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: indicator.toggle ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: if (indicator.toggle) indicator.toggle()
            }
            BarKeyRing {
                target: indicator
                inset: 6
            }
            PopupToolTip {
                extraVisibleCondition: indicatorHover.containsMouse
                anchorEdges: root.tooltipEdges
                text: indicator.tooltip
            }
        }
    }

    ModeIndicator {
        objectName: "modeRecording"
        reveal: ScreenRecording.active
        icon: "screen_record"
        iconColor: root.barScheme.error
        pulse: true
        tooltip: Translation.tr("Screen recording is on. Click to stop")
        // record.sh stops a running recording itself
        toggle: () => Quickshell.execDetached([Directories.recordScriptPath])
    }
    ModeIndicator {
        objectName: "modeMicInUse"
        reveal: Privacy.micActive && !root.dictating
        icon: "mic"
        tooltip: Translation.tr("An app is using the microphone. Click for sound settings")
        toggle: () => GlobalStates.toggleSidebarRightOn("sound")
    }
    ModeIndicator {
        objectName: "modeMicMuted"
        reveal: Audio.source?.audio?.muted ?? false
        icon: "mic_off"
        tooltip: Translation.tr("Microphone is muted. Click to unmute")
        toggle: () => Audio.toggleMicMute()
    }
    ModeIndicator {
        objectName: "modeKeepAwake"
        reveal: Idle.inhibit
        icon: "coffee"
        tooltip: Translation.tr("Keep awake is on. Click to turn it off")
        toggle: () => Idle.toggleInhibit()
    }
    ModeIndicator {
        objectName: "modeDoNotDisturb"
        reveal: Notifications.silent
        icon: "do_not_disturb_on"
        tooltip: Translation.tr("Do Not Disturb is on. Click to turn it off")
        toggle: () => Notifications.silent = false
    }
    ModeIndicator {
        objectName: "modeDictation"
        reveal: root.dictating && !Dictation.shown
        // a live microphone is a recording, in the recording light's colour; its own glyph tells it from an app's mic
        icon: "speech_to_text"
        iconColor: root.barScheme.error
        tooltip: Translation.tr("Kiri is listening. Click to stop and paste")
        // What the hotkey does when pressed again: stop, transcribe, paste.
        toggle: () => Quickshell.execDetached(["kiri", "voice"])
    }
}
