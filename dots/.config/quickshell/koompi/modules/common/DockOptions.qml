import Quickshell.Io

// Config.options.island.dock: the dock at the bottom edge (modules/koompi/dock). Here, not in Config.qml, which may not
// grow. `kept` is desktop entry ids in the user's order; it is filled once, the first time the dock opens with
// `seeded` false, so a config written before the dock existed needs no migration
JsonObject {
    property bool enable: true
    property bool seeded: false
    property list<string> kept: []
    // taken out by the user: never added back by itself
    property list<string> removed: []
}
