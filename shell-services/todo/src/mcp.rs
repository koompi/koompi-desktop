//! `koompi-todo mcp`: the list as one MCP tool on stdio (JSON-RPC 2.0, one message a line), so an agent other than
//! Ask (Claude Code, an ACP agent in Bon) reads and adds to the same list through the same rules. The ops are Ask's:
//! list, add, done, undone, postpone. No delete: a task goes only by the user's own hand.

use serde_json::{json, Value};
use std::io::{BufRead, Write};

const OPS: [&str; 5] = ["list", "add", "done", "undone", "postpone"];

/// runs one koompi-todo command: Ok is what it prints
type Run<'a> = &'a dyn Fn(&str, &[String]) -> Result<Value, String>;

fn tool() -> Value {
    json!({
        "name": "todo",
        "description": "The user's to-do list on this computer. add takes one line with the day, time, repeat and priority in words: `call Dara fri 5pm p1`, `rent every month on dec 1`, `standup every weekday 9am`. list shows ids; done, undone (a tick taken back) and postpone take one.",
        "inputSchema": {
            "type": "object",
            "required": ["op"],
            "properties": {
                "op": { "type": "string", "enum": OPS },
                "line": { "type": "string", "description": "for add" },
                "id": { "type": "string", "description": "for done, undone, postpone" }
            }
        }
    })
}

fn row(t: &Value) -> String {
    let s = |k: &str| t[k].as_str().unwrap_or("").to_string();
    let priority = ["", "high", "medium", "low"][t["priority"].as_u64().unwrap_or(0).min(3) as usize];
    let done = if t["done"].as_bool() == Some(true) { "done" } else { "" };
    [s("id"), s("content"), s("due").replace('T', " "), priority.into(), s("repeat"), done.into()]
        .into_iter()
        .filter(|p| !p.is_empty())
        .collect::<Vec<_>>()
        .join(" · ")
}

fn call(run: Run, args: &Value) -> (String, bool) {
    let op = args["op"].as_str().unwrap_or("");
    // an id a model sent as a number is the same id
    let field = |k: &str| match &args[k] {
        Value::String(s) => s.trim().to_string(),
        Value::Number(n) => n.to_string(),
        _ => String::new(),
    };
    let argv = match op {
        "list" => vec![],
        "add" => vec![field("line")],
        "done" | "undone" | "postpone" => vec![field("id")],
        _ => return ("op is list, add, done, undone or postpone".into(), true),
    };
    if argv.iter().any(String::is_empty) {
        return ("add needs line; done, undone and postpone need id".into(), true);
    }
    match run(op, &argv) {
        Ok(out) if op == "list" => {
            let rows: Vec<String> = out["tasks"].as_array().into_iter().flatten().map(row).collect();
            (if rows.is_empty() { "The list is empty.".into() } else { format!("now {}\n{}", out["now"].as_str().unwrap_or(""), rows.join("\n")) }, false)
        }
        Ok(out) => (format!("{}: {}", match op { "add" => "Added", "done" => "Done", "undone" => "Open again", _ => "Put off a day" }, row(&out)), false),
        Err(e) => (e, true),
    }
}

pub fn serve(run: impl Fn(&str, &[String]) -> Result<Value, String>) {
    let mut out = std::io::stdout();
    for line in std::io::stdin().lock().lines() {
        let Ok(line) = line else { break };
        let Ok(msg) = serde_json::from_str::<Value>(&line) else { continue };
        // a notification has no id and gets no answer
        let Some(id) = msg.get("id").cloned() else { continue };
        let result = match msg["method"].as_str().unwrap_or("") {
            "initialize" => Ok(json!({
                "protocolVersion": msg["params"]["protocolVersion"].as_str().unwrap_or("2025-06-18"),
                "capabilities": { "tools": {} },
                "serverInfo": { "name": "koompi-todo", "version": env!("CARGO_PKG_VERSION") }
            })),
            "ping" => Ok(json!({})),
            "tools/list" => Ok(json!({ "tools": [tool()] })),
            "tools/call" if msg["params"]["name"] == "todo" => {
                let (text, is_error) = call(&run, &msg["params"]["arguments"]);
                Ok(json!({ "content": [{ "type": "text", "text": text }], "isError": is_error }))
            }
            "tools/call" => Err((-32602, "no such tool")),
            _ => Err((-32601, "method not found")),
        };
        let reply = match result {
            Ok(r) => json!({ "jsonrpc": "2.0", "id": id, "result": r }),
            Err((code, m)) => json!({ "jsonrpc": "2.0", "id": id, "error": { "code": code, "message": m } }),
        };
        if writeln!(out, "{reply}").and_then(|_| out.flush()).is_err() {
            break;
        }
    }
}
