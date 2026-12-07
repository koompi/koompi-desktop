pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property alias states: persistentStatesJsonAdapter
    property string fileDir: Directories.state
    property string fileName: "states.json"
    property string filePath: `${root.fileDir}/${root.fileName}`

    property bool ready: false
    property string previousHyprlandInstanceSignature: ""
    property bool isNewHyprlandInstance: previousHyprlandInstanceSignature !== states.hyprlandInstanceSignature

    onReadyChanged: {
        root.previousHyprlandInstanceSignature = root.states.hyprlandInstanceSignature
        root.states.hyprlandInstanceSignature = Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || ""
    }

    Timer {
        id: fileReloadTimer
        interval: 100
        repeat: false
        onTriggered: {
            persistentStatesFileView.reload()
        }
    }

    Timer {
        id: fileWriteTimer
        interval: 100
        repeat: false
        onTriggered: {
            persistentStatesFileView.writeAdapter()
        }
    }

    FileView {
        id: persistentStatesFileView
        path: root.filePath

        watchChanges: true
        // an edit made while an async write is in flight is undone when it lands
        blockWrites: true
        onFileChanged: fileReloadTimer.restart()
        onAdapterUpdated: fileWriteTimer.restart()
        onLoaded: root.ready = true
        onLoadFailed: error => {
            if (error == FileViewError.FileNotFound)
                fileWriteTimer.restart();
            else
                console.warn("Failed to load persistent states file:", error);
        }

        adapter: JsonAdapter {
            id: persistentStatesJsonAdapter

            property string hyprlandInstanceSignature: ""

            property JsonObject ai: JsonObject {
                property string model: "remote"
                property real temperature: 0.5
                property string ownerName: ""
                property string remoteModel: "stealth/ox-alpha"
                property string remoteEndpoint: ""
                property string remoteFormat: ""
                property string localModel: "gemma4-e2b"
                property string localEndpoint: "http://127.0.0.1:9379/v1/chat/completions"
                property bool planNoteShown: false // the first-sign-in ChatGPT plan note was shown
            }

            property JsonObject cheatsheet: JsonObject {
                property int tabIndex: 0
            }

            property JsonObject sidebar: JsonObject {
                // Pinned: stays open on focus loss and reserves its width, so
                // windows tile beside it instead of under it.
                property bool pinned: false
            }

            property JsonObject calendar: JsonObject {
                // ponytail: Google Calendar's private iCal URL, not OAuth. Read-only,
                // no client secret to ship, revocable from Google. It is a bearer
                // secret in states.json - move to KeyringStorage if that matters.
                property string icsUrl: ""
            }

            property JsonObject idle: JsonObject {
                property bool inhibit: false
            }

            property JsonObject easyEffects: JsonObject {
                // on until the user turns it off: the shipped easyeffects db denoises the mic and limits the output
                property bool enabled: true
            }

            property JsonObject timer: JsonObject {
                property JsonObject pomodoro: JsonObject {
                    property bool running: false
                    property int start: 0
                    property bool isBreak: false
                    property int cycle: 0
                }
                property JsonObject stopwatch: JsonObject {
                    property bool running: false
                    property int start: 0
                    property list<var> laps: []
                }
            }
        }
    }
}
