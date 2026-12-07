import QtQuick
import qs.modules.common
import qs.modules.koompi.island
import qs.modules.koompi.island.pages.ask

// Ask the assistant in one line; Tab goes to Translate, the page after it, and Tab there comes back.
FocusScope {
    id: root

    property real maxWidth: 0
    property real maxHeight: 0
    // set by IslandPageStack
    property var island: null
    readonly property bool available: Config.options.policies.ai !== 0
    readonly property Item initialFocusItem: askView.focusTarget

    // a sentence wide; the answer stops growing at the cap and scrolls
    readonly property real wantWidth: 600
    readonly property real capHeight: root.maxHeight > 0 ? Math.min(IslandMetrics.textCap, root.maxHeight) : IslandMetrics.textCap

    implicitWidth: root.maxWidth > 0 ? Math.min(root.wantWidth, root.maxWidth) : root.wantWidth
    implicitHeight: Math.min(root.capHeight, askView.implicitHeight)

    function toTranslate(): void {
        root.island?.switchTo("translate");
    }

    Keys.onPressed: event => {
        const plain = (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) === 0;
        if ((event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) && plain) {
            root.toTranslate();
            event.accepted = true;
        } else if (event.key === Qt.Key_Escape) {
            event.accepted = askView.cancel();
        }
    }

    AskView {
        id: askView
        width: root.width
        focus: true
        fieldHeight: IslandMetrics.fieldHeight
        capHeight: root.capHeight
        onTranslateRequested: root.toTranslate()
    }
}
