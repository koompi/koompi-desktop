import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs
import qs.services
import qs.modules.common
import qs.modules.koompi.island.pages.timer

// one peek at a time, and what raises them: volume, brightness, gamma, the volume warning, a koompi-osd line,
// a layout switch, a pomodoro phase, a notification, Kiri's dictation. Built with the island's Scope, so the osd
// targets and keys answer with no window.
Scope {
    id: root

    required property var island
    property var spec: null
    readonly property bool active: root.spec !== null
    // the bar's scroll strips and the screen corners close these by clearing osdVolumeOpen
    readonly property bool osdShowing: root.active && PeekSpecs.osdKinds.includes(root.spec.id)
    property string _layout: ""

    function show(next: var): void {
        root.spec = {
            "id": next?.id ?? "",
            "icon": next?.icon ?? "",
            "text": next?.text ?? "",
            "progress": next?.progress ?? -1,
            "duration": next?.duration ?? 0,
            "tone": next?.tone ?? "",
            "stays": next?.stays ?? false,
            "open": next?.open ?? null,
            "notice": next?.notice ?? null
        };
        hold.interval = root.spec.duration > 0 ? root.spec.duration : Config.options.osd.timeout;
        if (root.spec.stays)
            hold.stop();
        else
            hold.restart();
    }

    function cancel(): void {
        hold.stop();
        root.spec = null;
    }

    function volume(): void {
        // the warning outranks the level it has just put back
        if (root.spec?.id === "protection")
            return;
        const audio = Audio.sink?.audio ?? null;
        root.island.peek(PeekSpecs.volume(audio?.volume ?? 0, audio?.muted ?? false));
    }

    function hideOsd(): void {
        if (root.osdShowing)
            root.cancel();
    }

    onOsdShowingChanged: GlobalStates.osdVolumeOpen = root.osdShowing

    Timer {
        id: hold
        onTriggered: root.spec = null
    }

    // before Notices: when a peek ends, a dictation takes the island back before a waiting notice is shown
    DictationPeek {
        island: root.island
        host: root
    }

    Notices {
        island: root.island
        host: root
    }

    // the phase that began, and no notification beside it: only the island raises it, chip or no chip on any bar;
    // PomodoroLog lets each phase change through once and counts the focus lap that ended
    Connections {
        target: TimerService
        function onPomodoroBreakChanged() {
            if (TimerService.pomodoroRunning && Persistent.ready && PomodoroLog.phaseEnded())
                GlobalStates.islandPeekRequested(PomodoroLog.peekSpec());
        }
    }

    Connections {
        target: GlobalStates
        function onOsdVolumeOpenChanged() {
            if (!GlobalStates.osdVolumeOpen)
                root.hideOsd();
        }
    }

    Connections {
        target: Audio.sink?.audio ?? null
        function onVolumeChanged() {
            if (Audio.ready)
                root.volume();
        }
        function onMutedChanged() {
            if (Audio.ready)
                root.volume();
        }
    }

    Connections {
        target: Audio
        function onSinkProtectionTriggered(reason: string) {
            root.island.peek(PeekSpecs.protection(reason));
        }
    }

    Connections {
        target: Brightness
        function onBrightnessChanged() {
            const monitor = Brightness.getMonitorForScreen(root.island.focusedScreen());
            root.island.peek(PeekSpecs.brightness(monitor?.brightness ?? 0, Hyprsunset.temperatureActive));
        }
    }

    Connections {
        target: Hyprsunset
        function onGammaChangeAttempt() {
            root.island.peek(PeekSpecs.gamma(Hyprsunset.gamma));
        }
    }

    Connections {
        target: HyprlandXkb
        function onCurrentLayoutNameChanged() {
            const name = HyprlandXkb.currentLayoutName;
            // the first name is the layout the session started on, not a switch
            if (root._layout.length > 0 && name.length > 0 && name !== root._layout)
                root.island.peek(PeekSpecs.layout(name));
            root._layout = name;
        }
    }

    // koompi-osd and `koompi osd`; anything but "ok" reads as a shell older than the tool
    IpcHandler {
        target: "osd"

        function show(icon: string, message: string, progress: int, duration: int): string {
            root.island.peek(PeekSpecs.message(icon, message, progress, duration));
            return "ok";
        }

        function hide(): string {
            root.cancel();
            return "ok";
        }
    }

    IpcHandler {
        target: "osdVolume"

        function trigger(): void {
            root.volume();
        }

        function hide(): void {
            root.hideOsd();
        }

        function toggle(): void {
            if (root.osdShowing)
                root.cancel();
            else
                root.volume();
        }
    }

    GlobalShortcut {
        name: "osdVolumeTrigger"
        description: "Shows the volume in the island's peek"
        onPressed: root.volume()
    }

    GlobalShortcut {
        name: "osdVolumeHide"
        description: "Hides the island's peek of volume, brightness or a koompi osd line"
        onPressed: root.hideOsd()
    }
}
