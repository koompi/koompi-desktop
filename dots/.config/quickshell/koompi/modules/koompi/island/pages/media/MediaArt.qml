import QtQuick
import Quickshell.Io
import Quickshell.Widgets
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import qs.modules.koompi.island

// an http(s) or data: cover is fetched once into the cover cache, named by the url's md5, so a replay reads the file
ClippingRectangle {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    property string url: ""
    readonly property bool local: root.url.startsWith("file://")
    readonly property string cached: root.url.length > 0 && !root.local ? `${Directories.coverArt}/${Qt.md5(root.url)}` : ""
    property bool fetched: false
    property string fetching: ""

    // the cover is the page's hero, eight ems
    implicitWidth: Appearance.font.pixelSize.normal * 8
    implicitHeight: root.implicitWidth
    radius: IslandMetrics.cardRadius
    color: root.scheme.element

    function fetch(): void {
        root.fetched = false;
        if (root.cached.length === 0 || fetcher.running)
            return;
        root.fetching = root.cached;
        // without -f a 404 page would land in the cache and be served as the cover from then on
        fetcher.command = ["bash", "-c", `[ -f "$2" ] && exit 0
mkdir -p "\${2%/*}" || exit 1
case "$1" in
    data:*\\;base64,*) printf '%s' "\${1#*,}" | base64 -d > "$2.part" ;;
    data:*) exit 1 ;;
    *) curl -4 -sSLf "$1" -o "$2.part" ;;
esac && mv "$2.part" "$2" || { rm -f "$2.part"; exit 1; }`, "cover-art", root.url, root.cached];
        fetcher.running = true;
    }

    onCachedChanged: root.fetch()
    Component.onCompleted: root.fetch()

    MaterialSymbol {
        anchors.centerIn: parent
        visible: art.status !== Image.Ready
        fill: 1
        iconSize: Math.round(root.width * 0.375)
        color: root.scheme.subtext
        text: "music_note"
    }

    StyledImage {
        id: art
        objectName: "media-art"
        anchors.fill: parent
        source: root.local ? root.url : root.fetched ? `file://${root.cached}` : ""
        fillMode: Image.PreserveAspectCrop
        cache: false
    }

    Process {
        id: fetcher
        onExited: code => {
            if (root.fetching !== root.cached)
                root.fetch();
            else
                root.fetched = code === 0;
        }
    }
}
