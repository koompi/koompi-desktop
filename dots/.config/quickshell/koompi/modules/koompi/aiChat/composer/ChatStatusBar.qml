import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.koompi.aiChat
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

/**
 * What is answering, whether it can be reached and whether memory is running -
 * plus the one action that fixes whatever is wrong. The first line can sit in
 * another item, routeHost, so the model is named where it is picked.
 */
ColumnLayout {
    id: root

    property bool stalled: false
    property bool active: true
    property Item routeHost: null
    // the composer's box: a tooltip on the row hosted there opens above it, clear of the field
    property Item tipCeiling: null
    signal stopRequested()
    signal retryRequested()
    signal modelPickerRequested()
    signal keyRequested()
    // the window's Tab walk takes the model's name (it opens the picker) and the fixes, each in its place
    readonly property Item modelButton: modelText
    readonly property Item fixRow: troubleRow

    readonly property var currentModel: Ai.getModel()
    readonly property string endpoint: root.currentModel?.endpoint ?? ""
    readonly property bool onThisMachine: root.endpoint.includes("127.0.0.1") || root.endpoint.includes("localhost") || root.endpoint.includes("[::1]")
    readonly property string modelName: root.currentModel?.name ?? Translation.tr("No model")
    readonly property bool needsKey: (root.currentModel?.requires_key ?? false) && !Ai.currentModelHasApiKey
    readonly property bool usesPlan: (root.currentModel?.auth ?? "") === "chatgpt"
    readonly property bool needsSignIn: root.usesPlan && ChatGptAccount.known && !ChatGptAccount.signedIn
    readonly property string routeLabel: Ai.autoRoute.active ? Ai.autoRoute.label : root.usesPlan ? Translation.tr("Using ChatGPT plan") : ""
    readonly property string routeKey: [root.onThisMachine ? "computer" : "cloud", root.modelName, root.routeLabel].join("\n")
    // what the icon, the name and the label show: under Automatic it swaps at the dip of one fade
    property string shownKey: ""
    readonly property var shown: root.shownKey.split("\n")
    property real routeOpacity: 1
    readonly property string host: {
        const match = root.endpoint.match(/^[a-z]+:\/\/([^/]+)/);
        return match ? match[1] : root.endpoint;
    }
    readonly property string probeUrl: root.endpoint.replace(/\/chat\/completions.*$/, "/models")

    // "" while nothing has been measured yet: an unprobed backend is not a broken one.
    property string reachable: ""
    property int probeFailures: 0

    readonly property bool memoryOn: MemoryService.ready

    readonly property string trouble: {
        if (root.stalled)
            return "stalled";
        if (root.onThisMachine && root.reachable === "no")
            return "unreachable";
        if (root.needsKey)
            return "nokey";
        if (root.needsSignIn)
            return "signin";
        return "";
    }

    spacing: 2

    onRouteKeyChanged: {
        if (Ai.autoRoute.active && root.shownKey.length > 0) {
            routeSwap.restart();
            return;
        }
        routeSwap.stop();
        root.routeOpacity = 1;
        root.shownKey = root.routeKey;
    }
    Component.onCompleted: root.shownKey = root.routeKey

    SequentialAnimation {
        id: routeSwap
        NumberAnimation {
            target: root
            property: "routeOpacity"
            to: 0
            duration: Appearance.animation.elementMoveFast.duration / 2
            easing.type: Appearance.animation.elementMoveFast.type
            easing.bezierCurve: Appearance.animation.elementMoveFast.bezierCurve
        }
        ScriptAction {
            script: root.shownKey = root.routeKey
        }
        NumberAnimation {
            target: root
            property: "routeOpacity"
            to: 1
            duration: Appearance.animation.elementMoveFast.duration / 2
            easing.type: Appearance.animation.elementMoveFast.type
            easing.bezierCurve: Appearance.animation.elementMoveFast.bezierCurve
        }
    }

    function tipY(item, tip) {
        const lift = tip.implicitHeight + Appearance.spacing.small;
        return root.tipCeiling ? item.mapFromItem(root.tipCeiling, 0, 0).y - lift : -lift;
    }

    function probeNow() {
        // LiteRT-LM answers one request at a time, so probing mid-turn would queue
        // behind the answer and read as a failure.
        if (!root.active || !root.onThisMachine || Ai.requestActive || backendProbe.running)
            return;
        backendProbe.running = true;
    }

    Process {
        id: backendProbe
        command: ["curl", "-sf", "-o", "/dev/null", "-m", "4", root.probeUrl]
        onExited: exitCode => {
            if (exitCode === 0) {
                root.probeFailures = 0;
                root.reachable = "yes";
            } else {
                root.probeFailures += 1;
                if (root.probeFailures >= 2)
                    root.reachable = "no";
            }
        }
    }

    Process {
        id: restartBackend
        command: ["systemctl", "--user", "restart", "litert-lm"]
        onExited: {
            root.probeFailures = 0;
            root.reachable = "";
            probeTimer.restart();
        }
    }

    // Only while the window is open: the local backend is socket-activated and
    // idle-exits, so a probe from a closed window starts a 1 GB server at login
    // and keeps it resident forever.
    Timer {
        id: probeTimer
        interval: 15000
        repeat: true
        running: root.active && root.onThisMachine && GlobalStates.intelligenceOpen
        triggeredOnStart: true
        onTriggered: root.probeNow()
    }

    Connections {
        target: Ai
        function onRequestActiveChanged() {
            if (Ai.requestActive) {
                // A turn in flight is proof the backend answered.
                root.probeFailures = 0;
                root.reachable = "yes";
            } else {
                probeTimer.restart();
            }
        }
    }

    RowLayout {
        parent: root.routeHost ?? root
        Layout.alignment: Qt.AlignHCenter
        spacing: 8

        Rectangle { // only when the model cannot answer: the glyph beside it already says where it runs
            objectName: "reachDot"
            visible: root.trouble.length > 0
            implicitWidth: 8
            implicitHeight: 8
            radius: width / 2
            color: Appearance.colors.colError

            MouseArea {
                id: healthArea
                anchors.fill: parent
                anchors.margins: -6
                hoverEnabled: true
                StyledToolTip {
                    id: healthTip
                    y: healthTip.visible ? root.tipY(healthArea, healthTip) : 0
                    extraVisibleCondition: false
                    alternativeVisibleCondition: healthArea.containsMouse
                    text: root.trouble === "stalled" ? Translation.tr("Answering, but nothing has arrived for a minute")
                        : root.trouble === "unreachable" ? Translation.tr("Nothing is listening on %1").arg(root.host)
                        : root.trouble === "signin" ? Translation.tr("Sign in to ChatGPT to use %1").arg(root.modelName)
                        : Translation.tr("%1 needs an API key").arg(root.modelName)
                }
            }
        }

        MaterialSymbol {
            objectName: "routeIcon"
            opacity: root.routeOpacity
            text: root.shown[0]
            iconSize: Appearance.font.pixelSize.large
            color: Appearance.colors.colOnSurfaceVariant
        }

        StyledText {
            id: modelText
            objectName: "routeModel"
            opacity: root.routeOpacity
            Layout.maximumWidth: 160
            font.pixelSize: Appearance.font.pixelSize.small
            color: Appearance.colors.colOnLayer2
            elide: Text.ElideRight
            text: root.shown[1] ?? ""
            // Tab reaches the name as it reaches a button, and Enter or Space opens the picker, as a click does
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: root.modelName
            Keys.onPressed: event => {
                if ([Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space].includes(event.key) && (event.modifiers & ~Qt.KeypadModifier) === Qt.NoModifier) {
                    if (!event.isAutoRepeat)
                        root.modelPickerRequested();
                    event.accepted = true;
                }
            }

            FocusRing {
                anchors.margins: -Appearance.spacing.small
                radius: Appearance.rounding.small
            }

            MouseArea {
                id: modelArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.modelPickerRequested()
                StyledToolTip {
                    id: modelTip
                    y: modelTip.visible ? root.tipY(modelArea, modelTip) : 0
                    extraVisibleCondition: false
                    alternativeVisibleCondition: modelArea.containsMouse
                    text: (root.onThisMachine
                            ? Translation.tr("Runs on this machine. Nothing you type leaves it.")
                            : Translation.tr("Runs on someone else's machine. What you type is sent there."))
                        + "\n" + root.endpoint
                        + "\n" + Translation.tr("Click to switch model")
                }
            }
        }

        StyledText { // the model is paid for by the ChatGPT sign-in, not a key
            objectName: "routeLabel"
            visible: text.length > 0
            opacity: root.routeOpacity
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colOnSurfaceVariant
            text: root.shown[2] ?? ""
        }

        Rectangle { // separator
            implicitWidth: 4
            implicitHeight: 4
            radius: width / 2
            color: Appearance.colors.colOutlineVariant
        }

        MaterialSymbol {
            id: memoryIcon
            text: root.memoryOn ? "database" : "database_off"
            iconSize: Appearance.font.pixelSize.large
            color: root.memoryOn ? Appearance.colors.colOnSurfaceVariant : Appearance.colors.colOutlineVariant

            MouseArea {
                id: memoryArea
                anchors.fill: parent
                hoverEnabled: true
                StyledToolTip {
                    id: memoryTip
                    y: memoryTip.visible ? root.tipY(memoryArea, memoryTip) : 0
                    extraVisibleCondition: false
                    alternativeVisibleCondition: memoryArea.containsMouse
                    text: root.memoryOn
                        ? Translation.tr("Remembering across sessions")
                        : Translation.tr("Not remembering: koompi-agent-memd is not running")
                }
            }
        }
    }

    RowLayout { // What is wrong, and what fixes it
        id: troubleRow
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignHCenter
        visible: root.trouble.length > 0
        spacing: 5

        StyledText {
            Layout.fillWidth: true
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colError
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            text: root.trouble === "stalled" ? Translation.tr("No answer for a minute")
                : root.trouble === "unreachable" ? Translation.tr("Nothing is listening on %1").arg(root.host)
                : root.trouble === "signin" ? (ChatGptAccount.signingIn ? Translation.tr("Finish signing in in your browser.") : Translation.tr("Sign in to ChatGPT to use %1").arg(root.modelName))
                : Translation.tr("%1 needs an API key").arg(root.modelName)
        }

        ApiCommandButton {
            visible: root.trouble === "stalled"
            buttonText: Translation.tr("Stop")
            onClicked: root.stopRequested()
        }
        ApiCommandButton {
            visible: root.trouble === "stalled"
            buttonText: Translation.tr("Retry")
            onClicked: root.retryRequested()
        }
        ApiCommandButton {
            visible: (root.trouble === "unreachable" || root.trouble === "stalled") && root.onThisMachine
            buttonText: restartBackend.running ? Translation.tr("Restarting…") : Translation.tr("Restart it")
            onClicked: {
                if (!restartBackend.running)
                    restartBackend.running = true;
            }
            StyledToolTip {
                y: parent.height + Appearance.spacing.small
                text: Translation.tr("systemctl --user restart litert-lm")
            }
        }
        ApiCommandButton {
            visible: root.trouble === "signin" && !ChatGptAccount.signingIn
            buttonText: Translation.tr("Continue with ChatGPT")
            onClicked: ChatGptAccount.signIn()
        }
        ApiCommandButton {
            visible: root.trouble === "nokey"
            buttonText: Translation.tr("Set key")
            onClicked: root.keyRequested()
            StyledToolTip {
                y: parent.height + Appearance.spacing.small
                text: Translation.tr("Puts /key in the composer. The key is stored in the keyring, not in a file.")
            }
        }
    }
}
