pragma ComponentBehavior: Bound

import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import "grounding.js" as Grounding

// Who answered, from where, and how much of the answer is held up by something
// other than the model's own weights. The composer names the model answering now,
// so a header names one only when another wrote this answer. The number is the
// grounding computed in grounding.js; when a lookup ran and nothing it found came
// back as a source it says exactly that, and when none ran it says nothing.
ColumnLayout {
    id: root
    property var messageData: null
    property var sources: []
    property var toolCalls: []

    readonly property string modelId: root.messageData?.model ?? ""
    readonly property bool otherModel: root.modelId.length > 0 && root.modelId !== Ai.currentModelId
    readonly property var sourceList: Array.from(root.sources ?? [])
    readonly property var lookups: root.toolsRunBefore().filter(name => Grounding.isLookup(name))
    readonly property bool usedAgent: root.sourceList.some(s => s?.type === "agent")
        || root.toolCalls.some(c => c?.name === "ask_agent")
    readonly property var grounding: Grounding.computeGrounding(root.sourceList, root.messageData?.content ?? "")
    readonly property bool backedNothing: root.grounding === null && root.lookups.length > 0

    readonly property var modelInfo: Ai.models?.[root.modelId] ?? null
    readonly property string modelName: root.modelInfo?.name ?? root.modelId
    readonly property string endpoint: root.modelInfo?.endpoint ?? ""
    readonly property bool onThisMachine: /(\/\/|^)(127\.0\.0\.1|localhost|0\.0\.0\.0|\[::1\])/.test(root.endpoint)
    // An unknown model gets no locality claim rather than a wrong one.
    readonly property string locality: root.usedAgent ? Translation.tr("escalated agent")
        : root.endpoint.length === 0 ? ""
        : root.onThisMachine ? Translation.tr("local")
        : Translation.tr("remote")
    readonly property string identity: {
        if (!root.otherModel)
            return root.locality.length > 0 ? Translation.tr("KOOMPI AI · %1").arg(root.locality) : Translation.tr("KOOMPI AI");
        return root.locality.length > 0
            ? Translation.tr("KOOMPI AI · %1 · %2").arg(root.locality).arg(root.modelName)
            : Translation.tr("KOOMPI AI · %1").arg(root.modelName);
    }

    // the tools whose results sit between this answer and the turn that called them
    // The tools whose results came back in this turn: walk back to the person's message.
    function toolsRunBefore() {
        const ids = Ai.messageIDs;
        const names = [];
        for (let i = ids.findIndex(id => Ai.messageByID[id] === root.messageData) - 1; i >= 0; i--) {
            const m = Ai.messageByID[ids[i]];
            const result = m?.role === "tool" || (m?.toolCallId ?? "").length > 0 || (m?.functionResponse ?? "").length > 0;
            if (!m || (m.role === "user" && !result))
                break;
            if (result)
                names.push(m.functionName ?? "");
        }
        return names;
    }

    readonly property real value: root.grounding?.value ?? -1
    readonly property string band: root.grounding?.band ?? "none"
    readonly property color bandColor: {
        switch (root.band) {
        case "grounded": return Appearance.colors.colPrimary;
        case "partial": return Appearance.colors.colSecondary;
        case "guessing": return Appearance.colors.colError;
        default: return Appearance.colors.colOutline;
        }
    }
    readonly property color chipColor: {
        switch (root.band) {
        case "grounded": return Appearance.colors.colPrimaryContainer;
        case "partial": return Appearance.colors.colSecondaryContainer;
        case "guessing": return Appearance.colors.colErrorContainer;
        default: return Appearance.colors.colSurfaceContainerHighest;
        }
    }
    readonly property color onChipColor: {
        switch (root.band) {
        case "grounded": return Appearance.colors.colOnPrimaryContainer;
        case "partial": return Appearance.colors.colOnSecondaryContainer;
        case "guessing": return Appearance.colors.colOnErrorContainer;
        default: return Appearance.colors.colSubtext;
        }
    }
    readonly property string chipText: {
        switch (root.band) {
        case "grounded": return Translation.tr("Grounding %1% - traced").arg(Math.round(root.value * 100));
        case "partial": return Translation.tr("Grounding %1% - not sure").arg(Math.round(root.value * 100));
        case "guessing": return Translation.tr("Grounding %1% - guessing").arg(Math.round(root.value * 100));
        default: return Translation.tr("Nothing backed this answer");
        }
    }

    spacing: 4

    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        MaterialSymbol {
            text: "auto_awesome"
            iconSize: Appearance.font.pixelSize.smallie
            color: Appearance.colors.colOnLayer1
        }

        StyledText {
            Layout.fillWidth: true
            elide: Text.ElideRight
            maximumLineCount: 1
            text: root.identity
            font.pixelSize: Appearance.font.pixelSize.smallest
            font.weight: Font.DemiBold
            color: Appearance.colors.colOnLayer1
        }

        Rectangle {
            // StyledToolTip reads `hovered` off its parent, so the chip needs one.
            property bool hovered: chipHover.hovered
            // a greeting, or anything no lookup ran for, has nothing to report
            visible: root.grounding !== null || root.backedNothing
            implicitWidth: chipLabel.implicitWidth + 14
            implicitHeight: chipLabel.implicitHeight + 4
            radius: Appearance.rounding.full
            color: root.chipColor

            HoverHandler { id: chipHover }

            Accessible.role: Accessible.StaticText
            Accessible.name: root.chipText

            StyledText {
                id: chipLabel
                anchors.centerIn: parent
                text: root.chipText
                font.pixelSize: Appearance.font.pixelSize.smallest
                font.weight: Font.DemiBold
                color: root.onChipColor
            }

            StyledToolTip {
                text: root.grounding
                    ? Translation.tr("Computed from what the turn used: %1").arg(root.grounding.basis)
                    : Translation.tr("A lookup ran for this answer and found nothing to back it.")
            }
        }
    }

    Item { // Calibration band. A meter, not a vibe - and absent when unmeasurable.
        Layout.fillWidth: true
        visible: root.grounding !== null
        implicitHeight: visible ? 12 : 0

        Rectangle {
            id: track
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: parent.right
            implicitHeight: 4
            radius: height / 2
            color: Appearance.colors.colSurfaceContainerHighest

            Rectangle {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width * Math.max(0, Math.min(1, root.value))
                height: parent.height
                radius: height / 2
                color: root.bandColor

                Behavior on width {
                    animation: Appearance.animation.elementResize.numberAnimation.createObject(this)
                }
            }
        }

        Rectangle {
            anchors.verticalCenter: track.verticalCenter
            x: track.width * Math.max(0, Math.min(1, root.value)) - width / 2
            implicitWidth: 10
            implicitHeight: 10
            radius: width / 2
            color: Appearance.colors.colLayer1
            border.width: 2
            border.color: root.bandColor

            Behavior on x {
                animation: Appearance.animation.elementResize.numberAnimation.createObject(this)
            }
        }
    }
}
