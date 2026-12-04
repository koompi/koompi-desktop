import QtQuick
import qs.modules.koompi.bar

// The island's colours under BarScheme's names: the bar's attached, the theme's set detached or with no bar, mixed
// by `detach` through the morph. RippleButton eases its own colour, so it takes `target`, where the set is going.
QtObject {
    id: scheme

    // the bar's BarScheme, or null
    property QtObject bar: null
    property bool detached: true
    property real detach: 1

    // unflipped and still: the theme's set, the one a bar widget outside a bar reads
    readonly property BarScheme own: BarScheme {}
    readonly property QtObject theme: scheme.own.theme
    readonly property QtObject target: scheme.bar && !scheme.detached ? scheme.bar.target : scheme.theme

    readonly property color fg: scheme.at(scheme.bar?.fg, scheme.theme.fg)
    readonly property color subtext: scheme.at(scheme.bar?.subtext, scheme.theme.subtext)
    readonly property color inactive: scheme.at(scheme.bar?.inactive, scheme.theme.inactive)
    readonly property color element: scheme.at(scheme.bar?.element, scheme.theme.element)
    readonly property color elementActive: scheme.at(scheme.bar?.elementActive, scheme.theme.elementActive)
    readonly property color hover: scheme.at(scheme.bar?.hover, scheme.theme.hover)
    readonly property color pressed: scheme.at(scheme.bar?.pressed, scheme.theme.pressed)
    readonly property color group: scheme.at(scheme.bar?.group, scheme.theme.group)
    readonly property color separator: scheme.at(scheme.bar?.separator, scheme.theme.separator)
    readonly property color worstCase: scheme.at(scheme.bar?.worstCase, scheme.theme.worstCase)
    readonly property color accent: scheme.at(scheme.bar?.accent, scheme.theme.accent)
    readonly property alias onAccent: drawn.textOnAccent
    readonly property color accentHover: scheme.at(scheme.bar?.accentHover, scheme.theme.accentHover)
    readonly property color accentActive: scheme.at(scheme.bar?.accentActive, scheme.theme.accentActive)
    readonly property color error: scheme.at(scheme.bar?.error, scheme.theme.error)
    readonly property alias onError: drawn.textOnError
    // QML takes a binding on a property named on<Upper> for a signal handler, so those two are aliases
    readonly property QtObject _drawn: QtObject {
        id: drawn
        readonly property color textOnAccent: scheme.at(scheme.bar?.onAccent, scheme.theme.textOnAccent)
        readonly property color textOnError: scheme.at(scheme.bar?.onError, scheme.theme.textOnError)
    }

    function at(attached, detached): color {
        const d = scheme.bar ? scheme.detach : 1;
        return d >= 1 ? detached : d <= 0 ? attached : scheme.own.blend(attached, detached, d);
    }
}
