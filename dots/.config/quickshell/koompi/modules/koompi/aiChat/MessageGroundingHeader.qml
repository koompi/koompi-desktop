pragma ComponentBehavior: Bound

import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import "grounding.js" as Grounding

// Who answered, from where, and how much of the answer is held up by something
// other than the model's own weights. The composer names the model answering now,
// so a header names one only when another wrote this answer or the agent did. The
// number is the grounding computed in grounding.js over the sources that carry a
// score; when a lookup ran and none came back scored it says exactly that, and when
// none ran it says nothing. A chip only: no meter. With neither, there is no header.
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
    // an unscored source is listed under the answer, but the sum does not count it
    readonly property var grounding: Grounding.computeGrounding(root.sourceList.filter(s => Grounding.isScored(s?.score)),
        root.messageData?.content ?? "")
    readonly property bool backedNothing: root.grounding === null && root.lookups.length > 0
    readonly property string route: root.usedAgent || root.otherModel ? `${root.usedAgent} ${root.modelId}` : ""
    // the call and the answer of one exchange often share a route: it is named on the first of them only
    readonly property bool namesRoute: root.route.length > 0 && !root.routeNamedAbove()
    readonly property bool hasChip: root.grounding !== null || root.backedNothing
    readonly property bool matters: root.namesRoute || root.hasChip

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

    // An answer earlier in this exchange, back to the person's message, that went the same way.
    function routeNamedAbove() {
        const ids = Ai.messageIDs;
        for (let i = ids.findIndex(id => Ai.messageByID[id] === root.messageData) - 1; i >= 0; i--) {
            const m = Ai.messageByID[ids[i]];
            const result = m?.role === "tool" || (m?.toolCallId ?? "").length > 0 || (m?.functionResponse ?? "").length > 0;
            if (!m || (m.role === "user" && !result))
                return false;
            // a turn that only dispatched a call has no header to name it in
            if (m.role !== "assistant" || !m.done || (m.content ?? "").trim().length === 0)
                continue;
            const agent = Array.from(m.sources ?? []).some(s => s?.type === "agent")
                || Array.from(m.toolCalls ?? []).some(c => c?.name === "ask_agent");
            const model = m.model ?? "";
            if ((agent || (model.length > 0 && model !== Ai.currentModelId)) && `${agent} ${model}` === root.route)
                return true;
        }
        return false;
    }

    readonly property real value: root.grounding?.value ?? -1
    readonly property string band: root.grounding?.band ?? "none"
    // the words carry the band; only a guess takes the error colour
    readonly property color chipColor: root.band === "guessing" ? Appearance.colors.colErrorContainer : Appearance.colors.colLayer2
    readonly property color chipTextColor: root.band === "guessing" ? Appearance.colors.colOnErrorContainer : Appearance.colors.colOnLayer2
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
        spacing: Appearance.spacing.small

        StyledText {
            objectName: "routeLine"
            visible: root.namesRoute
            Layout.fillWidth: true
            elide: Text.ElideRight
            maximumLineCount: 1
            text: root.identity
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colOnLayer1
        }

        Rectangle {
            // StyledToolTip reads `hovered` off its parent, so the chip needs one.
            property bool hovered: chipHover.hovered
            // a greeting, or anything no lookup ran for, has nothing to report
            visible: root.hasChip
            Layout.alignment: Qt.AlignLeft
            implicitWidth: chipLabel.implicitWidth + Appearance.spacing.normal * 2
            implicitHeight: chipLabel.implicitHeight + Appearance.spacing.hairline * 2
            radius: Appearance.rounding.full
            color: root.chipColor

            HoverHandler { id: chipHover }

            Accessible.role: Accessible.StaticText
            Accessible.name: root.chipText

            StyledText {
                id: chipLabel
                anchors.centerIn: parent
                text: root.chipText
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: root.chipTextColor
            }

            StyledToolTip {
                text: root.grounding
                    ? Translation.tr("Computed from what the turn used: %1").arg(root.grounding.basis)
                    : Translation.tr("A lookup ran for this answer and found nothing to back it.")
            }
        }
    }
}
