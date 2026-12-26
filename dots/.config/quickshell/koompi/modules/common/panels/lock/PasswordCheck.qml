import QtQuick
import Quickshell
import Quickshell.Services.Pam

/**
 * One password, asked of the system's own login rules.
 *
 * Quickshell asks in a fork of the whole shell. What another thread held at that moment, the C
 * library's time zone for one, stays held in the fork, and pam_unix needs it to log a wrong
 * password. Such a check never ends, and it would keep every later one, right or wrong, waiting
 * behind it.
 */
Scope {
    id: root

    property alias config: pam.config
    property alias configDirectory: pam.configDirectory
    readonly property alias running: pam.active

    // How long an answer may take.
    property int patience: 10000
    // Twice as long after each one that never came: a PC too busy to answer in time must still
    // let its owner in.
    property int grace: 1

    signal passed()
    // Not this password, or not now. Says why where the system does, as after too many tries.
    signal refused(why: string)
    // No answer.
    signal lost()

    property string password
    property var said: []

    function start(password: string): bool {
        root.stop();
        root.password = password;
        root.said = [];
        // Somebody may have to touch a security key first.
        root.wait(4);
        if (pam.start()) return true;
        root.stop();
        return false;
    }

    function stop() {
        waitTimer.stop();
        root.password = "";
        // Nothing is heard from it after this, not even a success.
        pam.abort();
    }

    function wait(times: int) {
        waitTimer.interval = root.patience * root.grace * times;
        waitTimer.restart();
    }

    Timer {
        id: waitTimer
        onTriggered: {
            root.stop();
            root.grace *= 2;
            root.lost();
        }
    }

    PamContext {
        id: pam

        onPamMessage: {
            if (this.responseRequired) {
                root.wait(1);
                this.respond(root.password);
            } else {
                root.wait(4);
                root.said.push(this.message.trim());
            }
        }

        onCompleted: result => {
            root.stop();
            root.grace = 1;
            if (result == PamResult.Success) {
                root.passed();
            } else {
                root.refused(root.said.join(" "));
            }
        }
    }
}
