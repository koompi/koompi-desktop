pragma ComponentBehavior: Bound
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell

// one row per app that plays: its icon mutes it, the slider sets every stream it plays
ColumnLayout {
    id: root

    readonly property var scheme: root.QsWindow.window?.scheme ?? CcMetrics.theme
    property bool ready: false

    function sync(): void {
        const playing = Audio.playingApps;
        for (let i = rows.count - 1; i >= 0; i--) {
            const away = !playing.includes(rows.get(i).name);
            rows.setProperty(i, "leaving", away);
            if (!away)
                rows.setProperty(i, "gone", false);
        }
        for (const name of playing) {
            if (!root.listed(name))
                rows.append({ name: name, leaving: false, gone: false });
        }
    }
    function listed(name: string): bool {
        for (let i = 0; i < rows.count; i++) {
            if (rows.get(i).name === name)
                return true;
        }
        return false;
    }
    // a row goes from the model once it has folded away, not while it folds
    function sweep(): void {
        for (let i = rows.count - 1; i >= 0; i--) {
            if (rows.get(i).gone && rows.get(i).leaving)
                rows.remove(i);
        }
    }

    Layout.fillWidth: true
    spacing: 0
    visible: rows.count > 0
    Component.onCompleted: {
        root.sync();
        root.ready = true;
    }

    Connections {
        target: Audio
        function onPlayingAppsChanged() {
            root.sync();
        }
    }
    ListModel {
        id: rows
    }
    Repeater {
        model: rows
        delegate: AppRow {}
    }

    component AppRow: Item {
        id: row

        required property int index
        required property string name
        required property bool leaving
        readonly property list<var> streams: Audio.appStreams(row.name)
        readonly property real live: row.streams.length ? Math.max(...row.streams.map(node => node.audio.volume)) : -1
        // a leaving row keeps what it showed while it folds away
        property real volume: 0
        property bool muted: false
        property string icon: ""
        property bool shown: false

        function step(delta: real): void {
            Audio.setAppVolume(row.name, Math.max(0, Math.min(1, bar.value + delta)));
        }
        function toggleMute(): void {
            Audio.setAppMuted(row.name, !row.muted);
        }

        onLiveChanged: if (row.live >= 0) row.volume = row.live
        Component.onCompleted: {
            row.icon = AppSearch.guessIcon(Audio.appIcon(row.name));
            if (row.live >= 0) row.volume = row.live;
            row.shown = true;
        }
        Binding {
            target: row
            property: "muted"
            when: row.streams.length > 0
            value: row.streams.every(node => node.audio.muted)
            restoreMode: Binding.RestoreNone
        }

        objectName: "cc-app-volume"
        Layout.fillWidth: true
        implicitHeight: row.shown && !row.leaving ? CcMetrics.rowHeight : 0
        opacity: row.shown && !row.leaving ? 1 : 0
        clip: true
        activeFocusOnTab: !row.leaving
        Accessible.role: Accessible.Slider
        Accessible.name: row.name
        onImplicitHeightChanged: {
            if (row.leaving && row.implicitHeight === 0) {
                rows.setProperty(row.index, "gone", true);
                Qt.callLater(root.sweep);
            }
        }

        Behavior on implicitHeight {
            enabled: root.ready
            animation: Appearance.animation.elementMove.numberAnimation.createObject(row)
        }
        Behavior on opacity {
            enabled: root.ready
            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(row)
        }

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Left || event.key === Qt.Key_Right) {
                row.step(event.key === Qt.Key_Left ? -0.05 : 0.05);
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                row.toggleMute();
                event.accepted = true;
            }
        }

        CcFocusRing {
            scheme: root.scheme
            radius: Appearance.rounding.small
        }

        RowLayout {
            anchors {
                left: parent.left
                right: parent.right
                verticalCenter: parent.verticalCenter
                leftMargin: Appearance.spacing.normal
                rightMargin: Appearance.spacing.normal
            }
            height: CcMetrics.rowHeight
            spacing: Appearance.spacing.small

            Item {
                objectName: "cc-app-mute"
                Layout.preferredWidth: CcMetrics.plate
                Layout.preferredHeight: CcMetrics.plate
                AppIconPlate {
                    anchors.centerIn: parent
                    size: CcMetrics.plate - 4
                    iconName: row.icon
                    label: row.name
                    opacity: row.muted ? 0.4 : 1
                }
                MaterialSymbol {
                    visible: row.muted
                    anchors {
                        right: parent.right
                        bottom: parent.bottom
                    }
                    iconSize: 16
                    fill: 1
                    color: root.scheme.fg
                    text: "volume_off"
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: row.toggleMute()
                }
            }

            StyledText {
                Layout.preferredWidth: Math.round(row.width * 0.28)
                elide: Text.ElideRight
                textFormat: Text.PlainText
                font.pixelSize: Appearance.font.pixelSize.small
                color: root.scheme.fg
                text: row.name
            }

            StyledSlider {
                id: bar
                Layout.fillWidth: true
                configuration: StyledSlider.Configuration.S
                stopIndicatorValues: []
                focusPolicy: Qt.NoFocus
                highlightColor: row.muted ? root.scheme.subtext : root.scheme.accent
                handleColor: row.muted ? root.scheme.subtext : root.scheme.accent
                trackColor: root.QsWindow.window?.fill ?? Appearance.colors.colSecondaryContainer
                value: Math.min(1, row.volume)
                onMoved: Audio.setAppVolume(row.name, value)
            }

            StyledText {
                id: percent
                Layout.preferredWidth: Math.ceil(wide.advanceWidth)
                horizontalAlignment: Text.AlignRight
                font.pixelSize: Appearance.font.pixelSize.small
                font.weight: Font.DemiBold
                font.features: {
                    "tnum": 1
                }
                color: root.scheme.fg
                text: `${Math.round(bar.value * 100)}%`

                TextMetrics {
                    id: wide
                    font: percent.font
                    text: "100%"
                }
            }
        }
    }
}
