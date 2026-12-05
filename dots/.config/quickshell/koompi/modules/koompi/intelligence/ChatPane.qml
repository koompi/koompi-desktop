import qs.modules.koompi.intelligence
import qs.modules.koompi.aiChat
import qs.services
import QtQuick

// The full chat in one column of 720 at most: past that a line of text is too long to read.
FocusScope {
    id: root
    // the window's Tab walk reads the chat's stops (AiChat.tabGroups)
    readonly property Item chatItem: chat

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
        width: Math.min(720, root.width)
    }
}
