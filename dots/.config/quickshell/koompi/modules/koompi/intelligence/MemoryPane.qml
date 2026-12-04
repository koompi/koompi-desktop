import qs.modules.common
import qs.modules.koompi.aiChat.memory
import QtQuick

// J05 built the browser to be embeddable and it is embedded, not reimplemented.
// The standalone memory window mounts this same item.
FocusScope {
    id: root

    MemoryBrowser {
        anchors.fill: parent
        active: true
        framed: false
    }
}
