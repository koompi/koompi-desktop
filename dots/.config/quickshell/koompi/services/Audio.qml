pragma Singleton
pragma ComponentBehavior: Bound
import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

/**
 * A nice wrapper for default Pipewire audio sink and source.
 */
Singleton {
    id: root

    // Misc props
    property bool ready: Pipewire.defaultAudioSink?.ready ?? false
    property PwNode sink: Pipewire.defaultAudioSink
    property PwNode source: Pipewire.defaultAudioSource
    readonly property real hardMaxValue: 2.00 // People keep joking about setting volume to 5172% so...
    property string audioTheme: Config.options.sounds.theme
    property real value: sink?.audio.volume ?? 0
    
    function friendlyDeviceName(node) {
        return (node.nickname || node.description || Translation.tr("Unknown"));
    }

    // Lists
    function correctType(node, isSink) {
        return (node.isSink === isSink) && node.audio
    }
    function devices(isSink) {
        return Pipewire.nodes.values.filter(node => {
            return root.correctType(node, isSink) && !node.isStream
        })
    }
    readonly property list<var> outputDevices: root.devices(true)
    readonly property list<var> inputDevices: root.devices(false)

    // apps: an output stream counts as playing while its link to a device runs, so a paused one drops out
    readonly property list<var> outputStreams: Pipewire.nodes.values.filter(node => node.type === PwNodeType.AudioOutStream)
    readonly property list<var> streamLinks: Pipewire.linkGroups.values.filter(group => group.source?.type === PwNodeType.AudioOutStream)
    readonly property list<var> playingStreams: {
        const out = [];
        for (const group of root.streamLinks) {
            if (group.state === PwLinkState.Active && group.target?.type === PwNodeType.AudioSink && !out.includes(group.source))
                out.push(group.source);
        }
        return out;
    }
    // one name per app, however many streams it plays
    readonly property list<string> playingApps: [...new Set(root.playingStreams.map(node => root.appName(node)))].filter(name => name)

    function appName(node): string {
        const props = node?.properties ?? {};
        return props["application.name"] || props["application.process.binary"] || node?.name || "";
    }
    function appStreams(name: string): list<var> {
        return root.playingStreams.filter(node => node.audio && root.appName(node) === name);
    }
    function appIcon(name: string): string {
        const props = root.appStreams(name)[0]?.properties ?? {};
        return props["application.icon-name"] || props["application.process.binary"] || name;
    }
    function setAppVolume(name: string, volume: real): void {
        for (const node of root.appStreams(name))
            node.audio.volume = volume;
    }
    function setAppMuted(name: string, muted: bool): void {
        for (const node of root.appStreams(name))
            node.audio.muted = muted;
    }

    // Signals
    signal sinkProtectionTriggered(string reason);

    function toggleMicMute() {
        Audio.source.audio.muted = !Audio.source.audio.muted
    }

    function incrementVolume() {
        const currentVolume = Audio.value;
        const step = currentVolume < 0.1 ? 0.01 : 0.02;
        Audio.sink.audio.volume = Math.min(1, Audio.sink.audio.volume + step);
    }

    function decrementVolume() {
        const currentVolume = Audio.value;
        const step = currentVolume < 0.1 ? 0.01 : 0.02;
        Audio.sink.audio.volume = Math.max(0, Audio.sink.audio.volume - step);
    }

    function setDefaultSink(node) {
        Pipewire.preferredDefaultAudioSink = node;
    }

    function setDefaultSource(node) {
        Pipewire.preferredDefaultAudioSource = node;
    }

    // Internals
    PwObjectTracker {
        objects: [sink, source]
    }
    // a stream's name and volume, and a link's state, arrive only once bound: every output stream is, before it plays
    PwObjectTracker {
        objects: [...root.outputStreams, ...root.streamLinks]
    }

    Connections { // Protection against sudden volume changes
        target: sink?.audio ?? null
        property bool lastReady: false
        property real lastVolume: 0
        function onVolumeChanged() {
            if (!Config.options.audio.protection.enable) return;
            const newVolume = sink.audio.volume;
            // when resuming from suspend, we should not write volume to avoid pipewire volume reset issues
            if (isNaN(newVolume) || newVolume === undefined || newVolume === null) {
                lastReady = false;
                lastVolume = 0;
                return;
            }
            if (!lastReady) {
                lastVolume = newVolume;
                lastReady = true;
                return;
            }
            const maxAllowedIncrease = Config.options.audio.protection.maxAllowedIncrease / 100; 
            const maxAllowed = Config.options.audio.protection.maxAllowed / 100;

            if (newVolume - lastVolume > maxAllowedIncrease) {
                sink.audio.volume = lastVolume;
                root.sinkProtectionTriggered(Translation.tr("Illegal increment"));
            } else if (newVolume > maxAllowed || newVolume > root.hardMaxValue) {
                root.sinkProtectionTriggered(Translation.tr("Exceeded max allowed"));
                sink.audio.volume = Math.min(lastVolume, maxAllowed);
            }
            lastVolume = sink.audio.volume;
        }
    }

    function playSystemSound(soundName) {
        const ogaPath = `/usr/share/sounds/${root.audioTheme}/stereo/${soundName}.oga`;
        const oggPath = `/usr/share/sounds/${root.audioTheme}/stereo/${soundName}.ogg`;

        // Try playing .oga first
        let command = [
            "ffplay",
            "-nodisp",
            "-autoexit",
            ogaPath
        ];
        Quickshell.execDetached(command);

        // Also try playing .ogg (ffplay will just fail silently if file doesn't exist)
        command = [
            "ffplay",
            "-nodisp",
            "-autoexit",
            oggPath
        ];
        Quickshell.execDetached(command);
    }
}
