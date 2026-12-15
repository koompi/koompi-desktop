//! `koompi-todo`: the to-do list's one writer. The island, the assistant's `todo` tool and a person at a terminal all
//! come through here; `koompi-todo daemon` (a systemd user service) sends the reminders, so they fire whether or not
//! the shell or any model is running.
//!
//!   koompi-todo add <line>         read the line, add the task, print it
//!   koompi-todo parse <line>       what a line would add, adding nothing
//!   koompi-todo list [--all]       the open tasks in the order shown (--all: done ones too)
//!   koompi-todo done|undone|postpone <id>
//!   koompi-todo priority <id> <0-3>
//!   koompi-todo edit <id> <line>
//!   koompi-todo rm <id>...         prints what it removed, for restore
//!   koompi-todo restore <json>     puts removed tasks back where they were
//!   koompi-todo clear-done
//!   koompi-todo serve              the same as NDJSON on stdin and stdout, for the shell
//!   koompi-todo mcp                an MCP server on stdio with one `todo` tool, for other agents
//!   koompi-todo check              one reminder pass, then exit
//!   koompi-todo daemon             a reminder pass every 20 s
//!
//! `--json` before the command prints JSON. The file is $XDG_STATE_HOME/quickshell/user/todo.json, or KOOMPI_TODO_FILE.

mod mcp;
mod notify;

use koompi_todo::order::Section;
use koompi_todo::rules;
use koompi_todo::task::Task;
use koompi_todo::{store, time, Error};
use serde_json::{json, Value};
use std::io::{BufRead, Write};
use std::path::Path;

fn usage() -> ! {
    eprintln!("usage: koompi-todo [--json] add|parse|list|done|undone|postpone|priority|edit|rm|restore|clear-done|serve|check|daemon ...");
    std::process::exit(2)
}

fn task_json(t: &Task) -> Value {
    serde_json::to_value(t).unwrap_or(Value::Null)
}

/// one command; Ok is what it prints
fn run(path: &Path, cmd: &str, args: &[String]) -> Result<Value, Error> {
    let now = time::now();
    let line = || args.join(" ");
    let id = || args.first().cloned().unwrap_or_default();
    Ok(match cmd {
        "parse" => json!(rules::parse(&line(), now)),
        "add" => {
            if rules::parse(&line(), now).title.trim().is_empty() {
                return Err(Error::Empty);
            }
            store::update_then(path, |l| koompi_todo::add(l, &line(), now), |l, i| task_json(&l[i]))?
        }
        "list" => {
            // ids are given on the first write; a list read gives them too
            let all = args.iter().any(|a| a == "--all");
            let list = store::update_then(path, |_| (), |l, ()| l.to_vec())?;
            let rows: Vec<_> = koompi_todo::rows(&list, now).into_iter().filter(|r| all || !r.done).collect();
            json!({ "now": now.to_string(), "tasks": rows })
        }
        "done" => store::update(path, |l| koompi_todo::done(l, &id(), now).map(|i| task_json(&l[i])))??,
        "undone" => store::update(path, |l| koompi_todo::undone(l, &id()).map(|i| task_json(&l[i])))??,
        "postpone" => store::update(path, |l| koompi_todo::postpone(l, &id(), now).map(|i| task_json(&l[i])))??,
        "priority" => {
            let p: u8 = args.get(1).and_then(|s| s.parse().ok()).unwrap_or(0);
            store::update(path, |l| koompi_todo::set_priority(l, &id(), p).map(|i| task_json(&l[i])))??
        }
        "edit" => {
            let rest = args.get(1..).unwrap_or_default().join(" ");
            store::update(path, |l| koompi_todo::edit(l, &id(), &rest, now).map(|i| task_json(&l[i])))??
        }
        "rm" => {
            let gone = store::update(path, |l| koompi_todo::remove(l, args))?;
            if gone.is_empty() {
                return Err(Error::NoTask(args.join(" ")));
            }
            json!(gone.into_iter().map(|(i, t)| json!({ "index": i, "task": t })).collect::<Vec<_>>())
        }
        "clear-done" => {
            let gone = store::update(path, |l| {
                let ids: Vec<String> = l.iter().filter(|t| t.done).filter_map(|t| t.id.clone()).collect();
                koompi_todo::remove(l, &ids)
            })?;
            json!(gone.into_iter().map(|(i, t)| json!({ "index": i, "task": t })).collect::<Vec<_>>())
        }
        "restore" => {
            let items: Vec<Value> = serde_json::from_str(&line()).map_err(|e| std::io::Error::new(std::io::ErrorKind::InvalidInput, e))?;
            let removed: Vec<(usize, Task)> = items
                .into_iter()
                .filter_map(|v| Some((v["index"].as_u64()? as usize, serde_json::from_value(v["task"].clone()).ok()?)))
                .collect();
            let n = removed.len();
            store::update(path, |l| koompi_todo::restore(l, removed))?;
            json!({ "restored": n })
        }
        _ => usage(),
    })
}

fn section_word(s: Section) -> &'static str {
    match s {
        Section::Overdue => "Overdue",
        Section::Today => "Today",
        Section::Tomorrow => "Tomorrow",
        Section::Week => "Next 7 days",
        Section::Later => "Later",
        Section::None => "No date",
    }
}

/// what a person at a terminal reads
fn plain(cmd: &str, out: &Value) -> String {
    match cmd {
        "list" => {
            let mut s = String::new();
            let mut last = "";
            for t in out["tasks"].as_array().into_iter().flatten() {
                let section: Section = serde_json::from_value(t["section"].clone()).unwrap_or(Section::None);
                let word = section_word(section);
                if word != last {
                    s.push_str(&format!("{word}\n"));
                    last = word;
                }
                let bang = ["", " !!", " !", " p3"][t["priority"].as_u64().unwrap_or(0).min(3) as usize];
                let box_ = if t["done"].as_bool() == Some(true) { "[x]" } else { "[ ]" };
                let due = t["due"].as_str().unwrap_or("").replace('T', " ");
                s.push_str(&format!("  {box_} {:<8} {}{bang}  {due}\n", t["id"].as_str().unwrap_or(""), t["content"].as_str().unwrap_or("")));
            }
            if s.is_empty() {
                s.push_str("Nothing left to do\n");
            }
            s
        }
        "parse" => format!(
            "{}\n  due {}  priority {}  repeat {}\n",
            out["title"].as_str().unwrap_or(""),
            out["due"].as_str().filter(|s| !s.is_empty()).unwrap_or("-"),
            out["priority"],
            out["repeat"].as_str().filter(|s| !s.is_empty()).unwrap_or("-")
        ),
        _ => match out.get("content") {
            Some(c) => format!("{} {}\n", out["id"].as_str().unwrap_or(""), c.as_str().unwrap_or("")),
            None => format!("{out}\n"),
        },
    }
}

/// NDJSON: {"op": "add", "args": ["call Dara fri 5pm"], "tag": 7} in, {"tag": 7, "ok": true, "out": ...} out
fn serve(path: &Path) {
    let stdin = std::io::stdin();
    let mut stdout = std::io::stdout();
    for line in stdin.lock().lines() {
        let Ok(line) = line else { break };
        let req: Value = serde_json::from_str(&line).unwrap_or(Value::Null);
        let op = req["op"].as_str().unwrap_or("");
        let args: Vec<String> = req["args"].as_array().into_iter().flatten().filter_map(|a| a.as_str().map(String::from)).collect();
        let reply = if matches!(op, "serve" | "check" | "daemon" | "") || !KNOWN.contains(&op) {
            json!({ "tag": req["tag"], "ok": false, "error": format!("unknown op {op:?}") })
        } else {
            match run(path, op, &args) {
                Ok(out) => json!({ "tag": req["tag"], "ok": true, "out": out }),
                Err(e) => json!({ "tag": req["tag"], "ok": false, "error": e.to_string() }),
            }
        };
        if writeln!(stdout, "{reply}").and_then(|_| stdout.flush()).is_err() {
            break;
        }
    }
}

const KNOWN: &[&str] = &["add", "parse", "list", "done", "undone", "postpone", "priority", "edit", "rm", "restore", "clear-done"];

fn main() {
    let mut args: Vec<String> = std::env::args().skip(1).collect();
    // --json only before the command: after it, it is a word of the task
    let as_json = args.first().is_some_and(|a| a == "--json");
    if as_json {
        args.remove(0);
    }
    let Some(cmd) = args.first().cloned() else { usage() };
    let rest = &args[1..];
    let path = store::default_path();
    match cmd.as_str() {
        "serve" => serve(&path),
        "mcp" => mcp::serve(|op, args| run(&path, op, args).map_err(|e| e.to_string())),
        "check" => {
            if let Err(e) = notify::run_once(&path) {
                eprintln!("koompi-todo: {e}");
                std::process::exit(1);
            }
        }
        "daemon" => notify::daemon(&path),
        "-h" | "--help" | "help" => usage(),
        c if KNOWN.contains(&c) => match run(&path, c, rest) {
            Ok(out) if as_json => println!("{out}"),
            Ok(out) => print!("{}", plain(c, &out)),
            Err(e) => {
                eprintln!("koompi-todo: {e}");
                std::process::exit(1);
            }
        },
        _ => usage(),
    }
}
