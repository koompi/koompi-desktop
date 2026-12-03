import Quickshell.Io

// Config.options.island (docs/design/island-2026-11.md, 4.10); its own file because Config.qml may not grow
JsonObject {
    property bool enable: true
    property bool hoverOpen: true
    // at rest, attached: a tab under the bar's centre that opens it
    property bool tab: true
    property list<string> widgets: ["weather", "week"]
    property JsonObject lyrics: JsonObject {
        property bool enable: true
        property bool online: false
    }
}
