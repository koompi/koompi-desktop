import QtQuick
import Quickshell
import qs.modules.common.functions
pragma Singleton
pragma ComponentBehavior: Bound

Singleton {
    id: root
    readonly property bool reduceMotion: Config.options.appearance.reduceMotion
    property QtObject m3colors
    property QtObject animation
    property QtObject animationCurves
    property QtObject animationDuration
    property QtObject colors
    property QtObject rounding
    property QtObject spacing
    property QtObject font
    property QtObject sizes
    property string syntaxHighlightingTheme

    // Transparency. The quadratic functions were derived from analysis of hand-picked transparency values.
    ColorQuantizer {
        id: wallColorQuant
        property string wallpaperPath: Config.options.background.wallpaperPath
        property bool wallpaperIsVideo: wallpaperPath.endsWith(".mp4") || wallpaperPath.endsWith(".webm") || wallpaperPath.endsWith(".mkv") || wallpaperPath.endsWith(".avi") || wallpaperPath.endsWith(".mov")
        source: Qt.resolvedUrl(wallpaperIsVideo ? Config.options.background.thumbnailPath : Config.options.background.wallpaperPath)
        depth: 0 // 2^0 = 1 color
        rescaleSize: 10
    }
    property real wallpaperVibrancy: (wallColorQuant.colors[0]?.hslSaturation + wallColorQuant.colors[0]?.hslLightness) / 2
    property real autoBackgroundTransparency: { // y = 0.5768x^2 - 0.759x + 0.2896
        let x = wallpaperVibrancy
        let y = 0.5768 * (x * x) - 0.759 * (x) + 0.2896
        return Math.max(0, Math.min(0.22, y)) - 0.12 * (m3colors.darkmode ? 0 : 1)
    }
    property real autoContentTransparency: 0.9
    property real backgroundTransparency: Config?.options.appearance.transparency.enable ? Config?.options.appearance.transparency.automatic ? autoBackgroundTransparency : Config?.options.appearance.transparency.backgroundTransparency : 0
    property real contentTransparency: Config?.options.appearance.transparency.enable ? Config?.options.appearance.transparency.automatic ? autoContentTransparency : Config?.options.appearance.transparency.contentTransparency : 0

    m3colors: QtObject {
        property bool darkmode: true
        property bool transparent: false
        property color m3background: "#131314"
        property color m3onBackground: "#e1e3e5"
        property color m3surface: "#131314"
        property color m3surfaceDim: "#131314"
        property color m3surfaceBright: "#38393b"
        property color m3surfaceContainerLowest: "#0e0e0f"
        property color m3surfaceContainerLow: "#1b1c1d"
        property color m3surfaceContainer: "#1f2021"
        property color m3surfaceContainerHigh: "#292a2c"
        property color m3surfaceContainerHighest: "#333537"
        property color m3onSurface: "#e1e3e5"
        property color m3surfaceVariant: "#454749"
        property color m3onSurfaceVariant: "#c5c7c9"
        property color m3inverseSurface: "#e1e3e5"
        property color m3inverseOnSurface: "#2f3033"
        property color m3outline: "#a1a3a6"
        property color m3outlineVariant: "#454749"
        property color m3shadow: "#000000"
        property color m3scrim: "#000000"
        property color m3surfaceTint: "#e1e3e5"
        property color m3primary: "#00a859"
        property color m3onPrimary: "#0e0e0f"
        property color m3primaryContainer: "#3e4042"
        property color m3onPrimaryContainer: "#e6e8eb"
        property color m3inversePrimary: "#00733a"
        property color m3secondary: "#c5c7c9"
        property color m3onSecondary: "#2f3033"
        property color m3secondaryContainer: "#3a3b3e"
        property color m3onSecondaryContainer: "#e1e3e5"
        property color m3tertiary: "#c5c7c9"
        property color m3onTertiary: "#2f3033"
        property color m3tertiaryContainer: "#3a3b3e"
        property color m3onTertiaryContainer: "#e1e3e5"
        property color m3error: "#ffb4ab"
        property color m3onError: "#690005"
        property color m3errorContainer: "#93000a"
        property color m3onErrorContainer: "#ffdad6"
        property color m3primaryFixed: "#00a859"
        property color m3primaryFixedDim: "#009b50"
        property color m3onPrimaryFixed: "#0e0e0f"
        property color m3onPrimaryFixedVariant: "#0e0e0f"
        property color m3secondaryFixed: "#e1e3e5"
        property color m3secondaryFixedDim: "#c5c7c9"
        property color m3onSecondaryFixed: "#1b1c1d"
        property color m3onSecondaryFixedVariant: "#454749"
        property color m3tertiaryFixed: "#e1e3e5"
        property color m3tertiaryFixedDim: "#c5c7c9"
        property color m3onTertiaryFixed: "#1b1c1d"
        property color m3onTertiaryFixedVariant: "#454749"
        property color m3success: "#B5CCBA"
        property color m3onSuccess: "#213528"
        property color m3successContainer: "#374B3E"
        property color m3onSuccessContainer: "#D1E9D6"
        property color term0: "#4f7f5f"
        property color term1: "#ff4d4d"
        property color term2: "#00ff66"
        property color term3: "#ffd75f"
        property color term4: "#5fafff"
        property color term5: "#ff5fff"
        property color term6: "#5fffff"
        property color term7: "#d7ffd7"
        property color term8: "#7fbf8f"
        property color term9: "#ff6b6b"
        property color term10: "#39ff88"
        property color term11: "#ffe680"
        property color term12: "#80c7ff"
        property color term13: "#ff80ff"
        property color term14: "#80ffff"
        property color term15: "#ffffff"
    }

    colors: QtObject {
        property color colSubtext: m3colors.m3outline
        // Layer 0
        property color colLayer0Base: ColorUtils.mix(m3colors.m3background, m3colors.m3primary, Config.options.appearance.extraBackgroundTint ? 0.99 : 1)
        property color colLayer0: ColorUtils.transparentize(colLayer0Base, root.backgroundTransparency)
        property color colOnLayer0: m3colors.m3onBackground
        property color colLayer0Hover: ColorUtils.transparentize(ColorUtils.mix(colLayer0, colOnLayer0, 0.9, root.contentTransparency))
        property color colLayer0Active: ColorUtils.transparentize(ColorUtils.mix(colLayer0, colOnLayer0, 0.8, root.contentTransparency))
        property color colLayer0Border: ColorUtils.mix(root.m3colors.m3outlineVariant, colLayer0, 0.4)
        // Bar background: the palette's darkest grey in dark mode, moonlight white in light mode.
        // Opaque enough that bar text keeps 4.5:1 over the worst wallpaper pixel (test_bar_contrast.sh).
        property color colBarBackground: m3colors.darkmode
            ? Qt.rgba(14 / 255, 14 / 255, 15 / 255, 0.85)
            : Qt.rgba(246 / 255, 248 / 255, 251 / 255, 0.90)
        // the bar over white (dark bar) or black (light bar): the least contrast its text meets
        property color colBarWorstCase: Qt.rgba(
            colBarBackground.a * colBarBackground.r + (1 - colBarBackground.a) * (m3colors.darkmode ? 1 : 0),
            colBarBackground.a * colBarBackground.g + (1 - colBarBackground.a) * (m3colors.darkmode ? 1 : 0),
            colBarBackground.a * colBarBackground.b + (1 - colBarBackground.a) * (m3colors.darkmode ? 1 : 0), 1)
        property color colBarSubtext: ColorUtils.mix(colOnLayer0, colBarWorstCase, 0.8)
        property color colBarTextInactive: ColorUtils.mix(colOnLayer0, colBarWorstCase, 0.7)
        // Things resting on the bar are a faint veil of the bar's own foreground,
        // not a colour of their own: a lift in dark mode, a shade in light, and
        // subtle in both. Mixing colBarBackground instead would add opacity, and
        // over a translucent bar that reads as a dark blob on the wallpaper.
        property color colBarElementBackground: ColorUtils.transparentize(colOnLayer0, 0.93)
        // Active is the same veil, just denser - no second hue to stay legible on.
        property color colBarElementBackgroundActive: ColorUtils.transparentize(colOnLayer0, 0.84)
        // Layer 1
        property color colLayer1Base: m3colors.m3surfaceContainerLow
        property color colLayer1: ColorUtils.solveOverlayColor(colLayer0Base, colLayer1Base, 1 - root.contentTransparency);
        property color colOnLayer1: m3colors.m3onSurfaceVariant;
        property color colOnLayer1Inactive: ColorUtils.mix(colOnLayer1, colLayer1, 0.45);
        property color colLayer1Hover: ColorUtils.transparentize(ColorUtils.mix(colLayer1, colOnLayer1, 0.92), root.contentTransparency)
        property color colLayer1Active: ColorUtils.transparentize(ColorUtils.mix(colLayer1, colOnLayer1, 0.85), root.contentTransparency);
        // Layer 2
        property color colLayer2Base: m3colors.m3surfaceContainer
        property color colLayer2: ColorUtils.solveOverlayColor(colLayer1Base, colLayer2Base, 1 - root.contentTransparency)
        property color colLayer2Hover: ColorUtils.solveOverlayColor(colLayer1Base, ColorUtils.mix(colLayer2Base, colOnLayer2, 0.90), 1 - root.contentTransparency)
        property color colLayer2Active: ColorUtils.solveOverlayColor(colLayer1Base, ColorUtils.mix(colLayer2Base, colOnLayer2, 0.80), 1 - root.contentTransparency);
        property color colLayer2Disabled: ColorUtils.solveOverlayColor(colLayer1Base, ColorUtils.mix(colLayer2Base, m3colors.m3background, 0.8), 1 - root.contentTransparency);
        property color colOnLayer2: m3colors.m3onSurface;
        property color colOnLayer2Disabled: ColorUtils.mix(colOnLayer2, m3colors.m3background, 0.4);
        // Layer 3
        property color colLayer3Base: m3colors.m3surfaceContainerHigh
        property color colLayer3: ColorUtils.solveOverlayColor(colLayer2Base, colLayer3Base, 1 - root.contentTransparency)
        property color colLayer3Hover: ColorUtils.solveOverlayColor(colLayer2Base, ColorUtils.mix(colLayer3Base, colOnLayer3, 0.90), 1 - root.contentTransparency)
        property color colLayer3Active: ColorUtils.solveOverlayColor(colLayer2Base, ColorUtils.mix(colLayer3Base, colOnLayer3, 0.80), 1 - root.contentTransparency);
        property color colOnLayer3: m3colors.m3onSurface;
        // Layer 4
        property color colLayer4Base: m3colors.m3surfaceContainerHighest
        property color colLayer4: ColorUtils.solveOverlayColor(colLayer3Base, colLayer4Base, 1 - root.contentTransparency)
        property color colLayer4Hover: ColorUtils.solveOverlayColor(colLayer3Base, ColorUtils.mix(colLayer4Base, colOnLayer4, 0.90), 1 - root.contentTransparency)
        property color colLayer4Active: ColorUtils.solveOverlayColor(colLayer3Base, ColorUtils.mix(colLayer4Base, colOnLayer4, 0.80), 1 - root.contentTransparency);
        property color colOnLayer4: m3colors.m3onSurface;
        // Primary
        property color colPrimary: m3colors.m3primary
        property color colOnPrimary: m3colors.m3onPrimary
        property color colPrimaryHover: ColorUtils.mix(colors.colPrimary, colLayer1Hover, 0.87)
        property color colPrimaryActive: ColorUtils.mix(colors.colPrimary, colLayer1Active, 0.7)
        property color colPrimaryContainer: m3colors.m3primaryContainer
        property color colPrimaryContainerHover: ColorUtils.mix(colors.colPrimaryContainer, colors.colOnPrimaryContainer, 0.9)
        property color colPrimaryContainerActive: ColorUtils.mix(colors.colPrimaryContainer, colors.colOnPrimaryContainer, 0.8)
        property color colOnPrimaryContainer: m3colors.m3onPrimaryContainer
        // Secondary
        property color colSecondary: m3colors.m3secondary
        property color colSecondaryHover: ColorUtils.mix(m3colors.m3secondary, colLayer1Hover, 0.85)
        property color colSecondaryActive: ColorUtils.mix(m3colors.m3secondary, colLayer1Active, 0.4)
        property color colOnSecondary: m3colors.m3onSecondary
        property color colSecondaryContainer: m3colors.m3secondaryContainer
        property color colSecondaryContainerHover: ColorUtils.mix(m3colors.m3secondaryContainer, m3colors.m3onSecondaryContainer, 0.90)
        property color colSecondaryContainerActive: ColorUtils.mix(m3colors.m3secondaryContainer, m3colors.m3onSecondaryContainer, 0.54)
        property color colOnSecondaryContainer: m3colors.m3onSecondaryContainer
        // Selected: the segment, chip or option picked out of a few. A calm raised step on a
        // quiet track, never a green plate. The green icon (or a check), the heavier label and
        // the pill shape say "selected"; the step only supports them.
        property color colSelectionTrack: m3colors.darkmode ? m3colors.m3surfaceContainerLowest : m3colors.m3surfaceContainerHigh
        property color colSelectionTrackHover: ColorUtils.mix(colSelectionTrack, m3colors.m3onSurface, 0.92)
        property color colSelectionTrackActive: ColorUtils.mix(colSelectionTrack, m3colors.m3onSurface, 0.84)
        property color colOnSelectionTrack: m3colors.m3onSurfaceVariant
        property color colSelected: m3colors.darkmode ? m3colors.m3surfaceContainerHighest : m3colors.m3surfaceContainerLowest
        property color colSelectedHover: ColorUtils.mix(colSelected, m3colors.m3onSurface, 0.92)
        property color colSelectedActive: ColorUtils.mix(colSelected, m3colors.m3onSurface, 0.84)
        property color colOnSelected: m3colors.m3onSurface
        property color colSelectedAccent: m3colors.m3primary
        // Tertiary
        property color colTertiary: m3colors.m3tertiary
        property color colTertiaryHover: ColorUtils.mix(m3colors.m3tertiary, colLayer1Hover, 0.85)
        property color colTertiaryActive: ColorUtils.mix(m3colors.m3tertiary, colLayer1Active, 0.4)
        property color colTertiaryContainer: m3colors.m3tertiaryContainer
        property color colTertiaryContainerHover: ColorUtils.mix(m3colors.m3tertiaryContainer, m3colors.m3onTertiaryContainer, 0.90)
        property color colTertiaryContainerActive: ColorUtils.mix(m3colors.m3tertiaryContainer, colLayer1Active, 0.54)
        property color colOnTertiary: m3colors.m3onTertiary
        property color colOnTertiaryContainer: m3colors.m3onTertiaryContainer
        // Surface
        property color colBackgroundSurfaceContainer: ColorUtils.transparentize(m3colors.m3surfaceContainer, root.backgroundTransparency)
        property color colSurfaceContainerLow: ColorUtils.solveOverlayColor(m3colors.m3background, m3colors.m3surfaceContainerLow, 1 - root.contentTransparency)
        property color colSurfaceContainer: ColorUtils.solveOverlayColor(m3colors.m3surfaceContainerLow, m3colors.m3surfaceContainer, 1 - root.contentTransparency)
        property color colSurfaceContainerHigh: ColorUtils.solveOverlayColor(m3colors.m3surfaceContainer, m3colors.m3surfaceContainerHigh, 1 - root.contentTransparency)
        property color colSurfaceContainerHighest: ColorUtils.solveOverlayColor(m3colors.m3surfaceContainerHigh, m3colors.m3surfaceContainerHighest, 1 - root.contentTransparency)
        property color colSurfaceContainerHighestHover: ColorUtils.mix(m3colors.m3surfaceContainerHighest, m3colors.m3onSurface, 0.95)
        property color colSurfaceContainerHighestActive: ColorUtils.mix(m3colors.m3surfaceContainerHighest, m3colors.m3onSurface, 0.85)
        property color colOnSurface: m3colors.m3onSurface
        property color colOnSurfaceVariant: m3colors.m3onSurfaceVariant
        // Misc
        property color colTooltip: m3colors.m3inverseSurface
        property color colOnTooltip: m3colors.m3inverseOnSurface
        property color colScrim: ColorUtils.transparentize(m3colors.m3scrim, 0.5)
        property color colShadow: ColorUtils.transparentize(m3colors.m3shadow, 0.7)
        property color colOutline: m3colors.m3outline
        property color colOutlineVariant: m3colors.m3outlineVariant
        property color colError: m3colors.m3error
        property color colErrorHover: ColorUtils.mix(m3colors.m3error, colLayer1Hover, 0.85)
        property color colErrorActive: ColorUtils.mix(m3colors.m3error, colLayer1Active, 0.7)
        property color colOnError: m3colors.m3onError
        property color colErrorContainer: m3colors.m3errorContainer
        property color colErrorContainerHover: ColorUtils.mix(m3colors.m3errorContainer, m3colors.m3onErrorContainer, 0.90)
        property color colErrorContainerActive: ColorUtils.mix(m3colors.m3errorContainer, m3colors.m3onErrorContainer, 0.70)
        property color colOnErrorContainer: m3colors.m3onErrorContainer
    }

    // Gaps, on the same footing as radii and durations. Four steps, every one a
    // value the shell already used, deduplicated into bands the eye can tell
    // apart - 4, 5 and 6 px gaps all read as "tight", so they are one step now.
    spacing: QtObject {
        property int hairline: 2 // between two lines of the same label
        property int small: 5    // dense rows, grid gutters, control padding
        property int normal: 10  // panel padding, gaps between cards
        property int large: 16   // section padding inside a card
    }

    rounding: QtObject {
        property int unsharpen: 2
        property int unsharpenmore: 6
        property int verysmall: 8
        property int small: 12
        property int normal: 17
        property int large: 23
        property int verylarge: 30
        property int full: 9999
        property int screenRounding: large
        property int windowRounding: 18
    }

    font: QtObject {
        property QtObject family: QtObject {
            property string main: Config.options.appearance.fonts.main
            property string numbers: Config.options.appearance.fonts.numbers
            property string title: Config.options.appearance.fonts.title
            property string iconMaterial: "Material Symbols Rounded"
            property string iconNerd: Config.options.appearance.fonts.iconNerd
            property string iconKoompi: "KOOMPI Star" // ttf-koompi-star, U+100000 only
            property string monospace: Config.options.appearance.fonts.monospace
            property string reading: Config.options.appearance.fonts.reading
            property string expressive: Config.options.appearance.fonts.expressive
        }
        property QtObject variableAxes: QtObject {
            property var main: ({
                "wght": 450,
                "wdth": 100,
            })
            property var numbers: ({
                "wght": 450,
            })
            property var title: ({ // Slightly bold weight for title
                "wght": 550, // Weight (Lowered to compensate for increased grade)
            })
        }
        property QtObject pixelSize: QtObject { // one knob: every step scales from `normal`, which is the config's baseSize
            property int normal: Config.options.appearance.fonts.baseSize
            property int smallest: Math.round(normal * 0.625)
            property int smaller: Math.round(normal * 0.75)
            property int smallie: Math.round(normal * 0.8125)
            property int small: Math.round(normal * 0.9375)
            property int large: Math.round(normal * 1.0625)
            property int larger: Math.round(normal * 1.1875)
            property int huge: Math.round(normal * 1.375)
            property int hugeass: Math.round(normal * 1.4375)
            property int title: huge
        }
    }

    // The one duration ladder. Every animation in the shell picks a step here,
    // through an `animation` role below where one fits the intent. A duration
    // that is not on the ladder is a design decision, not a free number.
    // With reduce motion on every step but snap is 0, so a step is never a timer interval.
    animationDuration: QtObject {
        property int snap: 100 // hover and selection tracking, the one step reduce motion keeps
        property int brisk: root.reduceMotion ? 0 : 120 // a small spatial move
        property int quick: root.reduceMotion ? 0 : 150 // a panel leaves
        property int fast: root.reduceMotion ? 0 : 200 // a panel arrives, the default effect
        property int moderate: root.reduceMotion ? 0 : 250
        property int normal: root.reduceMotion ? 0 : 300 // something changes size
        property int deliberate: root.reduceMotion ? 0 : 350
        property int slow: root.reduceMotion ? 0 : 400
        property int slowest: root.reduceMotion ? 0 : 650 // a long spatial move
    }

    animationCurves: QtObject {
        readonly property list<real> expressiveDefaultSpatial: [0.2, 0.7, 0.3, 1, 1, 1] // decelerates, never overshoots
        readonly property list<real> expressiveFastSpatial: expressiveDefaultSpatial
        readonly property list<real> expressiveEffects: [0.34, 0.80, 0.34, 1.00, 1, 1]
        readonly property list<real> emphasized: [0.05, 0, 2 / 15, 0.06, 1 / 6, 0.4, 5 / 24, 0.82, 0.25, 1, 1, 1]
        readonly property list<real> emphasizedFirstHalf: [0.05, 0, 2 / 15, 0.06, 1 / 6, 0.4, 5 / 24, 0.82]
        readonly property list<real> emphasizedLastHalf: [5 / 24, 0.82, 0.25, 1, 1, 1]
        readonly property list<real> emphasizedAccel: [0.3, 0, 0.8, 0.15, 1, 1]
        readonly property list<real> emphasizedDecel: [0.05, 0.7, 0.1, 1, 1, 1]
        readonly property list<real> standard: [0.2, 0, 0, 1, 1, 1]
        readonly property list<real> standardDecel: [0, 0, 0, 1, 1, 1]
        readonly property list<real> workspaceSlide: [0.25, 0.1, 0.25, 1, 1, 1] // mirror of hyprland/general.lua
        readonly property real workspaceSlideDuration: root.animationDuration.normal // mirror of hyprland/general.lua
        readonly property real expressiveFastSpatialDuration: root.animation.elementMoveSmall.duration
        readonly property real expressiveDefaultSpatialDuration: root.animation.elementMove.duration
        readonly property real expressiveEffectsDuration: root.animation.elementMoveFast.duration
    }

    // A role is a step on the ladder and a curve. With reduce motion on, a spatial
    // role stops moving and an effects role (a fade or a colour) takes the shortest step.
    component Motion: QtObject {
        id: motion
        property int step: root.animationDuration.fast
        property list<real> bezierCurve: root.animationCurves.standardDecel
        property bool spatial: true
        property bool runToEnd: true
        property int pace: 650
        readonly property int type: Easing.BezierSpline
        readonly property int duration: !root.reduceMotion ? step : spatial ? 0 : root.animationDuration.snap
        readonly property int velocity: root.reduceMotion ? 100000 : pace
        property Component numberAnimation: Component {
            NumberAnimation {
                alwaysRunToEnd: motion.runToEnd
                duration: motion.duration
                easing.type: motion.type
                easing.bezierCurve: motion.bezierCurve
            }
        }
        property Component colorAnimation: Component {
            ColorAnimation {
                duration: motion.duration
                easing.type: motion.type
                easing.bezierCurve: motion.bezierCurve
            }
        }
    }

    animation: QtObject {
        property QtObject elementMove: Motion { bezierCurve: root.animationCurves.expressiveDefaultSpatial; runToEnd: false }
        property QtObject elementMoveSmall: Motion { step: root.animationDuration.brisk; bezierCurve: root.animationCurves.expressiveFastSpatial; runToEnd: false }
        property QtObject elementMoveEnter: Motion { bezierCurve: root.animationCurves.emphasizedDecel }
        property QtObject elementMoveExit: Motion { step: root.animationDuration.quick; bezierCurve: root.animationCurves.emphasizedAccel }
        property QtObject elementMoveFast: Motion { bezierCurve: root.animationCurves.expressiveEffects; spatial: false; pace: 850 }
        property QtObject elementResize: Motion { bezierCurve: root.animationCurves.emphasized }
        property QtObject clickBounce: Motion { step: root.animationDuration.brisk; bezierCurve: root.animationCurves.expressiveFastSpatial; pace: 850 }
        property QtObject scroll: Motion { runToEnd: false }
    }

    sizes: QtObject {
        property real baseBarHeight: 40
        property real barHeight: Config.options.bar.cornerStyle === 1 ? 
            (baseBarHeight + root.sizes.hyprlandGapsOut * 2) : baseBarHeight
        property real barCenterSideModuleWidth: Config.options?.bar.verbose ? 360 : 140
        property real barCenterSideModuleWidthShortened: 280
        property real barCenterSideModuleWidthHellaShortened: 190
        property real barShortenScreenWidthThreshold: 1200 // Shorten if screen width is at most this value
        property real barHellaShortenScreenWidthThreshold: 1000 // Shorten even more...
        property real elevationMargin: 10
        property real fabShadowRadius: 5
        property real fabHoveredShadowRadius: 7
        property real hyprlandGapsOut: 5
        property real notificationPopupWidth: 410
        property real osdWidth: 180
        property real searchWidthCollapsed: 210
        property real searchWidth: 360
        // The right panel holds fixed-size controls, so its width does not follow the screen's.
        property real sidebarWidthRight: 420
        property real baseVerticalBarWidth: 46
        property real verticalBarWidth: Config.options.bar.cornerStyle === 1 ? 
            (baseVerticalBarWidth + root.sizes.hyprlandGapsOut * 2) : baseVerticalBarWidth
        property real wallpaperSelectorWidth: 1200
        property real wallpaperSelectorHeight: 690
        property real wallpaperSelectorItemMargins: 8
        property real wallpaperSelectorItemPadding: 6
    }

    syntaxHighlightingTheme: root.m3colors.darkmode ? "Monokai" : "ayu Light"
}
