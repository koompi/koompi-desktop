import QtQuick
import qs.modules.common
import qs.modules.koompi.island.pages.ask
import qs.modules.koompi.island.pages.translate

// Ask the assistant in one line; Tab turns the line into a translator and back.
FocusScope {
    id: root

    property real maxWidth: 0
    property real maxHeight: 0
    readonly property bool available: Config.options.policies.ai !== 0
    readonly property Item initialFocusItem: root.face === "ask" ? askView.focusTarget : translateView.focusTarget

    // a sentence wide for Ask, two panes of one for Translate; the answer stops growing at the cap and scrolls
    readonly property real askWidth: 600
    readonly property real translateWidth: 720
    readonly property real fieldHeight: 48
    readonly property real capHeight: root.maxHeight > 0 ? Math.min(420, root.maxHeight) : 420
    property string face: "ask"

    readonly property real wantWidth: root.face === "ask" ? root.askWidth : root.translateWidth
    implicitWidth: root.maxWidth > 0 ? Math.min(root.wantWidth, root.maxWidth) : root.wantWidth
    implicitHeight: Math.min(root.capHeight, root.face === "ask" ? askView.implicitHeight : translateView.implicitHeight)

    function opened(arg: var): void {
        root.face = String(arg ?? "") === "translate" ? "translate" : "ask";
    }

    function closed(): void {
        translateView.back();
    }

    function toggleFace(): void {
        root.face = root.face === "ask" ? "translate" : "ask";
        root.initialFocusItem?.forceActiveFocus();
    }

    Keys.onPressed: event => {
        const plain = (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) === 0;
        if ((event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) && plain) {
            root.toggleFace();
            event.accepted = true;
        } else if (event.key === Qt.Key_Escape) {
            event.accepted = root.face === "ask" ? askView.cancel() : translateView.back();
        }
    }

    AskView {
        id: askView
        width: root.width
        visible: root.face === "ask"
        focus: root.face === "ask"
        fieldHeight: root.fieldHeight
        capHeight: root.capHeight
        onTranslateRequested: root.toggleFace()
    }

    TranslateView {
        id: translateView
        width: root.width
        visible: root.face === "translate"
        focus: root.face === "translate"
        fieldHeight: root.fieldHeight
        capHeight: root.capHeight
        stacked: root.maxWidth > 0 && root.maxWidth < root.translateWidth
        onAskRequested: root.toggleFace()
    }
}
