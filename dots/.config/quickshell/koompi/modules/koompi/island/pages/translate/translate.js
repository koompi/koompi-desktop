.pragma library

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
