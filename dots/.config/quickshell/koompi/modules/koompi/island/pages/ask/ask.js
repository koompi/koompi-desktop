.pragma library

// the model's thinking and tool output stay in the assistant window
function visibleText(content) {
    return `${content ?? ""}`.replace(/<think>[\s\S]*?(<\/think>|$)/g, "").trim();
}

// what came back since askId, up to the next thing the user typed; askId is the question,
// or the "queued" line before it. `last` is whether nothing was typed after.
function exchange(ids, byId, askId, question, interfaceRole) {
    const at = ids.indexOf(askId);
    if (at < 0)
        return null;
    let asked = byId[askId]?.role === "user";
    const replies = [];
    for (let i = at + 1; i < ids.length; i++) {
        const m = byId[ids[i]];
        if (!m)
            continue;
        if (m.role === "user" && !m.functionName) {
            if (!asked && m.content === question) {
                asked = true;
                continue;
            }
            return { "replies": replies, "last": false };
        }
        if (m.visibleToUser && (m.role === "assistant" || m.role === interfaceRole))
            replies.push(m);
    }
    return { "replies": replies, "last": true };
}

function hostOf(url) {
    const m = /^(?:[a-z][a-z0-9+.-]*:\/\/)?(?:[^@\/]*@)?(\[[^\]]*\]|[^:\/?#]+)/i.exec(`${url ?? ""}`.trim());
    return m ? m[1].toLowerCase() : "";
}

const providers = [
    [/(^|\.)tokenra\.io$/, "Tokenra"],
    [/(^|\.)openrouter\.ai$/, "OpenRouter"],
    [/(^|\.)googleapis\.com$/, "Google"],
    [/(^|\.)mistral\.ai$/, "Mistral"],
    [/(^|\.)openai\.com$/, "OpenAI"],
    [/(^|\.)chatgpt\.com$/, "ChatGPT"],
    [/(^|\.)deepseek\.com$/, "DeepSeek"],
    [/(^|\.)moonshot\.(ai|cn)$/, "Moonshot"],
    [/(^|\.)z\.ai$/, "Z.ai"],
    [/(^|\.)minimax\.(io|chat)$/, "MiniMax"],
];

// who answers a remote model: the provider's name, or the host a custom endpoint names
function providerName(model) {
    if (`${model?.auth ?? ""}` === "chatgpt")
        return "ChatGPT";
    const host = hostOf(model?.endpoint);
    const hit = providers.find(p => p[0].test(host));
    return hit ? hit[1] : host;
}

// `trans -list-all`: the code, the English name and the language's own name, in columns
function parseLanguages(text) {
    return `${text ?? ""}`.split("\n")
        .map(line => line.trim().split(/\s{2,}/))
        .filter(cols => cols.length >= 2 && cols[0].length > 0)
        .map(cols => ({ "code": cols[0], "name": cols[1], "own": cols[2] ?? cols[1] }));
}

// config holds a code, or the English name an older config stored; trans takes both
function findLanguage(languages, value) {
    const v = `${value ?? ""}`.trim().toLowerCase();
    return languages.find(l => l.code.toLowerCase() === v || l.name.toLowerCase() === v || l.own.toLowerCase() === v) ?? null;
}

function filterLanguages(languages, query) {
    const q = `${query ?? ""}`.trim().toLowerCase();
    if (q.length === 0)
        return languages;
    return languages.filter(l => l.code.toLowerCase() === q || l.name.toLowerCase().includes(q) || l.own.toLowerCase().includes(q));
}

// the flags Search's translate row sends, then -- so text that starts with a dash stays text
function transArgv(text, engine, source, target) {
    const flags = [];
    if (engine && engine !== "auto")
        flags.push("-engine", engine);
    if (source && source !== "auto")
        flags.push("-source", source);
    if (target && target !== "auto")
        flags.push("-target", target);
    return ["trans", "-brief", "-no-bidi", ...flags, "--", text];
}
