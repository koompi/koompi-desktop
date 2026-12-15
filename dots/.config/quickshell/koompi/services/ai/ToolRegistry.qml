import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Io
import "toolRanking.js" as Ranking

/**
 * One declaration per tool, rendered per wire format.
 *
 * An entry is `name`, `description`, `parameters`, `formats`, `enabled`, `hints`
 * (words that rank it for a turn, see toolRanking.js), plus
 * `risk` (safe | reads-system | writes-system | leaves-machine) and `approval`
 * (never | once | always). `risk` is what the approval surface renders;
 * `approval` is what ToolRunner asks before running. The handler lives next to
 * the processes it drives, in ToolRunner.handlers, keyed by the same name.
 *
 * Gemini: https://ai.google.dev/gemini-api/docs/function-calling
 * OpenAI: https://platform.openai.com/docs/guides/function-calling
 */
QtObject {
    id: root

    // The model's own eyes on the web. Without these its only lookup is `recall`,
    // which searches this user's memory rather than the world, so it answers "I have
    // no information" to anything outside its training data. Search goes through the
    // local SearXNG; the answer is still written by whichever model is loaded here.
    readonly property bool webToolsEnabled: Config.options?.ai?.webSearch ?? true

    // A capable agent with a shell, this filesystem and the web, one call deep. The
    // local model cannot read the machine it runs on and will answer hardware
    // questions from training data instead, so anything about *this* box goes here.
    readonly property bool agentToolEnabled: Config.options?.ai?.agentTool ?? true

    readonly property var emptyParameters: ({ "type": "object", "properties": {} })

    // KOOMPI_AI_TOOL_TEXT names a JSON file, {"<tool>": {"description", "parameters":
    // {"<field>": "..."}}}, whose text replaces the descriptions below for one run:
    // the tuning bench (tests/bench/ai) edits tool text the way it edits the prompt.
    property var toolText: null
    readonly property FileView toolTextFile: FileView {
        path: Quickshell.env("KOOMPI_AI_TOOL_TEXT") ?? ""
        blockAllReads: true
        onLoaded: {
            try {
                root.toolText = JSON.parse(text());
            } catch (e) {
                console.warn(`[AI] tool text ${path} unreadable: ${e}`);
            }
        }
    }

    property var extraEntries: [] // tools declared beside their handler: `browser` (BrowserTool.qml)
    readonly property var entries: [
        {
            "name": "switch_to_search_mode",
            "priority": 10,
            "risk": "leaves-machine",
            "approval": "never",
            "description": "Search the web",
            "formats": ["gemini"],
            "enabled": true
        },
        {
            "name": "get_shell_config",
            "priority": 40,
            "risk": "reads-system",
            "approval": "never",
            "hints": "bar panel top bottom position move borderless border theme dark light wallpaper font clock transparent setting settings config change enable disable turn hide",
            "description": "Read the desktop shell's settings (bar, appearance, ...). Without a section it lists the sections and their keys",
            "parameters": { "type": "object", "properties": { "section": { "type": "string", "description": "A section or dotted path, e.g. `bar` or `bar.autoHide`" } } },
            "formats": ["gemini", "openai", "mistral"],
            "enabled": true
        },
        {
            "name": "set_shell_config",
            "priority": 30,
            "risk": "writes-system",
            "approval": "never",
            "hints": "bar panel top bottom position move borderless border theme dark light wallpaper font clock transparent setting settings config change enable disable turn hide",
            "description": "Set a field in the desktop graphical shell config file. Must only be used after `get_shell_config`.",
            "parameters": {
                "type": "object",
                "properties": {
                    "key": {
                        "type": "string",
                        "description": "The key to set, e.g. `bar.borderless`. MUST NOT BE GUESSED, use `get_shell_config` to see what keys are available before setting.",
                    },
                    "value": {
                        "type": "string",
                        "description": "The value to set, e.g. `true`"
                    }
                },
                "required": ["key", "value"]
            },
            "formats": ["gemini", "openai", "mistral"],
            "enabled": true
        },
        {
            "name": "run_shell_command",
            "priority": 70,
            "risk": "writes-system",
            "approval": "once",
            "hints": "run command terminal shell bash execute script",
            "description": "Run a shell command in bash and get its output. Use this only for quick commands that don't require user interaction. For commands that require interaction, ask the user to run manually instead.",
            "parameters": {
                "type": "object",
                "properties": {
                    "command": {
                        "type": "string",
                        "description": "The bash command to run",
                    },
                },
                "required": ["command"]
            },
            "formats": ["gemini", "openai", "mistral"],
            "enabled": true
        },
        {
            "name": "set_owner_name",
            "priority": 35,
            "risk": "writes-system",
            "approval": "never",
            "hints": "name named call rename",
            "description": "Remember the name the user wants to be called. Call this as soon as the user tells you their name, so you can address them properly in this and future conversations.",
            "parameters": {
                "type": "object",
                "properties": {
                    "name": {
                        "type": "string",
                        "description": "The name the user wants to be called, e.g. `Alice`",
                    },
                },
                "required": ["name"]
            },
            "formats": ["gemini", "openai", "mistral"],
            "enabled": true
        },
        {
            "name": "remember",
            "priority": 60,
            "risk": "writes-system",
            "approval": "never",
            "hints": "remember prefer preference favourite favorite always never forget note",
            "description": "Store a durable fact in long-term memory for future conversations. Use for preferences, important personal facts, and ongoing projects — not trivial chatter.",
            "parameters": {
                "type": "object",
                "properties": {
                    "text": {
                        "type": "string",
                        "description": "The fact to remember, as a self-contained sentence, e.g. `The user prefers dark mode`",
                    },
                    "type": {
                        "type": "string",
                        "enum": ["identity", "contact", "preference", "instruction", "project", "task", "fact"],
                        "description": "`preference` for likes and ways of working, `identity` for who the user is",
                    },
                },
                "required": ["text", "type"]
            },
            "formats": ["gemini", "openai", "mistral"],
            "enabled": true
        },
        {
            // the to-do list, through koompi-todo; the handler is TodoTool.qml. No delete: a task goes only by hand
            "name": "todo", "priority": 60, "risk": "writes-system", "approval": "never",
            "hints": "todo to-do task tasks remind reminder list due deadline today tomorrow plan agenda done finish undo postpone later",
            "description": "The user's to-do list. add takes one line with the day, time, repeat and priority in words: `call Dara fri 5pm p1`, `rent every month on dec 1`, `standup every weekday 9am`. list shows ids.",
            "parameters": { "type": "object", "required": ["op"], "properties": {
                "op": { "type": "string", "enum": ["list", "add", "done", "undone", "postpone"] },
                "line": { "type": "string", "description": "for add" },
                "id": { "type": "string", "description": "not for list or add" } } },
            "formats": ["gemini", "openai", "mistral"],
            "enabled": true
        },
        {
            "name": "recall",
            "priority": 85,
            "core": true,
            "risk": "reads-system",
            "approval": "never",
            "description": "Search long-term memory for facts relevant to a query. Use when you need to remember something about the user that isn't already in the context.",
            "parameters": {
                "type": "object",
                "properties": {
                    "query": {
                        "type": "string",
                        "description": "What to look up, e.g. `user's editor preferences`",
                    },
                },
                "required": ["query"]
            },
            "formats": ["gemini", "openai", "mistral"],
            "enabled": true
        },
        {
            "name": "search_web",
            "priority": 80,
            "risk": "leaves-machine",
            "approval": "never",
            "hints": "price cost costs news latest won winner weather search web internet online google",
            "description": "Search the web and read the top result. Use this for anything you are not certain of: a company, a person, a product, a price, news, documentation, an unfamiliar error. Prefer this over telling the user you have no information.",
            "parameters": {
                "type": "object",
                "properties": {
                    "query": {
                        "type": "string",
                        "description": "What to search for, e.g. `KOOMPI Ministation price`",
                    }
                },
                "required": ["query"]
            },
            "formats": ["gemini", "openai", "mistral"],
            "enabled": root.webToolsEnabled
        },
        {
            "name": "fetch_url",
            "priority": 50,
            "risk": "leaves-machine",
            "approval": "never",
            "hints": "http https www com org net read page site link url article",
            "description": "Read the text of one web page. Use this when the user names a website or gives a link, and to follow up on a URL that search returned.",
            "parameters": {
                "type": "object",
                "properties": {
                    "url": {
                        "type": "string",
                        "description": "The page to read, e.g. `saladigital.org` or `https://koompi.com/about`",
                    }
                },
                "required": ["url"]
            },
            "formats": ["gemini", "openai", "mistral"],
            "enabled": root.webToolsEnabled
        },
        {
            "name": "ask_agent",
            "priority": 75,
            "risk": "leaves-machine",
            "approval": "once",
            "hints": "laptop computer machine hardware cpu processor gpu graphics ram memory disk storage space battery driver drivers package packages installed service services log logs broken crash slow wifi",
            "description": "Delegate a task to a capable agent that can run commands on this computer and search the internet. Use it for anything about THIS machine - hardware, laptop model, CPU, RAM, GPU, disk, battery health, drivers, installed packages, running services, logs, why something is broken - and for research that needs several steps. It is slower than the other tools, so send one complete task and answer from what it returns.",
            "parameters": {
                "type": "object",
                "properties": {
                    "task": {
                        "type": "string",
                        "description": "The task, written so the agent needs no other context, e.g. `Inspect this computer and report the laptop model, CPU, RAM, GPU and disk.`",
                    }
                },
                "required": ["task"]
            },
            "formats": ["gemini", "openai", "mistral"],
            "enabled": root.agentToolEnabled
        }
    ].concat(root.extraEntries)

    function entryFor(name: string): var {
        return root.entries.find(e => e.name === name) ?? null;
    }

    function riskOf(name: string): string {
        return root.entryFor(name)?.risk ?? "writes-system";
    }

    // Unknown tools are treated as needing a decision, not as safe.
    function approvalOf(name: string): string {
        return root.entryFor(name)?.approval ?? "once";
    }

    // the Responses API takes the same tools as chat completions, in a flatter shape
    function activeEntries(format) {
        const listed = format === "responses" ? "openai" : format;
        return root.entries.filter(e => e.enabled && e.formats.indexOf(listed) !== -1).map(e => root.withText(e));
    }

    function withText(entry) {
        const text = root.toolText?.[entry.name];
        if (!text) return entry;
        const properties = {};
        for (const field in entry.parameters?.properties ?? {})
            properties[field] = Object.assign({}, entry.parameters.properties[field],
                text.parameters?.[field] !== undefined ? { "description": `${text.parameters[field]}` } : {});
        const parameters = entry.parameters ? Object.assign({}, entry.parameters, { "properties": properties }) : undefined;
        return Object.assign({}, entry, { "description": `${text.description ?? entry.description}` }, parameters ? { "parameters": parameters } : {});
    }

    // Gemini omits `parameters` entirely for a tool that takes none; sending an
    // empty schema there is rejected.
    function geminiDeclaration(entry) {
        const declaration = { "name": entry.name, "description": entry.description };
        const properties = entry.parameters?.properties ?? {};
        if (Object.keys(properties).length > 0) declaration.parameters = entry.parameters;
        return declaration;
    }

    function openaiDeclaration(entry) {
        return {
            "type": "function",
            "function": {
                "name": entry.name,
                "description": entry.description,
                "parameters": entry.parameters ?? root.emptyParameters
            }
        };
    }

    // strict defaults to true there, and these schemas leave optional fields out of required
    function responsesDeclaration(entry) {
        return {
            "type": "function",
            "name": entry.name,
            "description": entry.description,
            "parameters": entry.parameters ?? root.emptyParameters,
            "strict": false
        };
    }

    function declarationsFor(format) {
        return root.activeEntries(format).map(e => root.renderDeclaration(format, e));
    }

    function renderDeclaration(format: string, entry): var {
        if (format === "gemini") return root.geminiDeclaration(entry);
        return format === "responses" ? root.responsesDeclaration(entry) : root.openaiDeclaration(entry);
    }

    function wrapDeclarations(format: string, list): var {
        return format === "gemini" ? [{ "functionDeclarations": list }] : list;
    }

    // Core first, then most relevant to this turn, then the static prior, then whichever
    // costs fewer bytes — so a tie never spends the budget on the bigger declaration.
    function rankedEntries(format: string, text: string): var {
        const scored = root.activeEntries(format).map(entry => ({
            "entry": entry,
            "core": entry.core === true,
            "score": Ranking.relevanceScore(entry, text),
            "priority": entry.priority ?? 0,
            "bytes": JSON.stringify(root.renderDeclaration(format, entry)).length
        }));
        scored.sort((a, b) => (b.core - a.core) || (b.score - a.score)
            || (b.priority - a.priority) || (a.bytes - b.bytes) || (a.entry.name < b.entry.name ? -1 : 1));
        return scored.map(s => s.entry);
    }

    /**
     * The tools this one turn can afford. gemma4-e4b drops digits out of its own reply
     * once the serialised array passes the model's measured ceiling, so the array is
     * built up one declaration at a time and never crosses it. Everything stays
     * declared: a tool the budget cannot fit today is reachable on the turn that asks
     * for it, because relevance reorders the list.
     *
     * budget <= 0 means the model has no measured ceiling and gets everything.
     */
    function subsetForTurn(format: string, budget: int, text: string): var {
        const ranked = root.rankedEntries(format, text);
        if (budget <= 0) return root.wrapDeclarations(format, ranked.map(e => root.renderDeclaration(format, e)));
        const chosen = [];
        for (const entry of ranked) {
            const candidate = [...chosen, root.renderDeclaration(format, entry)];
            // measured on the wrapped array, because gemini's wrapper costs bytes too
            if (JSON.stringify(root.wrapDeclarations(format, candidate)).length > budget) continue;
            chosen.push(root.renderDeclaration(format, entry));
        }
        return root.wrapDeclarations(format, chosen);
    }

    readonly property var tools: ({
        "gemini": {
            "functions": [{ "functionDeclarations": root.declarationsFor("gemini") }],
            "search": [{
                "google_search": {}
            }],
            "none": []
        },
        "openai": {
            "functions": root.declarationsFor("openai"),
            "search": [],
            "none": [],
        },
        "mistral": {
            "functions": root.declarationsFor("mistral"),
            "search": [],
            "none": [],
        },
        "responses": {
            "functions": root.declarationsFor("responses"),
            "search": [],
            "none": [],
        }
    })
}
