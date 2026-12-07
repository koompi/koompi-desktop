import QtQuick
import qs.services
// quickshell scans an imported directory's files, not its subdirectories: a page is pages/<Id>Page.qml, parts in pages/<id>/
import qs.modules.koompi.island.pages

// a row whose page file is not there yet is skipped, so a page lands by adding files
QtObject {
    id: root

    readonly property var rows: [
        {
            "id": "media",
            "title": Translation.tr("Now Playing"),
            "icon": "music_note"
        },
        {
            "id": "day",
            "title": Translation.tr("Day"),
            "icon": "today"
        },
        {
            "id": "timer",
            "title": Translation.tr("Timer"),
            "icon": "timer"
        },
        {
            "id": "ask",
            "title": Translation.tr("Ask"),
            "icon": "chat_bubble"
        },
        {
            "id": "translate",
            "title": Translation.tr("Translate"),
            "icon": "translate"
        }
    ]

    property var _components: ({})

    function row(id: string): var {
        return root.rows.find(r => r.id === id) ?? null;
    }

    function file(id: string): string {
        return `pages/${id.charAt(0).toUpperCase()}${id.slice(1)}Page.qml`;
    }

    // compiled once, on first use: a missing page costs one attempt, not one per frame
    function component(id: string): var {
        if (!root.row(id))
            return null;
        if (!(id in root._components)) {
            const built = Qt.createComponent(Qt.resolvedUrl(root.file(id)));
            if (built.status === Component.Error && !built.errorString().includes("File not found"))
                console.warn(`island: page ${id} did not load: ${built.errorString()}`);
            root._components[id] = built.status === Component.Ready ? built : null;
        }
        return root._components[id];
    }

    function ready(): var {
        return root.rows.filter(r => root.component(r.id) !== null);
    }
}
