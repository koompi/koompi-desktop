import QtQuick
import Quickshell.Io
import "translate.js" as TranslateJs

// One trans process per request; a new request stops the one before it.
QtObject {
    id: root

    property string result: ""
    property bool failed: false
    property var proc: null
    readonly property bool running: root.proc !== null

    readonly property Component procComponent: Component {
        Process {
            id: proc

            property string out: ""
            property bool streamDone: false
            property int code: -1

            // trans prints its errors to stderr, so an empty answer is a failure whatever the exit code
            stdout: StdioCollector {
                id: collector
                onStreamFinished: {
                    proc.out = collector.text;
                    proc.streamDone = true;
                    root.settle(proc);
                }
            }
            onExited: (exitCode, exitStatus) => {
                proc.code = exitCode;
                root.settle(proc);
            }
        }
    }

    function run(text: string, engine: string, source: string, target: string): void {
        root.stop();
        root.result = "";
        root.failed = false;
        const p = root.procComponent.createObject(root, {
            "command": TranslateJs.transArgv(text, engine, source, target)
        });
        root.proc = p;
        p.running = true;
    }

    function stop(): void {
        const p = root.proc;
        root.proc = null;
        if (!p)
            return;
        p.running = false;
        p.destroy();
    }

    function clear(): void {
        root.stop();
        root.result = "";
        root.failed = false;
    }

    function settle(p: var): void {
        if (p !== root.proc || !p.streamDone || p.code < 0)
            return;
        root.result = p.code === 0 ? p.out.trim() : "";
        root.failed = root.result.length === 0;
        root.proc = null;
        p.destroy();
    }
}
