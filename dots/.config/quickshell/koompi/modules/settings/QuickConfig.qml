import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

ContentPage {
    forceWidth: true

    Process {
        id: randomWallProc
        property string status: ""
        property string scriptPath: `${Directories.scriptPath}/colors/random/random_library_wall.sh`
        command: ["bash", "-c", FileUtils.trimFileProtocol(randomWallProc.scriptPath)]
        stdout: SplitParser {
            onRead: data => {
                randomWallProc.status = data.trim();
            }
        }
    }

    component SmallLightDarkPreferenceButton: RippleButton {
        id: smallLightDarkPreferenceButton
        required property string mode
        property color colText: toggled ? Appearance.colors.colOnSelected : Appearance.colors.colOnSelectionTrack
        padding: 5
        Layout.fillWidth: true
        toggled: DarkMode.mode === mode
        colBackground: Appearance.colors.colSelectionTrack
        colBackgroundHover: Appearance.colors.colSelectionTrackHover
        colRipple: Appearance.colors.colSelectionTrackActive
        colBackgroundToggled: Appearance.colors.colSelected
        colBackgroundToggledHover: Appearance.colors.colSelectedHover
        colRippleToggled: Appearance.colors.colSelectedActive
        onClicked: {
            if (mode === "auto")
                DarkMode.setAutomatic(true);
            else
                DarkMode.setMode(mode === "dark");
        }
        contentItem: Item {
            anchors.centerIn: parent
            // sized by its column, so the row is tall enough for the icon and the label
            implicitWidth: lightDarkColumn.implicitWidth
            implicitHeight: lightDarkColumn.implicitHeight
            ColumnLayout {
                id: lightDarkColumn
                anchors.centerIn: parent
                spacing: 0
                MaterialSymbol {
                    Layout.alignment: Qt.AlignHCenter
                    iconSize: 30
                    text: smallLightDarkPreferenceButton.mode === "auto" ? "brightness_auto" : (smallLightDarkPreferenceButton.mode === "dark" ? "dark_mode" : "light_mode")
                    color: smallLightDarkPreferenceButton.toggled ? Appearance.colors.colSelectedAccent : smallLightDarkPreferenceButton.colText
                }
                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: smallLightDarkPreferenceButton.mode === "auto" ? Translation.tr("Auto") : (smallLightDarkPreferenceButton.mode === "dark" ? Translation.tr("Dark") : Translation.tr("Light"))
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    font.variableAxes: smallLightDarkPreferenceButton.toggled ? Appearance.font.variableAxes.title : Appearance.font.variableAxes.main
                    color: smallLightDarkPreferenceButton.colText
                }
            }
        }
    }

    // Wallpaper selection
    ContentSection {
        icon: "format_paint"
        title: Translation.tr("Wallpaper")
        Layout.fillWidth: true

        RowLayout {
            Layout.fillWidth: true

            Item {
                implicitWidth: 340
                implicitHeight: 200
                
                StyledImage {
                    id: wallpaperPreview
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    // Per workspace, not the global path: with per-workspace wallpapers on, a pick never
                    // moves the global one.
                    readonly property string path: Wallpapers.forWorkspace(Hyprland.focusedMonitor?.activeWorkspace?.id ?? 1)
                    // A re-roll writes the same filename, so the file changes while the path does not
                    // and an unchanged source is never re-read. The counter rides in the URL fragment:
                    // Qt keys pixmaps on the whole URL and drops the fragment when it opens the file.
                    property int reloads: 0
                    source: path.length > 0 ? `${Qt.resolvedUrl(path)}#${reloads}` : ""
                    cache: false
                    Connections {
                        target: Config
                        function onReloaded() {
                            wallpaperPreview.reloads += 1;
                        }
                    }
                    layer.enabled: true
                    layer.effect: OpacityMask {
                        maskSource: Rectangle {
                            width: 360
                            height: 200
                            radius: Appearance.rounding.normal
                        }
                    }
                }
            }

            ColumnLayout {
                RippleButtonWithIcon {
                    enabled: !randomWallProc.running
                    Layout.fillWidth: true
                    buttonRadius: Appearance.rounding.small
                    materialIcon: "ifl"
                    mainText: randomWallProc.running ? Translation.tr("Be patient...") : Translation.tr("Random: KOOMPI")
                    onClicked: {
                        randomWallProc.scriptPath = `${Directories.scriptPath}/colors/random/random_library_wall.sh`;
                        randomWallProc.running = true;
                    }
                    StyledToolTip {
                        text: Translation.tr("Random wallpaper from the KOOMPI library\nWorks offline, no download")
                    }
                }
                RippleButtonWithIcon {
                    enabled: !randomWallProc.running
                    Layout.fillWidth: true
                    buttonRadius: Appearance.rounding.small
                    materialIcon: "temple_buddhist"
                    mainText: randomWallProc.running ? Translation.tr("Be patient...") : Translation.tr("Random: Cambodian art")
                    onClicked: {
                        randomWallProc.scriptPath = `${Directories.scriptPath}/colors/random/random_cambodia_wall.sh`;
                        randomWallProc.running = true;
                    }
                    StyledToolTip {
                        text: Translation.tr("Digital art of Cambodia from Pixabay, with a key in Settings > Services\nPhotos from Wikimedia Commons without one\nSaved to Pictures/Wallpapers/Cambodia. Super+Alt+Shift+W")
                    }
                }
                RippleButtonWithIcon {
                    enabled: !randomWallProc.running
                    Layout.fillWidth: true
                    buttonRadius: Appearance.rounding.small
                    materialIcon: "gradient"
                    mainText: randomWallProc.running ? Translation.tr("Be patient...") : Translation.tr("Random: Abstract")
                    onClicked: {
                        randomWallProc.scriptPath = `${Directories.scriptPath}/colors/random/random_abstract_wall.sh`;
                        randomWallProc.running = true;
                    }
                    StyledToolTip {
                        text: Translation.tr("Thirteen styles, from silk folds and auroras to topographic lines and retro stripes, drawn on this computer\nWorks offline, a new one every time\nSaved to Pictures/Wallpapers/Abstract. Ctrl+Super+Alt+W")
                    }
                }
                RippleButtonWithIcon {
                    Layout.fillWidth: true
                    materialIcon: "wallpaper"
                    StyledToolTip {
                        text: Translation.tr("Pick wallpaper image on your system")
                    }
                    onClicked: {
                        Quickshell.execDetached(`${Directories.wallpaperSwitchScriptPath}`);
                    }
                    mainContentComponent: Component {
                        RowLayout {
                            spacing: 10
                            StyledText {
                                font.pixelSize: Appearance.font.pixelSize.small
                                text: Translation.tr("Choose file")
                                color: Appearance.colors.colOnSecondaryContainer
                            }
                            RowLayout {
                                spacing: 3
                                KeyboardKey {
                                    key: "Ctrl"
                                }
                                KeyboardKey {
                                    key: Config.options.cheatsheet.superKey || "􀀀"
                                }
                                StyledText {
                                    Layout.alignment: Qt.AlignVCenter
                                    text: "+"
                                }
                                KeyboardKey {
                                    key: "T"
                                }
                            }
                        }
                    }
                }
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    uniformCellSizes: true

                    SmallLightDarkPreferenceButton {
                        Layout.fillHeight: true
                        mode: "light"
                    }
                    SmallLightDarkPreferenceButton {
                        Layout.fillHeight: true
                        mode: "dark"
                    }
                    SmallLightDarkPreferenceButton {
                        Layout.fillHeight: true
                        mode: "auto"
                    }
                }
                StyledText {
                    Layout.fillWidth: true
                    visible: DarkMode.automatic
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: Appearance.colors.colSubtext
                    text: {
                        if (DarkMode.polarDay)
                            return Translation.tr("Light: the sun does not set today");
                        if (DarkMode.polarNight)
                            return Translation.tr("Dark: the sun does not rise today");
                        if (!DarkMode.located)
                            return Translation.tr("No location for this timezone, using 18:00 to 06:00");
                        return Translation.tr("Dark at %1, light at %2").arg(DarkMode.sunsetText).arg(DarkMode.sunriseText);
                    }
                }
            }
        }

        ConfigSwitch {
            buttonIcon: "ev_shadow"
            text: Translation.tr("Transparency")
            checked: Config.options.appearance.transparency.enable
            onCheckedChanged: {
                Config.options.appearance.transparency.enable = checked;
            }
        }

        ConfigSwitch {
            buttonIcon: "motion_photos_off"
            text: Translation.tr("Reduce motion")
            checked: Config.options.appearance.reduceMotion
            onCheckedChanged: {
                Config.options.appearance.reduceMotion = checked;
            }
            StyledToolTip {
                text: Translation.tr("Panels and controls stop sliding and fade quickly, and window animations turn off")
            }
        }
    }

    ContentSection {
        icon: "screenshot_monitor"
        title: Translation.tr("Display")

        ConfigRow {
            ContentSubsection {
                title: Translation.tr("Screen round corner")

                ConfigSelectionArray {
                    currentValue: Config.options.appearance.fakeScreenRounding
                    onSelected: newValue => {
                        Config.options.appearance.fakeScreenRounding = newValue;
                    }
                    options: [
                        {
                            displayName: Translation.tr("No"),
                            icon: "close",
                            value: 0
                        },
                        {
                            displayName: Translation.tr("Yes"),
                            icon: "check",
                            value: 1
                        },
                        {
                            displayName: Translation.tr("When not fullscreen"),
                            icon: "fullscreen_exit",
                            value: 2
                        }
                    ]
                }
            }
            
        }
    }
}
