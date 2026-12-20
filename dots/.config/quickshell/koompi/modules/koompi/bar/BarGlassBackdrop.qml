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
    // the boost Hyprland's vibrancy asks (below); 0 leaves the wallpaper's own colours, for a part that is to be them
    property real saturation: 0.4

    readonly property var background: GlassWallpaper.backgrounds[root.screen?.name ?? ""] ?? null
    // the copy an eighth the size; on it a blur of 32 is Hyprland's size 10 in 3 passes, and a saturation of 0.4 its
    // vibrancy 0.5 and contrast 0.89 as near as one even boost comes (measured nested, 2026-12-17: within 5 levels of
    // 255 on a bright wallpaper, 14 on a dark blue one, whose light blues Hyprland deepens and dark ones it leaves)
    readonly property int down: 8
    // the blur's reach on the copy (blurMax)
    readonly property int pad: 32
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

            // the copy with its edge pixels drawn out past it, so the blur's reach past the picture's edge finds the
            // edge, as Hyprland's blur of the screen does, and not nothing, which let what is behind through
            Item {
                id: padded
                width: small.width + 2 * root.pad
                height: small.height + 2 * root.pad
                visible: false

                Image {
                    id: small
                    x: root.pad
                    y: root.pad
                    source: cell.picture.source
                    sourceSize: Qt.size(Math.max(1, Math.round(cell.picture.width / root.down)), Math.max(1, Math.round(cell.picture.height / root.down)))
                    width: small.sourceSize.width
                    height: small.sourceSize.height
                    asynchronous: true
                    retainWhileLoading: true
                }

                Repeater {
                    // each strip and corner: where it goes round the copy, then the row, column or pixel of the edge it repeats
                    model: {
                        const w = small.width, h = small.height, p = root.pad;
                        return [[0, -p, w, p, 0, 0, w, 1], [0, h, w, p, 0, h - 1, w, 1], [-p, 0, p, h, 0, 0, 1, h], [w, 0, p, h, w - 1, 0, 1, h],
                            [-p, -p, p, p, 0, 0, 1, 1], [w, -p, p, p, w - 1, 0, 1, 1], [-p, h, p, p, 0, h - 1, 1, 1], [w, h, p, p, w - 1, h - 1, 1, 1]];
                    }
                    delegate: ShaderEffectSource {
                        required property var modelData
                        x: root.pad + modelData[0]
                        y: root.pad + modelData[1]
                        width: modelData[2]
                        height: modelData[3]
                        sourceItem: small
                        sourceRect: Qt.rect(modelData[4], modelData[5], modelData[6], modelData[7])
                        textureSize: Qt.size(modelData[6], modelData[7])
                        smooth: false
                    }
                }
            }

            // the copy unblurred under the blur, whose weights fall a little short of one: without it a few percent of
            // the window behind showed through
            ShaderEffectSource {
                sourceItem: padded
                x: blurred.x
                y: blurred.y
                width: padded.width
                height: padded.height
                transform: Scale {
                    xScale: scale.xScale
                    yScale: scale.yScale
                }
            }

            MultiEffect {
                id: blurred
                source: padded
                x: cell.picture.x - root.pad * scale.xScale
                y: cell.picture.y - root.pad * scale.yScale
                width: padded.width
                height: padded.height
                autoPaddingEnabled: false
                blurEnabled: true
                blur: 1
                blurMax: 32
                saturation: root.saturation
                transform: Scale {
                    id: scale
                    xScale: cell.picture.width / Math.max(1, small.width)
                    yScale: cell.picture.height / Math.max(1, small.height)
                }
            }
        }
    }
}
