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
