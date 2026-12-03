import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import qs.modules.koompi.island

ColumnLayout {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    property alias field: urlField

    signal done

    function save(): void {
        if (GoogleCalendar.connect(urlField.text))
            root.done();
    }

    spacing: Appearance.spacing.small

    StyledText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        font.pixelSize: Appearance.font.pixelSize.smaller
        color: root.scheme.subtext
        text: Translation.tr("Google Calendar > Settings > your calendar > Secret address in iCal format. Paste it here.")
    }

    ToolbarTextField {
        id: urlField
        objectName: "day-calendar-url"
        Layout.fillWidth: true
        Layout.fillHeight: false
        padding: Appearance.spacing.small
        leftPadding: Appearance.spacing.normal
        colBackground: root.scheme.element
        color: root.scheme.fg
        placeholderTextColor: root.scheme.subtext
        selectionColor: root.scheme.accent
        selectedTextColor: root.scheme.onAccent
        placeholderText: Translation.tr("https://calendar.google.com/calendar/ical/.../basic.ics")
        text: GoogleCalendar.url
        onAccepted: root.save()
    }

    StyledText {
        Layout.fillWidth: true
        visible: GoogleCalendar.error.length > 0
        wrapMode: Text.Wrap
        font.pixelSize: Appearance.font.pixelSize.smaller
        color: root.scheme.error
        text: GoogleCalendar.error
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.small

        Item {
            Layout.fillWidth: true
        }
        IslandPill {
            label: Translation.tr("Cancel")
            onClicked: root.done()
        }
        IslandPill {
            primary: true
            label: GoogleCalendar.connected ? Translation.tr("Save") : Translation.tr("Connect")
            onClicked: root.save()
        }
    }

    IslandPill {
        // the address is a secret the user would have to dig out again, so it takes a second press
        property bool sure: false
        visible: GoogleCalendar.connected
        label: sure ? Translation.tr("Press again to disconnect") : Translation.tr("Disconnect")
        onClicked: {
            if (!sure) {
                sure = true;
                return;
            }
            GoogleCalendar.disconnect();
            root.done();
        }
    }

    Item {
        Layout.fillHeight: true
    }
}
