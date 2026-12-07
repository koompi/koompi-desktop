import QtQuick
import qs.modules.common
import qs.modules.koompi.island
import qs.modules.koompi.island.pages.translate

// Text in one pane, its translation in the other, online and only on Enter; Tab goes back to Ask.
FocusScope {
    id: root

    property real maxWidth: 0
    property real maxHeight: 0
    // set by IslandPageStack
    property var island: null
    // Translate began as Ask's second face, and it shows where Ask does
    readonly property bool available: Config.options.policies.ai !== 0
    readonly property Item initialFocusItem: view.focusTarget

    // two panes of a sentence each side by side; narrower than this, one above the other
    readonly property real wantWidth: 720
    readonly property real capHeight: root.maxHeight > 0 ? Math.min(IslandMetrics.textCap, root.maxHeight) : IslandMetrics.textCap

    implicitWidth: root.maxWidth > 0 ? Math.min(root.wantWidth, root.maxWidth) : root.wantWidth
    implicitHeight: Math.min(root.capHeight, view.implicitHeight)

    // a page built on show is never hidden first, so the list is asked for here, not on a change of visibility
    function opened(arg: var): void {
        view.loadLanguages();
    }

    function closed(): void {
        view.back();
    }

    function toAsk(): void {
        root.island?.switchTo("ask");
    }

    Keys.onPressed: event => {
        const plain = (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) === 0;
        if ((event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) && plain) {
            root.toAsk();
            event.accepted = true;
        } else if (event.key === Qt.Key_Escape) {
            event.accepted = view.back();
        }
    }

    TranslateView {
        id: view
        width: root.width
        focus: true
        fieldHeight: IslandMetrics.fieldHeight
        capHeight: root.capHeight
        stacked: root.maxWidth > 0 && root.maxWidth < root.wantWidth
        onAskRequested: root.toAsk()
    }
}
