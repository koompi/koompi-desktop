import qs.modules.koompi.intelligence
import qs.modules.koompi.aiChat
import qs.services
import QtQuick

// The full chat in one column; a transcript as wide as a 1920 px screen is unreadable.
FocusScope {
    id: root

    Component.onCompleted: {
        chat.transcriptItem.resumeY = Ai.messageIDs.length > 0 ? IntelligenceContext.chatScrollY : -1;
        chat.forceActiveFocus();
    }
    Component.onDestruction: IntelligenceContext.chatScrollY = chat.transcriptItem.place

    AiChat {
        id: chat
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(920, root.width)
    }
}
