import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import "display-scale.js" as DisplayScale

ContentSubsection {
    id: row

    required property var page
    required property string monitorName
    required property var hyprInfo
    readonly property var choices: DisplayScale.choices(row.hyprInfo)
    readonly property int currentN: DisplayScale.n120(row.hyprInfo?.scale ?? 0)
    readonly property bool waiting: row.page.pending?.kind === "scale" && row.page.pending?.monitor === row.monitorName
    readonly property int shownN: row.waiting ? DisplayScale.n120(row.page.pending.scale) : row.currentN
    // pills while four or fewer fit on one line, else one choice per line
    readonly property bool segmented: row.choices.length <= 4 && pills.implicitWidth <= row.width

    property real labelWidth: 0
    property real pillHeight: 0

    // one start for the sizes in the list and one height for the pills, whatever script a label is in
    function measure() {
        let widest = 0;
        let tallest = 0;
        for (let i = 0; i < lines.count; i++)
            widest = Math.max(widest, lines.itemAt(i)?.radio.implicitWidth ?? 0);
        for (let i = 0; i < pillRepeater.count; i++)
            tallest = Math.max(tallest, pillRepeater.itemAt(i)?.naturalHeight ?? 0);
        row.labelWidth = widest;
        row.pillHeight = tallest;
    }

    function pick(n) {
        if (!row.page.locked && n !== row.currentN)
            row.page.run(`${row.monitorName}/scale`, ["scale", row.monitorName, DisplayScale.argument(n)]);
    }

    function percentText(choice) {
        const percent = row.page.scaleText(choice.n / 120);
        return choice.recommended ? `${percent} · ${Translation.tr("Recommended")}` : percent;
    }

    function sizeText(choice) {
        return Translation.tr("Looks like %1").arg(`${choice.width}x${choice.height}`);
    }

    visible: row.choices.length > 1
    title: Translation.tr("Scale")

    Row {
        id: pills
        visible: row.segmented
        spacing: 2
        Repeater {
            id: pillRepeater
            model: row.choices
            onItemAdded: row.measure()
            delegate: SelectionGroupButton {
                id: pill
                required property var modelData
                required property int index
                readonly property color ink: pill.toggled ? Appearance.colors.colOnSelected : Appearance.colors.colOnSelectionTrack
                readonly property real naturalHeight: twoLines.implicitHeight + pill.verticalPadding * 2
                onNaturalHeightChanged: row.measure()
                leftmost: pill.index === 0
                rightmost: pill.index === row.choices.length - 1
                toggled: pill.modelData.n === row.shownN
                buttonText: row.percentText(pill.modelData)
                onClicked: row.pick(pill.modelData.n)
                // sized from the two lines: the inherited size counts one line of buttonText
                baseWidth: twoLines.implicitWidth + pill.horizontalPadding * 2
                baseHeight: Math.max(pill.naturalHeight, row.pillHeight)
                // these pills do not bounce, so a size change is a measurement landing, not a press
                enableImplicitWidthAnimation: false
                enableImplicitHeightAnimation: false
                contentItem: Item {
                    // the green check says "selected" beside the heavier label; it sits in the
                    // padding, so picking a scale moves no pill
                    MaterialSymbol {
                        visible: pill.toggled
                        anchors.right: parent.left
                        anchors.rightMargin: 1
                        anchors.verticalCenter: twoLines.verticalCenter
                        text: "check"
                        iconSize: Appearance.font.pixelSize.smallest
                        color: Appearance.colors.colSelectedAccent
                    }
                    Column {
                        id: twoLines
                        anchors.centerIn: parent
                        StyledText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: pill.buttonText
                            color: pill.ink
                            font.variableAxes: pill.toggled ? Appearance.font.variableAxes.title : Appearance.font.variableAxes.main
                        }
                        StyledText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: row.sizeText(pill.modelData)
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: pill.ink
                        }
                    }
                }
            }
        }
    }

    Repeater {
        id: lines
        model: row.segmented ? [] : row.choices
        onItemAdded: row.measure()
        delegate: RowLayout {
            id: line
            required property var modelData
            property Item radio: choiceRadio
            Layout.fillWidth: true
            spacing: 8
            StyledRadioButton {
                id: choiceRadio
                Layout.preferredWidth: Math.max(implicitWidth, row.labelWidth)
                onImplicitWidthChanged: row.measure()
                // the binding says which is running; a click asks the tool, it does not toggle
                checkable: false
                checked: line.modelData.n === row.shownN
                description: row.percentText(line.modelData)
                Accessible.name: `${row.percentText(line.modelData)}, ${row.sizeText(line.modelData)}`
                onClicked: row.pick(line.modelData.n)
            }
            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: row.sizeText(line.modelData)
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colSubtext
            }
        }
    }

    Loader {
        Layout.fillWidth: true
        active: row.waiting
        visible: row.waiting
        sourceComponent: NoticeBox {
            materialIcon: "schedule"
            text: "<b>" + Translation.tr("Keep this scale?") + "</b><br>"
                + Translation.tr("%1 now. Going back to %2 in %3 s")
                    .arg(row.page.scaleText(row.page.pending?.scale ?? 0))
                    .arg(row.page.scaleText(row.page.pending?.previous ?? 0))
                    .arg(row.page.secondsLeft)
            RippleButtonWithIcon {
                materialIcon: "check"
                mainText: Translation.tr("Keep")
                onClicked: row.page.answer("keep")
            }
            RippleButtonWithIcon {
                materialIcon: "undo"
                mainText: Translation.tr("Revert")
                onClicked: row.page.answer("revert")
            }
        }
    }

    StyledText {
        visible: text !== ""
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        font.pixelSize: Appearance.font.pixelSize.smaller
        color: Appearance.colors.colError
        text: row.page.failure?.row === `${row.monitorName}/scale` ? row.page.failure.message : ""
    }
}
