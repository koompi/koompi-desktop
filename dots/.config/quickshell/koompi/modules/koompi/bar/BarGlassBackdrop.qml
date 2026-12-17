pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.services

// The wallpaper of `screen` blurred, as Hyprland's glass blurs it (general.lua's blur), laid out in screen pixels from
// this item's top left: the window places it at minus its own place on the screen. It draws the very picture
// Background.qml draws, where that puts it, through its pan and parallax (GlassWallpaper), from a copy decoded at an
// eighth of its size, blurred once and redrawn only when the picture or its place changes. Where there is no picture
// to draw (a video, the work-safety blank, one still loading) it is `fallback`, opaque.
Item {
    id: root

    property var screen: null
    property color fallback: "black"

    readonly property var background: GlassWallpaper.backgrounds[root.screen?.name ?? ""] ?? null
    // the copy an eighth the size; on it a blur of 32 is Hyprland's size 10 in 3 passes, and a saturation of 0.4 its
    // vibrancy 0.5 and contrast 0.89 as near as one even boost comes (measured nested, 2026-12-17: within 5 levels of
    // 255 on a bright wallpaper, 14 on a dark blue one, whose light blues Hyprland deepens and dark ones it leaves)
    readonly property int down: 8
    readonly property bool drawn: cells.count > 0 && [...Array(cells.count).keys()].some(i => cells.itemAt(i)?.shown)

    width: root.screen?.width ?? 0
    height: root.screen?.height ?? 0

    Rectangle {
        anchors.fill: parent
        color: root.fallback
        visible: !root.drawn
    }

    Repeater {
        id: cells
        model: root.background?.glassCells ?? []

        delegate: Item {
            id: cell
            required property Item modelData
            readonly property Item picture: cell.modelData
            readonly property bool shown: cell.picture.opacity > 0 && small.status === Image.Ready

            // the cell the background clips its picture to, where the pan has it
            x: (root.background?.glassPan.x ?? 0) + cell.picture.parent.x
            width: cell.picture.parent.width
            height: cell.picture.parent.height
            clip: true
            visible: cell.shown

            Image {
                id: small
                source: cell.picture.source
                sourceSize: Qt.size(Math.max(1, Math.round(cell.picture.width / root.down)), Math.max(1, Math.round(cell.picture.height / root.down)))
                width: small.sourceSize.width
                height: small.sourceSize.height
                asynchronous: true
                retainWhileLoading: true
                visible: false
            }

            MultiEffect {
                source: small
                x: cell.picture.x
                y: cell.picture.y
                width: small.width
                height: small.height
                autoPaddingEnabled: false
                blurEnabled: true
                blur: 1
                blurMax: 32
                saturation: 0.4
                transform: Scale {
                    xScale: cell.picture.width / Math.max(1, small.width)
                    yScale: cell.picture.height / Math.max(1, small.height)
                }
            }
        }
    }
}
