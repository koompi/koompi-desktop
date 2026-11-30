pragma Singleton
pragma ComponentBehavior: Bound

// Audio spectrum, shared. The bar's media strip draws it, once for every bar,
// and cava is a process reading the audio monitor, so each strip owning its own
// would mean one per screen. Which surfaces want it is declared here rather than
// counted, because a reference count leaks the moment a consumer is destroyed
// without decrementing.

import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.modules.common
import qs.modules.common.functions

Singleton {
    id: root

    // The bar's media strip is on screen for the whole of any playback and draws
    // the spectrum behind itself, so cava runs for the whole of it too. That
    // is the cost of a live visualiser on the bar; the alternative is a strip
    // whose background only moves while a panel happens to be open.
    //
    // Gated on Playing alone, not "has a player" and not "a panel that could
    // show one is open" - the strip flattens to a line via WaveVisualizer.live
    // when the active player isn't playing, so running the process for a paused
    // player bought nothing visible. A panel's open flag was dropped from this
    // condition for exactly that reason: it only ever mattered while nothing
    // was playing, which is the flat-line case.
    readonly property bool wanted: MprisController.isPlaying

    property list<real> points: []

    Process {
        id: cavaProc
        running: root.wanted
        // Points have to be dropped on stop, or the visualizer freezes mid-bar
        // and reads as a live spectrum of silence.
        onRunningChanged: {
            if (!cavaProc.running)
                root.points = [];
        }
        command: ["cava", "-p", `${FileUtils.trimFileProtocol(Directories.scriptPath)}/cava/raw_output_config.txt`]
        stdout: SplitParser {
            onRead: data => {
                root.points = data.split(";").map(p => parseFloat(p.trim())).filter(p => !isNaN(p));
            }
        }
    }
}
