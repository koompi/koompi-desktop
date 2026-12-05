import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.settings.ai

/**
 * Settings > AI. Everything the assistant reads, in the one place a
 * person can find it, instead of behind slash commands typed into a chat.
 *
 * Model, endpoint and temperature live in `Persistent.states.ai.*` rather than
 * `Config.options.ai.*`, because that is where the engine reads them.
 */
ContentPage {
    id: root
    forceWidth: true

    // "auto", "local" and "remote" are slots. Anything else in the state file is a
    // stale model id that the engine migrates to "remote" on its next start, so
    // show what the engine will show rather than the raw string. Policy 2 is
    // local-only and leaves no remote slot at all.
    readonly property bool remoteAllowed: Config.options.policies.ai !== 2
    readonly property string storedModel: Persistent.states.ai.model
    readonly property string modelSlot: !root.remoteAllowed ? "local"
        : root.storedModel === "local" || root.storedModel === "auto" ? root.storedModel : "remote"
    // Automatic falls back to this machine, so its fields are the ones it can use
    readonly property bool localModel: root.modelSlot !== "remote"
    readonly property bool autoOffered: root.modelSlot === "auto" || (Ai.autoRoute?.available ?? false)

    ContentSection {
        icon: "neurology"
        title: Translation.tr("Model")

        ConfigSelectionArray {
            visible: root.remoteAllowed
            currentValue: root.modelSlot
            onSelected: newValue => {
                Persistent.states.ai.model = newValue;
            }
            options: (root.autoOffered ? [
                    {
                        displayName: Translation.tr("Automatic"),
                        icon: "alt_route",
                        value: "auto"
                    }
                ] : []).concat([
                    {
                        displayName: Translation.tr("On this machine"),
                        icon: "sync_saved_locally",
                        value: "local"
                    },
                    {
                        displayName: Translation.tr("Remote"),
                        icon: "cloud",
                        value: "remote"
                    }
                ])
        }

        ContentSubsection {
            title: Translation.tr("Local model")
            tooltip: Translation.tr("LiteRT-LM serves one request at a time on 127.0.0.1:9379.\nRun 'litert-lm list' for the model names it has on disk.")
            visible: root.localModel

            ConfigRow {
                uniform: true
                MaterialTextArea {
                    Layout.fillWidth: true
                    placeholderText: Translation.tr("Model name, e.g. gemma4-e4b")
                    text: Persistent.states.ai.localModel
                    onTextChanged: Persistent.states.ai.localModel = text
                }
                MaterialTextArea {
                    Layout.fillWidth: true
                    placeholderText: Translation.tr("Endpoint")
                    text: Persistent.states.ai.localEndpoint
                    onTextChanged: Persistent.states.ai.localEndpoint = text
                }
            }
        }

        ContentSubsection {
            title: Translation.tr("Remote model")
            tooltip: Translation.tr("Its API key is set under Providers below, and kept in the keyring.")
            visible: !root.localModel

            ConfigRow {
                uniform: true
                MaterialTextArea {
                    Layout.fillWidth: true
                    placeholderText: Translation.tr("Model name")
                    text: Persistent.states.ai.remoteModel
                    onTextChanged: Persistent.states.ai.remoteModel = text
                }
                MaterialTextArea {
                    Layout.fillWidth: true
                    placeholderText: Translation.tr("Endpoint (blank for the model's own)")
                    text: Persistent.states.ai.remoteEndpoint
                    onTextChanged: Persistent.states.ai.remoteEndpoint = text
                }
            }
            ConfigSelectionArray {
                currentValue: Persistent.states.ai.remoteFormat
                onSelected: newValue => {
                    Persistent.states.ai.remoteFormat = newValue;
                }
                options: [
                    {
                        displayName: Translation.tr("Inferred"),
                        value: ""
                    },
                    {
                        displayName: Translation.tr("OpenAI"),
                        value: "openai"
                    },
                    {
                        displayName: Translation.tr("Gemini"),
                        value: "gemini"
                    },
                    {
                        displayName: Translation.tr("Mistral"),
                        value: "mistral"
                    }
                ]
            }
        }

        ConfigSlider {
            buttonIcon: "thermostat"
            text: Translation.tr("Temperature")
            value: Persistent.states.ai.temperature
            from: 0
            to: 1
            onValueChanged: {
                Persistent.states.ai.temperature = value;
            }
        }

        ContentSubsection {
            title: Translation.tr("Request deadline")
            tooltip: Translation.tr("Past this the request is killed and the model's slot freed.\nA hung request blocks every other one on this machine.")

            ConfigSpinBox {
                icon: "timer_off"
                text: Translation.tr("Give up on a reply after (s)")
                value: Config.options.ai.requestTimeoutSec
                from: 10
                to: 900
                stepSize: 10
                onValueChanged: {
                    Config.options.ai.requestTimeoutSec = value;
                }
            }
        }
    }

    ProvidersSection {}

    ContentSection {
        icon: "handyman"
        title: Translation.tr("Tools")

        ContentSubsection {
            title: Translation.tr("What the model may call")

            ConfigSelectionArray {
                currentValue: Config.options.ai.tool
                onSelected: newValue => {
                    Config.options.ai.tool = newValue;
                }
                options: [
                    {
                        displayName: Translation.tr("Functions"),
                        icon: "function",
                        value: "functions"
                    },
                    {
                        displayName: Translation.tr("Built-in search"),
                        icon: "travel_explore",
                        value: "search"
                    },
                    {
                        displayName: Translation.tr("None"),
                        icon: "close",
                        value: "none"
                    }
                ]
            }
        }

        ConfigSwitch {
            buttonIcon: "search"
            text: Translation.tr("Web search and page fetching")
            checked: Config.options.ai.webSearch
            onCheckedChanged: {
                Config.options.ai.webSearch = checked;
            }
            StyledToolTip {
                text: Translation.tr("search_web and fetch_url, answered by the SearXNG on 127.0.0.1:8888")
            }
        }
        ConfigSwitch {
            buttonIcon: "smart_toy"
            text: Translation.tr("Hand a whole task to an agent")
            checked: Config.options.ai.agentTool
            onCheckedChanged: {
                Config.options.ai.agentTool = checked;
            }
            StyledToolTip {
                text: Translation.tr("ask_agent runs the pi CLI on this machine, unsandboxed")
            }
        }

        ContentSubsection {
            title: Translation.tr("Research mode")

            ConfigRow {
                uniform: true
                ConfigSpinBox {
                    icon: "repeat"
                    text: Translation.tr("Iterations")
                    value: Config.options.ai.research.maxIterations
                    from: 1
                    to: 20
                    stepSize: 1
                    onValueChanged: {
                        Config.options.ai.research.maxIterations = value;
                    }
                }
                ConfigSpinBox {
                    icon: "function"
                    text: Translation.tr("Tool calls each")
                    value: Config.options.ai.research.toolBudget
                    from: 1
                    to: 10
                    stepSize: 1
                    onValueChanged: {
                        Config.options.ai.research.toolBudget = value;
                    }
                }
            }
        }
    }

    ContentSection {
        icon: "encrypted"
        title: Translation.tr("Approvals")

        ConfigSwitch {
            buttonIcon: "terminal"
            text: Translation.tr("Let the agent tool run without asking")
            checked: Config.options.ai.approvals.agent
            onCheckedChanged: {
                Config.options.ai.approvals.agent = checked;
            }
            StyledToolTip {
                text: Translation.tr("ask_agent gets an unsandboxed shell, so this is one switch rather than a list")
            }
        }

        ContentSubsection {
            title: Translation.tr("Commands you said yes to for good")

            StyledText {
                Layout.fillWidth: true
                visible: Config.options.ai.approvals.shellRules.length === 0
                text: Translation.tr("Nothing yet. Choosing \"Always\" on a command approval adds it here.")
                color: Appearance.colors.colSubtext
                wrapMode: Text.Wrap
            }

            Repeater {
                model: Config.options.ai.approvals.shellRules
                delegate: RowLayout {
                    id: ruleRow
                    required property string modelData
                    Layout.fillWidth: true
                    spacing: 8

                    StyledText {
                        Layout.fillWidth: true
                        text: ruleRow.modelData
                        font.family: Appearance.font.family.monospace
                        elide: Text.ElideRight
                    }
                    RippleButtonWithIcon {
                        materialIcon: "delete"
                        mainText: Translation.tr("Revoke")
                        onClicked: {
                            Config.options.ai.approvals.shellRules =
                                Config.options.ai.approvals.shellRules.filter(rule => rule !== ruleRow.modelData);
                        }
                    }
                }
            }

            RippleButtonWithIcon {
                visible: Config.options.ai.approvals.shellRules.length > 0
                materialIcon: "delete_sweep"
                mainText: Translation.tr("Revoke all")
                onClicked: {
                    Config.options.ai.approvals.shellRules = [];
                }
            }
        }
    }

    MemorySection {}

    ContentSection {
        icon: "article"
        title: Translation.tr("System prompt")

        NoticeBox {
            Layout.fillWidth: true
            materialIcon: Config.systemPromptOverridden ? "warning" : "check_circle"
            text: Config.systemPromptOverridden
                ? Translation.tr("The prompt below is the one in your own config file. It overrides the sections KOOMPI ships, and it will keep overriding them after an update.\n\nLive: %1").arg(Config.systemPromptSource)
                : Translation.tr("The prompt below is the one KOOMPI ships, composed from one file per section.\n\nLive: %1").arg(Config.systemPromptSource)
        }

        RippleButtonWithIcon {
            visible: Config.systemPromptOverridden
            materialIcon: "restore"
            mainText: Translation.tr("Use the shipped prompt instead")
            onClicked: {
                Config.options.ai.systemPrompt = Config.composedSystemPrompt;
            }
        }

        MaterialTextArea {
            Layout.fillWidth: true
            // the one value of several lines: Enter types a newline
            multiline: true
            placeholderText: Translation.tr("System prompt")
            text: Config.options.ai.systemPrompt
            font.family: Appearance.font.family.monospace
            onTextChanged: {
                Qt.callLater(() => {
                    Config.options.ai.systemPrompt = text;
                });
            }
        }
    }

    ContentSection {
        icon: "chat"
        title: Translation.tr("Chat")

        ConfigSwitch {
            buttonIcon: "history"
            text: Translation.tr("Reopen the last conversation at login")
            checked: Config.options.ai.restoreSession
            onCheckedChanged: {
                Config.options.ai.restoreSession = checked;
            }
        }
        ConfigSwitch {
            buttonIcon: "animation"
            text: Translation.tr("Fade replies in as they arrive")
            checked: Config.options.sidebar.ai.textFadeIn
            onCheckedChanged: {
                Config.options.sidebar.ai.textFadeIn = checked;
            }
        }
        ConfigSwitch {
            buttonIcon: "bug_report"
            text: Translation.tr("Offer the developer commands")
            checked: Config.options.ai.debugCommands
            onCheckedChanged: {
                Config.options.ai.debugCommands = checked;
            }
        }
    }
}
