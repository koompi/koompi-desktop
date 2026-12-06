import QtQuick
import qs.services

// the tint a bar's glass is drawn at. With nothing hanging from the bar it is the bar's own (`own`, chosen for the strip
// under it). A surface that hangs flush from the bar (BarHang: the attached island, the apps card, the bar's menus, the
// tray list) is drawn at the bar's tint, so while one is out the tint has a floor: the least at which that surface's
// text, fg and subtext, keeps 4.5:1 over the wallpaper band under it. The bar and what hangs from it rise and fall
// together on the bar's own fade, so there is no step where they meet.
QtObject {
    id: root

    // the bar's scheme, whose glass and text the tint is for
    property BarScheme scheme: null
    property string wallpaper: ""
    property real screenHeight: 0
    property real own: 0
    // the BarHangs out on this bar
    property var hangers: []

    readonly property real floor: Math.max(0, ...root.hangers.map(hang => root.need(hang)))
    readonly property real tint: Math.max(root.own, root.floor)

    function add(hang: var): void {
        if (!root.hangers.includes(hang))
            root.hangers = root.hangers.concat([hang]);
    }
    function remove(hang: var): void {
        if (root.hangers.includes(hang))
            root.hangers = root.hangers.filter(h => h !== hang);
    }
    // the band from `top` to `bottom`, px from the screen's top; nothing while the wallpaper is unread
    function need(hang: var): real {
        const height = root.screenHeight;
        if (!root.scheme || height <= 0)
            return 0;
        const tiles = BarTone.under(root.wallpaper, Math.max(0, hang.top) / height, Math.min(height, hang.bottom) / height);
        return tiles ? root.scheme.tintUnder(tiles, root.own, [root.scheme.target.fg, root.scheme.target.subtext]) : 0;
    }
}
