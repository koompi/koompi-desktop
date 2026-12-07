pragma Singleton
import QtQuick
import Quickshell
import qs.services
import qs.modules.common.functions

// the rows PeekHost's sources raise, one function per source, so a probe can draw any of them
Singleton {
    // the on-screen display's own kinds: while one shows, GlobalStates.osdVolumeOpen is true
    readonly property var osdKinds: ["volume", "brightness", "gamma", "protection", "message"]

    function volume(level: real, muted: bool): var {
        if (muted)
            return {
                "id": "volume",
                "icon": "volume_off",
                "text": Translation.tr("Muted"),
                "progress": -1
            };
        return {
            "id": "volume",
            "icon": level <= 0 ? "volume_mute" : level < 0.5 ? "volume_down" : "volume_up",
            "text": Translation.tr("Volume"),
            "progress": Math.max(0, level)
        };
    }

    function brightness(level: real, nightLight: bool): var {
        return {
            "id": "brightness",
            "icon": nightLight ? "routine" : "light_mode",
            "text": Translation.tr("Brightness"),
            "progress": Math.max(0, level)
        };
    }

    function gamma(percent: real): var {
        return {
            "id": "gamma",
            "icon": "wb_twilight",
            "text": Translation.tr("Gamma"),
            "progress": Math.max(0, percent) / 100
        };
    }

    function protection(reason: string): var {
        return {
            "id": "protection",
            "icon": "dangerous",
            "text": reason,
            "progress": -1,
            "tone": "error"
        };
    }

    function layout(name: string): var {
        return {
            "id": "layout",
            "icon": "keyboard",
            "text": name,
            "progress": -1
        };
    }

    // a notification: its app's icon and name and one line, "+more" for the ones behind it. It stays until Notices
    // takes it down, and a click on it calls open
    function notice(notif: var, more: int, open: var): var {
        const line = (notif.summary || notif.body.replace(/<[^>]*>/g, "")).split("\n")[0].trim();
        return {
            "id": "notice",
            "icon": "",
            "text": line,
            "progress": -1,
            "stays": true,
            "open": open,
            "notice": {
                "key": notif.notificationId,
                "app": notif.appName === line ? "" : notif.appName,
                "appIcon": notif.appIcon,
                "image": notif.image,
                "symbol": NotificationUtils.findSuitableMaterialSymbol(line),
                "text": line,
                "more": Math.max(0, more)
            }
        };
    }

    // Kiri's dictation: held until DictationPeek takes it down; DictationRow draws it from the Dictation service
    function dictation(): var {
        return {
            "id": "dictation",
            "icon": "",
            "text": "",
            "progress": -1,
            "stays": true
        };
    }

    // koompi-osd's line: progress 0 to 100, below 0 for no bar; duration in ms, 0 or less for osd.timeout
    function message(icon: string, text: string, progress: int, duration: int): var {
        return {
            "id": "message",
            "icon": icon,
            "text": text,
            "progress": progress < 0 ? -1 : Math.min(progress, 100) / 100,
            "duration": Math.max(0, duration)
        };
    }
}
