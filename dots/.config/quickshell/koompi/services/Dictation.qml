pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs

/**
 * Kiri's dictation, as the shell draws it (docs/design/bar-surfaces-2026-12.md 6.1).
 *
 * `kiri voice` connects to $XDG_RUNTIME_DIR/koompi-dictation.sock and says hello, one JSON object per line:
 * {"kiri":1,"pid":…,"lang":"en","state":"starting"}. The shell answers {"koompi":1,"draws":true} while the island is
 * there to show it, and Kiri then maps no window of its own: it sends {"state":…} as the session moves, {"level":0..1}
 * 20 times a second while listening, and {"partial":"…"} as its live preview firms up. A shell without this file, a
 * stale socket or no answer leaves Kiri drawing its own pill.
 *
 * A socket and not a runtime file: the level comes 20 times a second, and a closed connection is a Kiri that has gone,
 * crashed or killed, the moment the kernel closes it. Nothing is polled and no pid is read from /proc.
 */
Singleton {
    id: root

    // the island's peek says it is there to draw a session; without it the shell does not take one
    property bool drawn: false
    readonly property bool draws: root.drawn && !GlobalStates.screenLocked

    // the session: the newest hello wins, and only its lines count
    property QtObject session: null
    readonly property bool live: root.session !== null
    // what the shell answered it: a session the shell declined (the screen locked, no island) is Kiri's pill's to draw
    property bool drawing: false
    // connected and not yet saying its last word: what the bar's Kiri light shows
    readonly property bool running: root.live && !["done", "no_speech", "error", "cancelled"].includes(root.state)
    property int serial: 0
    property int pid: 0
    property string lang: "en"
    // starting, listening, transcribing, typing, done, no_speech, cancelled, error
    property string state: ""
    property real level: 0
    // what the live preview has heard so far, and the text typed when it is done
    property string words: ""
    property string text: ""
    // an error: its reason (no_model, model_failed, mic, mic_busy, paste_failed, crashed), the command that fixes it,
    // and Kiri's own words, for a reason this shell has none for
    property string reason: ""
    property string fix: ""
    property string message: ""
    property string hint: ""
    // the island shows the session: the bar's Kiri light then does not
    property bool shown: false

    // the session's connection closed; `last` is the state it was in
    signal ended(string last)

    readonly property string path: {
        const runtime = Quickshell.env("XDG_RUNTIME_DIR") ?? "";
        return runtime.length > 0 ? `${runtime}/koompi-dictation.sock` : "";
    }

    function receive(link: QtObject, line: string): void {
        let msg = null;
        try {
            msg = JSON.parse(line);
        } catch (e) {
            return;
        }
        if (!msg || typeof msg !== "object")
            return;
        if ("kiri" in msg) {
            root.begin(link, msg);
            return;
        }
        if (link !== root.session)
            return;
        if (typeof msg.level === "number")
            root.level = Math.max(0, Math.min(1, msg.level));
        if (typeof msg.partial === "string")
            root.words = msg.partial;
        if (typeof msg.state === "string")
            root.move(msg);
    }

    function begin(link: QtObject, hello: var): void {
        const draws = root.draws;
        link.write(JSON.stringify({
            "koompi": 1,
            "draws": draws
        }) + "\n");
        link.flush();
        // the new session's values first, so nothing reads the last session's state as this one's
        root.pid = Number(hello.pid) || 0;
        root.lang = String(hello.lang || "en");
        root.level = 0;
        root.words = "";
        root.text = "";
        root.reason = "";
        root.fix = "";
        root.message = "";
        root.hint = "";
        root.state = String(hello.state || "starting");
        root.drawing = draws;
        root.session = link;
        root.serial++;
    }

    function move(msg: var): void {
        if (msg.state === "error") {
            root.reason = String(msg.reason ?? "");
            root.fix = String(msg.fix ?? "");
            root.message = String(msg.message ?? "");
            root.hint = String(msg.hint ?? "");
            if (msg.lang)
                root.lang = String(msg.lang);
        }
        if (msg.state === "done")
            root.text = String(msg.text ?? "");
        if (msg.state !== "listening")
            root.level = 0;
        root.state = msg.state;
    }

    function closed(link: QtObject): void {
        if (link !== root.session)
            return;
        root.session = null;
        root.level = 0;
        root.ended(root.state);
    }

    // what the session is, for `qs ipc prop get dictation …`
    IpcHandler {
        target: "dictation"
        readonly property string state: root.state
        readonly property bool live: root.live
        readonly property bool drawing: root.drawing
        readonly property bool shown: root.shown
        readonly property real level: root.level
        readonly property string words: root.words
        readonly property string lang: root.lang
    }

    SocketServer {
        active: root.path.length > 0
        path: root.path
        handler: Component {
            Socket {
                id: link
                parser: SplitParser {
                    onRead: line => root.receive(link, line)
                }
                onConnectionStateChanged: {
                    if (!link.connected)
                        root.closed(link);
                }
            }
        }
    }
}
