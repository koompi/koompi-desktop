import QtQuick
import qs.modules.common
import qs.modules.common.functions

/**
 * The colours of everything drawn straight on the bar. Over the solid bar, or glass in the
 * theme's own tone, they are the theme's bar tokens. Over glass of the other tone - dark text
 * on a bright wallpaper in dark mode, the way the macOS menu bar turns - they are a neutral
 * set built the same way for that tone. BarContent picks the tone; a widget reads its window's
 * scheme, or its own unflipped one outside a bar.
 * The bar's own scheme is animated: one progress carries every colour and the surface, so a
 * reader adds no Behavior on them. lightText, glass, ink, tintOver and target are where it goes.
 */
QtObject {
    id: scheme

    property bool flipped: false
    property bool animated: false
    // what the bar's surface is going to; surface is what is drawn, on the same fade
    property color surfaceTarget: "transparent"

    readonly property bool lightText: Appearance.m3colors.darkmode !== flipped
    // the opaque colour of the glass in each tone: the solid bar's own colours
    readonly property color glass: scheme.glassFor(scheme.lightText)
    readonly property color ink: scheme.inkFor(scheme.lightText)

    // the theme's set, and the other tone's, built from its ink and glass
    readonly property QtObject theme: QtObject {
        readonly property color fg: Appearance.colors.colOnLayer0
        readonly property color subtext: Appearance.colors.colBarSubtext
        readonly property color inactive: Appearance.colors.colBarTextInactive
        readonly property color element: Appearance.colors.colBarElementBackground
        readonly property color elementActive: Appearance.colors.colBarElementBackgroundActive
        readonly property color hover: Appearance.colors.colLayer1Hover
        readonly property color pressed: Appearance.colors.colLayer1Active
        readonly property color group: Appearance.colors.colLayer1
        readonly property color separator: Appearance.colors.colOutlineVariant
        readonly property color worstCase: Appearance.colors.colBarWorstCase
        readonly property color accent: Appearance.colors.colPrimary
        readonly property color textOnAccent: Appearance.colors.colOnPrimary
        readonly property color accentHover: Appearance.colors.colPrimaryHover
        readonly property color accentActive: Appearance.colors.colPrimaryActive
        readonly property color error: Appearance.colors.colError
        readonly property color textOnError: Appearance.colors.colOnError
    }
    readonly property QtObject other: QtObject {
        readonly property color glass: scheme.glassFor(!Appearance.m3colors.darkmode)
        readonly property color ink: scheme.inkFor(!Appearance.m3colors.darkmode)
        readonly property color fg: ink
        readonly property color subtext: ColorUtils.mix(ink, glass, 0.8)
        readonly property color inactive: ColorUtils.mix(ink, glass, 0.7)
        readonly property color element: ColorUtils.transparentize(ink, 0.93)
        readonly property color elementActive: ColorUtils.transparentize(ink, 0.84)
        readonly property color hover: ColorUtils.transparentize(ink, 0.9)
        readonly property color pressed: ColorUtils.transparentize(ink, 0.8)
        readonly property color group: ColorUtils.transparentize(ink, 0.9)
        readonly property color separator: ColorUtils.transparentize(ink, 0.8)
        readonly property color worstCase: glass
        readonly property color accent: scheme.graphic(scheme.legible(Appearance.colors.colPrimary, ink, glass), ink)
        readonly property color textOnAccent: scheme.legibleOn(accent, glass, ink)
        readonly property color accentHover: ColorUtils.mix(accent, ink, 0.9)
        readonly property color accentActive: ColorUtils.mix(accent, ink, 0.8)
        readonly property color error: scheme.graphic(scheme.legible(Appearance.colors.colError, ink, glass), ink)
        readonly property color textOnError: scheme.legibleOn(error, glass, ink)
    }
    readonly property QtObject target: scheme.flipped ? scheme.other : scheme.theme

    // 0 the theme's set, 1 the other tone's
    readonly property real tone: !scheme.animated ? (scheme.flipped ? 1 : 0) : scheme._progress >= 1 ? scheme._toTone
        : scheme._fromTone + (scheme._toTone - scheme._fromTone) * scheme._progress
    readonly property color surface: !scheme.animated ? scheme.surfaceTarget : scheme._progress >= 1 ? scheme._toSurface
        : scheme.blend(scheme._fromSurface, scheme._toSurface, scheme._progress)

    readonly property color fg: scheme.at(scheme.theme.fg, scheme.other.fg)
    readonly property color subtext: scheme.at(scheme.theme.subtext, scheme.other.subtext)
    readonly property color inactive: scheme.at(scheme.theme.inactive, scheme.other.inactive)
    readonly property color element: scheme.at(scheme.theme.element, scheme.other.element)
    readonly property color elementActive: scheme.at(scheme.theme.elementActive, scheme.other.elementActive)
    readonly property color hover: scheme.at(scheme.theme.hover, scheme.other.hover)
    readonly property color pressed: scheme.at(scheme.theme.pressed, scheme.other.pressed)
    readonly property color group: scheme.at(scheme.theme.group, scheme.other.group)
    readonly property color separator: scheme.at(scheme.theme.separator, scheme.other.separator)
    readonly property color worstCase: scheme.at(scheme.theme.worstCase, scheme.other.worstCase)
    readonly property color accent: scheme.at(scheme.theme.accent, scheme.other.accent)
    readonly property alias onAccent: drawn.textOnAccent
    readonly property color accentHover: scheme.at(scheme.theme.accentHover, scheme.other.accentHover)
    readonly property color accentActive: scheme.at(scheme.theme.accentActive, scheme.other.accentActive)
    readonly property color error: scheme.at(scheme.theme.error, scheme.other.error)
    readonly property alias onError: drawn.textOnError
    // QML takes a binding on a property named on<Upper> for a signal handler, so those two are aliases
    readonly property QtObject _drawn: QtObject {
        id: drawn
        readonly property color textOnAccent: scheme.at(scheme.theme.textOnAccent, scheme.other.textOnAccent)
        readonly property color textOnError: scheme.at(scheme.theme.textOnError, scheme.other.textOnError)
    }

    // one progress for the tone and the surface, from wherever they are drawn when a target moves
    property real _progress: 1
    property real _fromTone: 0
    property real _toTone: 0
    property color _fromSurface: "transparent"
    property color _toSurface: "transparent"
    readonly property NumberAnimation _fade: NumberAnimation {
        target: scheme
        property: "_progress"
        from: 0
        to: 1
        duration: Appearance.animation.elementMoveFast.duration
        easing.type: Appearance.animation.elementMoveFast.type
        easing.bezierCurve: Appearance.animation.elementMoveFast.bezierCurve
    }
    onFlippedChanged: scheme.retarget(true)
    onSurfaceTargetChanged: scheme.retarget(true)
    onAnimatedChanged: scheme.retarget(false)
    Component.onCompleted: scheme.retarget(false)

    function retarget(fade: bool): void {
        if (!scheme.animated)
            return;
        const tone = scheme.tone, surface = scheme.surface;
        scheme._fade.stop();
        scheme._fromTone = fade ? tone : (scheme.flipped ? 1 : 0);
        scheme._fromSurface = fade ? surface : scheme.surfaceTarget;
        scheme._toTone = scheme.flipped ? 1 : 0;
        scheme._toSurface = scheme.surfaceTarget;
        scheme._progress = fade ? 0 : 1;
        if (fade)
            scheme._fade.start();
    }
    // mixed in full precision like blend(): ColorUtils.mix rounds both ends to 8 bits, so a colour whose
    // two ends are close (the calm palette's are) sat half a step off its path and reached the end a
    // frame after the surface
    function at(own: color, flippedEnd: color): color {
        const t = scheme.tone;
        if (t <= 0)
            return own;
        if (t >= 1)
            return flippedEnd;
        const m = (a, b) => a + (b - a) * t;
        return Qt.rgba(m(own.r, flippedEnd.r), m(own.g, flippedEnd.g), m(own.b, flippedEnd.b), m(own.a, flippedEnd.a));
    }
    // a clear end takes the other's colour, so a background drawn from nothing does not pass through black;
    // mixed here, not by ColorUtils.mix, which rounds both ends to 8 bits and jumps a step on the first frame
    function blend(from: color, to: color, p: real): color {
        const start = from.a === 0 ? Qt.rgba(to.r, to.g, to.b, 0) : from;
        const end = to.a === 0 ? Qt.rgba(from.r, from.g, from.b, 0) : to;
        const at = (a, b) => a + (b - a) * p;
        return Qt.rgba(at(start.r, end.r), at(start.g, end.g), at(start.b, end.b), at(start.a, end.a));
    }
    function glassFor(light: bool): color {
        return light ? Qt.rgba(14 / 255, 14 / 255, 15 / 255, 1) : Qt.rgba(246 / 255, 248 / 255, 251 / 255, 1);
    }
    function inkFor(light: bool): color {
        return light ? "#f2f3f5" : "#131314";
    }
    // the least step from a colour toward ink, in twentieths, at which it keeps 4.5:1 on glass
    function legible(c: color, towards: color, ground: color): color {
        for (let step = 0; step <= 20; step++) {
            const mixed = ColorUtils.mix(towards, c, step / 20);
            if (scheme.contrast(mixed, ground) >= 4.5)
                return mixed;
        }
        return towards;
    }
    // the least further step toward ink at which a graphic keeps 3:1 on the faintest ground the other tone's
    // glass may settle on: a grey where its inactive text is just 4.5:1, the least tint tintOver leaves;
    // a colour that already does is kept as it is, since ColorUtils.mix rounds it to 8 bits
    function graphic(c: color, towards: color): color {
        const li = scheme.luminance(scheme.other.inactive);
        const y = Math.max(0, Appearance.m3colors.darkmode ? (li + 0.05) * 4.5 - 0.05 : (li + 0.05) / 4.5 - 0.05);
        const v = y <= 0.0031308 ? y * 12.92 : 1.055 * Math.pow(y, 1 / 2.4) - 0.055;
        const ground = Qt.rgba(v, v, v, 1);
        if (scheme.contrast(c, ground) >= 3)
            return c;
        for (let step = 1; step <= 20; step++) {
            const mixed = ColorUtils.mix(towards, c, step / 20);
            if (scheme.contrast(mixed, ground) >= 3)
                return mixed;
        }
        return towards;
    }
    // whichever of the glass and the ink reads on a colour, the glass first
    function legibleOn(c: color, first: color, second: color): color {
        return scheme.contrast(first, c) >= 4.5 ? first : second;
    }

    function luminance(c: color): real {
        const lin = v => v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
        return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b);
    }
    function contrast(a: color, b: color): real {
        const x = luminance(a), y = luminance(b);
        return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05);
    }
    // The least tint of this glass, floor..1 in twentieths, at which its faintest text (the
    // inactive colour) keeps 4.5:1 over the blurred wallpaper's worst column: one spread
    // brighter under light text, one darker under dark text. 1 when nothing short of solid will.
    function tintOver(columns: var, floor: real): real {
        return scheme.tintUnder(columns, floor, [scheme.target.inactive]);
    }
    // the same for any set of text colours, each held to 4.5:1 (BarFloor asks it for fg and subtext), or to `ratio` (3:1
    // for a graphic, WCAG 1.4.11)
    function tintUnder(columns: var, floor: real, inks: var, ratio = 4.5): real {
        const wall = scheme.lightText ? Math.max(...columns.map(c => Math.min(1, c.mean + c.sd)))
            : Math.min(...columns.map(c => Math.max(0, c.mean - c.sd)));
        const glass = scheme.glass;
        for (let step = Math.round(floor * 20); step <= 20; step++) {
            const a = step / 20;
            const under = Qt.rgba(a * glass.r + (1 - a) * wall, a * glass.g + (1 - a) * wall, a * glass.b + (1 - a) * wall, 1);
            if (inks.every(ink => scheme.contrast(ink, under) >= ratio))
                return a;
        }
        return 1;
    }
    // the faintest ground this set's text is drawn on: the solid bar's worst pixel, or the grey where glass at its
    // least tint leaves the inactive text just 4.5:1
    function faintest(solid: bool): color {
        if (solid)
            return scheme.target.worstCase;
        const li = scheme.luminance(scheme.target.inactive);
        const y = Math.max(0, scheme.lightText ? (li + 0.05) / 4.5 - 0.05 : (li + 0.05) * 4.5 - 0.05);
        const v = y <= 0.0031308 ? y * 12.92 : 1.055 * Math.pow(y, 1 / 2.4) - 0.055;
        return Qt.rgba(v, v, v, 1);
    }
    // the dimmest a pulsing light in `c` may go over `ground` and still keep 3:1 there, in hundredths, never under
    // `least`; 1 when only full keeps it
    function trough(c: color, ground: color, least: real): real {
        let a = 1;
        for (let step = 99; step >= Math.round(least * 100); step--) {
            const t = step / 100;
            if (scheme.contrast(Qt.rgba(t * c.r + (1 - t) * ground.r, t * c.g + (1 - t) * ground.g, t * c.b + (1 - t) * ground.b, 1), ground) < 3)
                break;
            a = t;
        }
        return a;
    }
}
