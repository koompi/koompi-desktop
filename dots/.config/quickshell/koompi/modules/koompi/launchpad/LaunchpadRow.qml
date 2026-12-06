pragma ComponentBehavior: Bound

import qs
import qs.services
import qs.modules.common
import qs.modules.common.models
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import Quickshell

// One answer in the apps column's list: its icon, its name, and a quiet second line saying where it is or what kind of
// thing it is; a command's chord as keycaps at the right. Its section's heading rides on the first row of each section.
// The current row sits on the column's plate and wears the ring in its text colour; the row under the pointer takes a
// lighter plate and is not the keys. Either one swaps its second line for its other actions.
Item {
    id: root

    property LauncherSearchResult entry
    required property var scheme
    // what is typed, less its sigil: the letters of the name it matches are drawn heavier
    property string query: ""
    property bool current: false

    readonly property var command: root.entry
    readonly property string heading: root.entry?.heading ?? ""
    readonly property bool clipboard: (root.entry?.key ?? "").startsWith("clipboard|")
    readonly property bool image: root.clipboard && Cliphist.entryIsImage(root.entry?.rawValue ?? "")
    readonly property bool isFile: (root.entry?.previewPath ?? "") !== ""
    // the second line: a file's folder and date, an app's own line about itself, a command's group, else the kind
    readonly property string detail: {
        const e = root.entry;
        if (!e || root.clipboard)
            return "";
        if (e.type === Translation.tr("App"))
            return e.comment || e.genericName || "";
        return root.command?.group || e.type || "";
    }
    readonly property var caps: root.command?.shortcut ?? []
    readonly property string stateText: root.command?.stateText ?? ""
    readonly property bool pointed: hover.hovered
    readonly property bool offered: root.current || root.pointed
    readonly property int actionCount: actionKeys.count
    readonly property bool twoLines: root.detail !== "" || (root.entry?.actions ?? []).length > 0

    signal activated
    signal actionTriggered(int index)
    signal backToField(string typed)
    signal stepRow(int by)

    readonly property real nameLine: Math.ceil(nameMetrics.height * 1.3)
    readonly property real detailLine: Math.ceil(detailMetrics.height * 1.3)
    // the quiet colour of the second line, the marks and the keycaps. On the current row's plate it is the text's own:
    // over glass the plate lifts the ground until the quiet one reads under 4.5:1 (3.9:1 on a flat gray wallpaper)
    readonly property color quiet: root.current ? root.scheme.fg : root.scheme.subtext
    // a clipboard entry's text runs on to the second line, which is otherwise the detail's
    readonly property real secondLine: root.clipboard ? root.nameLine : root.detailLine
    // a name too long for one line takes a second of its own before it elides (a German compound, a window's title);
    // a file's keeps to one, cut in the middle, where its ending still shows
    readonly property int nameLines: !root.clipboard && !root.isFile && nameWidth.advanceWidth * 1.04 > nameText.width ? 2 : 1
    // a copied picture is its preview; its line says what kind and how big, not cliphist's "[[ binary data … ]]"
    readonly property string title: {
        const name = root.entry?.name ?? "";
        const picture = root.image ? name.match(/(\w+) (\d+)x(\d+)/) : null;
        return picture ? `${picture[1].toUpperCase()}  ·  ${picture[2]} × ${picture[3]}` : name;
    }
    readonly property real headingHeight: root.heading === "" ? 0 : Math.ceil(detailMetrics.height * 1.3) + Appearance.spacing.small
    readonly property real bodyHeight: 2 * Appearance.spacing.small + root.nameLines * root.nameLine + root.secondLine + (root.image ? imageBox.height + Appearance.spacing.small : 0)
    implicitHeight: root.headingHeight + root.bodyHeight
    // a row with nothing under its name centres it
    readonly property real nameTop: Appearance.spacing.small + (root.twoLines || root.clipboard ? 0 : root.secondLine / 2)

    function enterActions(): bool {
        return actionKeys.enter();
    }
    // for the tests: where the keys are, and the row's middle in its window, to point at
    function keyReport(): var {
        const middle = body.mapToItem(null, body.width / 2, body.height / 2);
        return { "name": root.entry?.name ?? "", "heading": root.heading, "detail": root.detail, "selected": root.current, "ring": ring.visible, "pointed": root.pointed,
            "cut": nameText.truncated, "detailCut": detailText.visible && detailText.truncated, "lines": nameText.lineCount, "w": Math.round(body.width), "h": Math.round(body.height),
            "actions": actionKeys.count, "focus": actionKeys.report(), "text": String(root.scheme.fg), "quiet": String(root.quiet), "x": Math.round(middle.x), "y": Math.round(middle.y) };
    }

    // the name with the typed letters heavier: the run it contains if it has one, else each letter in turn
    function marked(name: string, typed: string): string {
        const q = typed.trim().toLowerCase();
        const low = name.toLowerCase();
        if (q === "" || root.entry?.fontType === LauncherSearchResult.FontType.Monospace)
            return StringUtils.escapeHtml(name);
        const at = low.indexOf(q);
        if (at >= 0)
            return StringUtils.escapeHtml(name.slice(0, at)) + "<b>" + StringUtils.escapeHtml(name.slice(at, at + q.length)) + "</b>" + StringUtils.escapeHtml(name.slice(at + q.length));
        let out = "", qi = 0;
        for (let i = 0; i < name.length; i++) {
            const hit = qi < q.length && low[i] === q[qi];
            if (hit)
                qi++;
            out += hit ? "<b>" + StringUtils.escapeHtml(name[i]) + "</b>" : StringUtils.escapeHtml(name[i]);
        }
        return qi === q.length ? out : StringUtils.escapeHtml(name);
    }

    // the name on one line, measured apart from the text that wraps it (a heavier run is a little wider)
    TextMetrics {
        id: nameWidth
        font: nameText.font
        text: root.title
    }
    FontMetrics {
        id: nameMetrics
        font.family: Appearance.font.family.main
        font.pixelSize: Appearance.font.pixelSize.small
    }
    FontMetrics {
        id: detailMetrics
        font.family: Appearance.font.family.main
        font.pixelSize: Appearance.font.pixelSize.smaller
    }

    StyledText {
        visible: root.heading !== ""
        x: Appearance.spacing.normal
        height: root.headingHeight
        verticalAlignment: Text.AlignBottom
        text: root.heading
        color: root.scheme.subtext
        font.pixelSize: Appearance.font.pixelSize.smaller
        font.variableAxes: Appearance.font.variableAxes.title
    }

    Item {
        id: body
        y: root.headingHeight
        width: root.width
        height: root.bodyHeight

        // the pointer anywhere over the row, its own buttons included
        HoverHandler {
            id: hover
            cursorShape: Qt.PointingHandCursor
        }
        MouseArea {
            anchors.fill: parent
            onClicked: root.activated()
        }

        Rectangle {
            id: plate
            anchors.fill: parent
            radius: Appearance.rounding.small
            color: root.current ? root.scheme.elementActive : root.scheme.hover
            opacity: root.current || root.pointed ? 1 : 0
            Behavior on opacity {
                animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
            }
        }

        // the keyboard's place, the grid's ring
        Rectangle {
            id: ring
            objectName: "launchpadRing"
            anchors.fill: plate
            radius: plate.radius
            // one ring at a time: on the row, or on the action the keys went on to
            visible: root.current && !actionKeys.keyed
            color: "transparent"
            border.width: 2
            border.color: root.scheme.fg
        }

        Item {
            id: iconBox
            x: Appearance.spacing.normal
            // beside the name and its second line; a copied thing's mark sits on its first line, whatever follows
            y: root.clipboard ? Appearance.spacing.small + (root.nameLine - height) / 2 : (body.height - height) / 2
            width: 32
            height: 32

            Loader {
                anchors.centerIn: parent
                sourceComponent: root.clipboard ? kindIcon
                    : root.entry?.iconType === LauncherSearchResult.IconType.System ? plateIcon
                    : root.entry?.iconType === LauncherSearchResult.IconType.Material ? symbolIcon
                    : root.entry?.iconType === LauncherSearchResult.IconType.Text ? textIcon : null
            }
            Component {
                id: plateIcon
                AppIconPlate {
                    iconName: root.entry?.iconName ?? ""
                    label: root.entry?.name ?? ""
                    size: 32
                    bare: (root.scheme.fg.hslLightness > 0.5) !== Appearance.m3colors.darkmode && resolved
                }
            }
            // a copied thing has no icon of its own: a quiet mark of its kind, so the eye can skip to the links
            Component {
                id: kindIcon
                MaterialSymbol {
                    text: root.image ? "image" : /^\s*https?:\/\/\S+\s*$/.test(root.entry?.name ?? "") ? "link" : "notes"
                    iconSize: Appearance.font.pixelSize.larger
                    color: root.quiet
                }
            }
            Component {
                id: symbolIcon
                MaterialSymbol {
                    text: root.entry?.iconName ?? ""
                    iconSize: Appearance.font.pixelSize.huge
                    color: root.scheme.fg
                }
            }
            Component {
                id: textIcon
                StyledText {
                    text: root.entry?.iconName ?? ""
                    font.pixelSize: Appearance.font.pixelSize.huge
                    color: root.scheme.fg
                }
            }
        }

        Row {
            id: trailing
            anchors {
                right: parent.right
                rightMargin: Appearance.spacing.normal
                top: parent.top
                topMargin: root.nameTop + (root.nameLine - trailing.height) / 2
            }
            spacing: Appearance.spacing.small

            StyledText {
                visible: root.stateText !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: root.stateText
                color: root.quiet
                font.pixelSize: Appearance.font.pixelSize.smaller
            }
            MaterialSymbol {
                visible: root.clipboard && (root.entry?.name ?? "") === Quickshell.clipboardText
                anchors.verticalCenter: parent.verticalCenter
                text: "check"
                iconSize: Appearance.font.pixelSize.normal
                color: root.quiet
            }
            Repeater {
                model: root.caps
                delegate: KeyboardKey {
                    required property string modelData
                    // no parent for a moment as the caps are made and let go
                    anchors.verticalCenter: parent?.verticalCenter
                    key: modelData
                    pixelSize: Appearance.font.pixelSize.smaller
                    borderColor: root.quiet
                    keyColor: root.scheme.element
                    textColor: root.scheme.fg
                }
            }
        }

        StyledText {
            id: nameText
            anchors {
                left: iconBox.right
                leftMargin: Appearance.spacing.normal
                right: trailing.left
                rightMargin: trailing.width > 0 ? Appearance.spacing.small : 0
            }
            y: root.nameTop
            height: root.nameLine * (root.clipboard && !root.offered && !root.image ? 2 : root.nameLines)
            verticalAlignment: root.clipboard || root.nameLines > 1 ? Text.AlignTop : Text.AlignVCenter
            textFormat: Text.StyledText
            text: root.marked(root.title, root.image ? "" : root.query)
            color: root.scheme.fg
            font.pixelSize: Appearance.font.pixelSize.small
            font.family: root.entry?.fontType === LauncherSearchResult.FontType.Monospace ? Appearance.font.family.monospace : Appearance.font.family.main
            // a <b> run is drawn heavier only when the face's weight axis is left to the run
            font.variableAxes: ({})
            font.weight: 450
            wrapMode: root.clipboard || root.nameLines > 1 ? Text.Wrap : Text.NoWrap
            maximumLineCount: root.clipboard && !root.offered && !root.image ? 2 : root.nameLines
            elide: root.isFile ? Text.ElideMiddle : Text.ElideRight
        }

        StyledText {
            id: detailText
            visible: root.detail !== "" && !(root.offered && actionKeys.count > 0)
            anchors {
                left: nameText.left
                right: parent.right
                rightMargin: Appearance.spacing.normal
            }
            y: nameText.y + root.nameLines * root.nameLine
            height: root.detailLine
            text: root.detail
            color: root.quiet
            font.pixelSize: Appearance.font.pixelSize.smaller
            elide: Text.ElideMiddle
        }

        // the current row and the row under the pointer offer their other actions, kept by their names so results that
        // arrive again with the same row do not rebuild them under the key. Made only for a row that offers some: most
        // rows never do, and the list comes in on the first key.
        Loader {
            id: actionKeys
            readonly property string names: root.offered ? (root.entry?.actions ?? []).slice(0, 4).map(a => a.name).join("\n") : ""
            readonly property int count: actionKeys.item?.count ?? 0
            readonly property bool keyed: actionKeys.item?.activeFocus ?? false
            function enter(): bool {
                return actionKeys.item?.enter() ?? false;
            }
            function report(): var {
                return actionKeys.item?.report() ?? null;
            }
            anchors.left: nameText.left
            anchors.right: parent.right
            anchors.rightMargin: Appearance.spacing.normal
            y: nameText.y + root.nameLines * root.nameLine + (root.secondLine - height) / 2
            active: actionKeys.names.length > 0
            sourceComponent: LaunchpadRowActions {
                scheme: root.scheme
                model: actionKeys.names.split("\n")
                textSize: Appearance.font.pixelSize.smaller
                onTriggered: index => root.actionTriggered(index)
                onBackToField: typed => root.backToField(typed)
                onStepRow: by => root.stepRow(by)
            }
        }

        Loader {
            id: imageBox
            active: root.image
            visible: root.image
            anchors.left: nameText.left
            y: nameText.y + root.nameLine + root.secondLine + Appearance.spacing.small
            height: item ? item.implicitHeight : 0
            sourceComponent: CliphistImage {
                entry: root.entry?.rawValue ?? ""
                maxWidth: body.width - iconBox.width - 3 * Appearance.spacing.normal
                maxHeight: 120
                blur: root.entry?.blurImage ?? false
            }
        }
    }
}
