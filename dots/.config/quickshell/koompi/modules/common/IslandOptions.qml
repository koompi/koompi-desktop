import Quickshell.Io

// Config.options.island (docs/design/island-2026-11.md, 4.10); its own file because Config.qml may not grow
JsonObject {
    property bool enable: true
    property bool hoverOpen: true
    // at rest, attached: the tab under the bar's centre with a down chevron in it, which opens it. Off: the island is
    // called up (Super+M, a chip), so at rest nothing hangs under the bar
    property bool tab: false
    property list<string> widgets: ["weather", "week"]
    // the island's twin at the bottom edge
    property JsonObject dock: DockOptions {}
    property JsonObject lyrics: JsonObject {
        property bool enable: true
        property bool online: false
    }
}
